// Dynamic control-flow and address-trace check of one function inside an UNMODIFIED binary.
//   pctrace <insn table> <fn names> <root function entry addr hex> <max invocations> -- <program> <args...>
// The child runs with ASLR disabled.  A breakpoint is planted on the root function's entry; every
// invocation is single-stepped until it returns.  Per invocation we record
//   * a hash of the complete sequence of program counters and the instruction count,
//   * a hash of the sequence of effective addresses of every explicit memory operand
//     (base + index*scale + disp from the general-purpose registers; stack addresses are taken
//     relative to the stack pointer at entry, so different call depths compare equal); for
//     vpgatherqq/vpscatterqq the zmm index register is read from the tracee (NT_X86_XSTATE) and all
//     eight lane addresses are traced, plus a separate hash of the raw index vectors,
//   * instruction counts per function.
// Identical hashes for invocations that process different secrets mean: no executed branch, no
// loop trip count and no GP-addressed load/store location depended on those secrets (for these
// inputs).  Not covered: gather/scatter write/read masks (all kmovb copies of an all-ones mask in
// this kernel, see static audit), cache/timing effects, micro-architectural data dependence.
#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <cpuid.h>
#include <elf.h>
#include <sys/personality.h>
#include <sys/uio.h>
#include <sys/ptrace.h>
#include <sys/user.h>
#include <sys/wait.h>
#include <unistd.h>

typedef struct { int8_t base, index; uint8_t scale; int64_t disp; } memop;
typedef struct { uint32_t fn; uint8_t n; memop m[3]; } insn;
static insn *tab;                 // indexed by addr - lo
static uint8_t *known;
static uint64_t lo = ~0ull, hi;
static char **names;
static int nnames;
static const char *regname[] = {"r15","r14","r13","r12","rbp","rbx","r11","r10","r9","r8","rax","rcx","rdx","rsi","rdi","orig_rax","rip","cs","eflags","rsp"};
static int regid(const char *s)
{
    if (!strcmp(s, "-")) return -1;
    if (s[0] == 'z') return 100 + atoi(s + 1);
    for (int i = 0; i < 20; ++i) if (!strcmp(s, regname[i])) return i;
    fprintf(stderr, "bad reg %s\n", s); exit(2);
}
static uint64_t mix(uint64_t h, uint64_t v) { return (h ^ v) * 0x100000001b3ull + 0x9e3779b97f4a7c15ull; }
#define MAXINV 256
static uint64_t pch[MAXINV], eah[MAXINV], cnt[MAXINV], ext[MAXINV], nea[MAXINV];
static uint64_t *fcnt[MAXINV];

int main(int argc, char **argv)
{
    if (argc < 7 || strcmp(argv[5], "--")) { fprintf(stderr, "usage\n"); return 2; }
    // pass 1: bounds
    FILE *f = fopen(argv[1], "r");
    char line[512];
    while (fgets(line, sizeof line, f)) { uint64_t a = strtoull(line, NULL, 16); if (a < lo) lo = a; if (a > hi) hi = a; }
    rewind(f);
    tab = calloc(hi - lo + 1, sizeof *tab);
    known = calloc(hi - lo + 1, 1);
    while (fgets(line, sizeof line, f)) {
        char *s = line, *tok;
        uint64_t a = strtoull(strsep(&s, " \n"), NULL, 16);
        insn *in = &tab[a - lo];
        in->fn = atoi(strsep(&s, " \n"));
        in->n = atoi(strsep(&s, " \n"));
        if (in->n > 3) { fprintf(stderr, "too many memops\n"); return 2; }
        for (int k = 0; k < in->n; ++k) {
            in->m[k].base = regid(strsep(&s, " \n"));
            in->m[k].index = regid(strsep(&s, " \n"));
            in->m[k].scale = atoi(strsep(&s, " \n"));
            tok = strsep(&s, " \n");
            in->m[k].disp = strtoll(tok, NULL, 10);
        }
        known[a - lo] = 1;
    }
    fclose(f);
    f = fopen(argv[2], "r");
    names = calloc(1 << 16, sizeof *names);
    while (fgets(line, sizeof line, f)) { line[strcspn(line, "\n")] = 0; names[nnames++] = strdup(line); }
    fclose(f);
    uint64_t root = strtoull(argv[3], NULL, 16);
    unsigned a_, b_, c_, d_, ymm_off, zhi_off, hi16_off;
    __cpuid_count(0xd, 2, a_, b_, c_, d_); ymm_off = b_;
    __cpuid_count(0xd, 6, a_, b_, c_, d_); zhi_off = b_;
    __cpuid_count(0xd, 7, a_, b_, c_, d_); hi16_off = b_;
    int maxinv = atoi(argv[4]);
    if (maxinv > MAXINV) maxinv = MAXINV;

    pid_t pid = fork();
    if (!pid) {
        personality(ADDR_NO_RANDOMIZE);
        ptrace(PTRACE_TRACEME, 0, 0, 0);
        execv(argv[6], argv + 6);
        _exit(127);
    }
    int status;
    waitpid(pid, &status, 0);                       // stopped at exec
    long orig = ptrace(PTRACE_PEEKTEXT, pid, (void *)root, 0);
    #define PLANT() ptrace(PTRACE_POKETEXT, pid, (void *)root, (void *)((orig & ~0xffl) | 0xcc))
    #define UNPLANT() ptrace(PTRACE_POKETEXT, pid, (void *)root, (void *)orig)
    PLANT();
    int inv = 0;
    struct user_regs_struct r;
    while (inv < maxinv) {
        ptrace(PTRACE_CONT, pid, 0, 0);
        waitpid(pid, &status, 0);
        if (WIFEXITED(status) || WIFSIGNALED(status)) break;
        ptrace(PTRACE_GETREGS, pid, 0, &r);
        if (r.rip != root + 1) { fprintf(stderr, "unexpected stop at %llx sig %d\n", r.rip, WSTOPSIG(status)); break; }
        UNPLANT();
        r.rip = root;
        ptrace(PTRACE_SETREGS, pid, 0, &r);
        const uint64_t sp0 = r.rsp;
        errno = 0;
        const uint64_t retaddr = ptrace(PTRACE_PEEKDATA, pid, (void *)sp0, 0);
        fcnt[inv] = calloc(nnames + 1, sizeof(uint64_t));
        uint64_t h = 0, e = 0, c = 0, x = 0, ne = 0, g = 0, ng = 0;
        for (;;) {
            const uint64_t rip = r.rip;
            if (rip == retaddr && r.rsp == sp0 + 8) break;
            if (rip >= lo && rip <= hi && known[rip - lo]) {
                const insn *in = &tab[rip - lo];
                h = mix(h, rip);
                c++;
                fcnt[inv][in->fn]++;
                const unsigned long long *rv = (const unsigned long long *)&r;
                for (int k = 0; k < in->n; ++k) {
                    uint64_t ea = in->m[k].disp;
                    if (in->m[k].base >= 0) ea += rv[in->m[k].base];
                    if (in->m[k].index >= 100) {              // vpgatherqq / vpscatterqq: read the zmm index vector
                        static uint8_t xs[16384];
                        struct iovec iov = {xs, sizeof xs};
                        if (ptrace(PTRACE_GETREGSET, pid, (void *)NT_X86_XSTATE, &iov)) { perror("xstate"); return 4; }
                        const int z = in->m[k].index - 100;
                        uint64_t lane[8];
                        if (z < 16) {
                            memcpy(lane, xs + 160 + 16 * z, 16);
                            memcpy(lane + 2, xs + ymm_off + 16 * z, 16);
                            memcpy(lane + 4, xs + zhi_off + 32 * z, 32);
                        } else
                            memcpy(lane, xs + hi16_off + 64 * (z - 16), 64);
                        for (int l = 0; l < 8; ++l) {
                            uint64_t a = ea + lane[l] * in->m[k].scale;
                            if (a - (sp0 - (64ull << 20)) < (65ull << 20)) a = (a - sp0) ^ 0x5555000000000000ull;
                            e = mix(e, a);
                            g = mix(g, lane[l]);
                        }
                        ne += 8; ng++;
                        continue;
                    }
                    if (in->m[k].index >= 0) ea += rv[in->m[k].index] * in->m[k].scale;
                    if (ea - (sp0 - (64ull << 20)) < (65ull << 20)) ea = (ea - sp0) ^ 0x5555000000000000ull;   // stack-relative
                    e = mix(e, ea);
                    ne++;
                }
            } else {
                x++;
                fcnt[inv][nnames]++;
            }
            ptrace(PTRACE_SINGLESTEP, pid, 0, 0);
            waitpid(pid, &status, 0);
            if (WIFEXITED(status) || WIFSIGNALED(status)) { fprintf(stderr, "child died inside root\n"); return 3; }
            ptrace(PTRACE_GETREGS, pid, 0, &r);
        }
        pch[inv] = h; eah[inv] = e; cnt[inv] = c; ext[inv] = x; nea[inv] = ne;
        printf("invocation %2d: insns %llu (outside table %llu)  pc-hash %016llx  mem-operand accesses %llu  addr-hash %016llx  gathers+scatters %llu index-hash %016llx\n",
               inv, (unsigned long long)c, (unsigned long long)x, (unsigned long long)h, (unsigned long long)ne, (unsigned long long)e,
               (unsigned long long)ng, (unsigned long long)g);
        fflush(stdout);
        inv++;
        PLANT();
    }
    if (!(WIFEXITED(status) || WIFSIGNALED(status))) { UNPLANT(); ptrace(PTRACE_DETACH, pid, 0, 0); kill(pid, SIGKILL); }
    int same_pc = 1, same_ea = 1;
    for (int i = 1; i < inv; ++i) { same_pc &= pch[i] == pch[0] && cnt[i] == cnt[0]; same_ea &= eah[i] == eah[0] && nea[i] == nea[0]; }
    printf("SUMMARY root=%s invocations=%d  PC traces identical: %s  address traces identical: %s\n", argv[3], inv, same_pc ? "YES" : "NO", same_ea ? "YES" : "NO");
    // per-function instruction counts: print functions executed, flag those whose count varies
    for (int fn = 0; fn <= nnames; ++fn) {
        uint64_t mn = ~0ull, mx = 0;
        for (int i = 0; i < inv; ++i) { uint64_t v = fcnt[i][fn]; if (v < mn) mn = v; if (v > mx) mx = v; }
        if (mx) printf("  %-70s insns min %llu max %llu %s\n", fn < nnames ? names[fn] : "(outside table)", (unsigned long long)mn, (unsigned long long)mx, mn == mx ? "" : "VARIES");
    }
    return 0;
}
