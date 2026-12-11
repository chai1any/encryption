#!/usr/bin/env python3
"""Machine-checked limb-bound proof for a hand-written model of src/ifma.c (AVX-512 IFMA, radix 2^52).

Scope: the functions below are a MANUAL mirror of the arithmetic kernels in ifma.c (line numbers
in comments refer to src/ifma.c); they are not generated from the C, and the C is not parsed.
Check C0 pins the SHA-256 of the mirrored ifma.c revision, so any kernel edit (or an unrelated
--kernel) fails until the mirror is re-reviewed and MIRRORED_SHA256 updated.  Gather/scatter
indices, object layout, the theta-to-Weil mapping, aliasing, the chain scheduler, scalar
precomputation and the imported HIIP solver are outside this model; they are covered only by the
separate C-level evidence (audit/stress.c, src/driver.c CHECK_CHAIN, exchanges/).  They run over an abstract value `Iv` = closed integer interval [lo, hi].
With lo == hi the same code is an exact 64-bit model (used as a self-test of the mirror against
Python big-integer arithmetic).  With lo < hi it is a sound worst-case analysis: every operation
is monotone or handled conservatively, so the reported maxima bound every execution whose inputs
lie in the stated input intervals.

Proof obligations checked on EVERY abstract operation:
  O1  unsigned accumulators stay in [0, 2^64)          (no silent wrap of a vpaddq/vpmadd52 sum)
  O2  signed lanes (Hadamard, combine, unpack) stay in [-2^63, 2^63)
  O3  both multiplicands of every vpmadd52{l,h}uq are < 2^52
      (the instruction silently discards bits 52..63 of its multiplicands)
  O4  logical right shifts are only applied to non-negative values
Value-level facts (things an interval per limb cannot see, e.g. "the integer is < 2p") are proved
with exact rationals in `value_level()`, and are used to tighten the top limb only through the
lemma  top = floor(value / B^(N-1))  which holds whenever limbs 0..N-2 are in [0, 2^52).

Exit status 0 iff every obligation and every claimed inequality holds for both primes.
"""
import argparse
import hashlib
import random
import sys
from pathlib import Path
from fractions import Fraction

# SHA-256 of the src/ifma.c revision that the functions below were checked against by hand.
MIRRORED_SHA256 = "ccff186ff1b482b3ba0d4bb26f3fb244921cce4f6a1f7bef14170a00dacedcb2"
M52 = (1 << 52) - 1
U64 = 1 << 64
I63 = 1 << 63


class Violation(Exception):
    pass


class Stats:
    def __init__(self):
        self.ops = 0
        self.max_unsigned = 0
        self.min_signed = 0
        self.max_signed = 0
        self.max_mult_operand = 0
        self.madd = 0
        self.violations = []

    def fail(self, msg):
        self.violations.append(msg)
        if STRICT:
            raise Violation(msg)


STRICT = True
S = Stats()


class Iv:
    """Integer interval.  `signed` only selects which obligation (O1 or O2) is checked."""
    __slots__ = ("lo", "hi")

    def __init__(self, lo, hi=None, signed=False):
        if hi is None:
            hi = lo
        assert lo <= hi
        self.lo, self.hi = lo, hi
        S.ops += 1
        if signed:
            S.min_signed = min(S.min_signed, lo)
            S.max_signed = max(S.max_signed, hi)
            if lo < -I63 or hi >= I63:
                S.fail(f"O2 signed overflow [{lo},{hi}]")
        else:
            S.max_unsigned = max(S.max_unsigned, hi)
            if lo < 0 or hi >= U64:
                S.fail(f"O1 unsigned overflow [{lo},{hi}]")

    def concrete(self):
        return self.lo == self.hi

    def __repr__(self):
        return f"[{self.lo:#x},{self.hi:#x}]"


def add(a, b, signed=False):
    return Iv(a.lo + b.lo, a.hi + b.hi, signed)


def sub(a, b, signed=True):
    return Iv(a.lo - b.hi, a.hi - b.lo, signed)


def addc(a, c, signed=False):
    return Iv(a.lo + c, a.hi + c, signed)


def and52(a, signed=False):
    # x & MASK == x mod 2^52 (also for negative two's-complement x)
    if (a.lo >> 52) == (a.hi >> 52):
        return Iv(a.lo & M52, a.hi & M52)
    return Iv(0, M52)


def srl52(a):
    if a.lo < 0:
        S.fail("O4 logical shift of a possibly negative value")
    return Iv(a.lo >> 52, a.hi >> 52)


def sra52(a):
    return Iv(a.lo >> 52, a.hi >> 52, signed=True)   # Python >> is floor division: arithmetic shift


def _operand(x, what):
    S.max_mult_operand = max(S.max_mult_operand, x.hi)
    if x.lo < 0 or x.hi > M52:
        S.fail(f"O3 vpmadd52 multiplicand {what} not < 2^52: {x}")
        return and52(x)
    return x


def madd52lo(acc, a, b):
    a, b = _operand(a, "a"), _operand(b, "b")
    S.madd += 1
    if a.concrete() and b.concrete():
        v = (a.lo * b.lo) & M52
        return Iv(acc.lo + v, acc.hi + v)
    return Iv(acc.lo, acc.hi + min(a.hi * b.hi, M52))


def madd52hi(acc, a, b):
    a, b = _operand(a, "a"), _operand(b, "b")
    S.madd += 1
    return Iv(acc.lo + ((a.lo * b.lo) >> 52), acc.hi + ((a.hi * b.hi) >> 52))


def const(c):
    return Iv(c, c)


class Prime:
    def __init__(self, name, nwords, n, top, cof, e, to_simd, to_sat64):
        self.name, self.NW, self.N, self.TOP = name, nwords, n, top
        self.p = cof * (1 << e) - 1
        self.cof, self.e = cof, e
        self.B = 1 << 52
        self.R52 = 1 << (52 * n)
        self.R64 = 1 << (64 * nwords)
        self.to_simd, self.to_sat64 = to_simd, to_sat64   # digit lists as written in ifma.c


def digits(sparse, n):
    d = [0] * n
    for k, v in sparse.items():
        d[k] = v
    return d


PRIMES = [
    # ifma.c:20-24
    Prime("p628_317 (Fast-V)", 10, 13, 317 << 4, 317, 628,
          digits({0: 0xbb5b4169cab34, 1: 0xcebcf8, 12: 0x9c0}, 13), digits({0: 12, 12: 0x1240}, 13)),
    # ifma.c:25-29
    Prime("p758_41 (Rigorous-V)", 12, 15, 41 << 30, 41, 758,
          digits({0: 0x18f9c18f, 14: 0x640000000}, 15), digits({0: 24, 14: 0xa00000000}, 15)),
]


# ----------------------------------------------------------------------------------------------
# Mirror of ifma.c
# ----------------------------------------------------------------------------------------------
def reduce_product(P, t):                        # ifma.c:42-55
    N = P.N
    TOP = const(P.TOP)
    for i in range(N):                           # :44
        q = and52(t[i])                          # :45
        t[i + 1] = add(t[i + 1], srl52(t[i]))    # :46
        t[i + N - 1] = madd52lo(t[i + N - 1], q, TOP)   # :47
        t[i + N] = madd52hi(t[i + N], q, TOP)    # :48
    out = []
    for i in range(N, 2 * N - 1):                # :50
        t[i + 1] = add(t[i + 1], srl52(t[i]))    # :51
        out.append(and52(t[i]))                  # :52
    out.append(t[2 * N - 1])                     # :54  (top limb is NOT masked)
    return out


def mul(P, a, b):                                # ifma.c:57-68
    N = P.N
    t = [const(0) for _ in range(2 * N)]
    for i in range(N):
        for j in range(N):
            t[i + j] = madd52lo(t[i + j], a[i], b[j])           # :64
            t[i + j + 1] = madd52hi(t[i + j + 1], a[i], b[j])   # :65
    return reduce_product(P, t)


def square(P, a):                                # ifma.c:70-86
    N = P.N
    t = [const(0) for _ in range(2 * N)]
    for i in range(N):
        for j in range(i + 1, N):
            t[i + j] = madd52lo(t[i + j], a[i], a[j])           # :77
            t[i + j + 1] = madd52hi(t[i + j + 1], a[i], a[j])   # :78
    for i in range(2 * N):
        t[i] = add(t[i], t[i])                                  # :80
    for i in range(N):
        t[2 * i] = madd52lo(t[2 * i], a[i], a[i])               # :82
        t[2 * i + 1] = madd52hi(t[2 * i + 1], a[i], a[i])       # :83
    return reduce_product(P, t)


def convert(P, a, coeff):                        # ifma.c:90-99
    N = P.N
    t = [const(0) for _ in range(2 * N)]
    for j in range(N):
        if coeff[j]:
            for i in range(N):
                t[i + j] = madd52lo(t[i + j], a[i], const(coeff[j]))          # :95
                t[i + j + 1] = madd52hi(t[i + j + 1], a[i], const(coeff[j]))  # :96
    return reduce_product(P, t)


def pack_digits(P, words):                       # ifma.c:101-112 (before convert); words: NW Iv
    out = []
    for i in range(P.N):
        w, shift = i * 52 // 64, i * 52 % 64
        d = Iv(words[w].lo >> shift, words[w].hi >> shift)        # :106
        if shift > 12 and w + 1 < P.NW:                           # :107
            # (high << (64-shift)) wraps mod 2^64 by design; the OR then AND keeps bits < 52
            d = Iv(0, M52)
        out.append(and52(d))                                       # :111
    return out


def unpack_sub(P, a):                            # ifma.c:120-130, returns (sub limbs, sign test value)
    N = P.N
    subl = []
    carry = const(1)                             # :121
    for i in range(N - 1):
        d = add(a[i], carry)                     # :123
        subl.append(and52(d))                    # :124
        carry = srl52(d)                         # :125
    top = Iv(a[N - 1].lo + carry.lo - P.TOP, a[N - 1].hi + carry.hi - P.TOP, signed=True)  # :127
    subl.append(top)
    return subl, top


def butterfly(x, index, odd):                    # ifma.c:160-164, x: list of 8 lanes
    other = [x[index[k]] for k in range(8)]
    out = []
    for k in range(8):
        if (odd >> k) & 1:
            out.append(sub(other[k], x[k], signed=True))
        else:
            out.append(add(x[k], other[k], signed=True))
    return out


def hadamard(P, x):                              # ifma.c:169-187; x[h][i] = list of 8 lanes
    N = P.N
    carry = [[Iv(0, 0, True) for _ in range(8)] for _ in range(2)]   # :171
    out = [[None] * N for _ in range(2)]
    final_carry = None
    for i in range(N):
        v = []
        for h in range(2):
            s = x[h][i]
            s = butterfly(s, (1, 0, 3, 2, 5, 4, 7, 6), 0xaa)     # :176
            s = butterfly(s, (2, 3, 0, 1, 6, 7, 4, 5), 0xcc)     # :177
            v.append(butterfly(s, (4, 5, 6, 7, 0, 1, 2, 3), 0xf0))  # :178
        summ = [[add(v[0][k], v[1][k], True) for k in range(8)],
                [sub(v[0][k], v[1][k], True) for k in range(8)]]  # :180
        bias = 32 * (P.TOP - 1 if i == N - 1 else M52)            # :182
        for h in range(2):
            lanes, cs = [], []
            for k in range(8):
                d = Iv(summ[h][k].lo + carry[h][k].lo + bias, summ[h][k].hi + carry[h][k].hi + bias, True)
                lanes.append(and52(d))                             # :183
                cs.append(sra52(d))                                # :184
            out[h][i] = lanes
            carry[h] = cs
        final_carry = carry
    return out, final_carry


def combine(P, a, b, sign, minus):               # ifma.c:294-306
    N = P.N
    out = []
    carry = Iv(0, 0, True)
    for i in range(N):
        d = add(a[i], b[i], True) if sign == 1 else sub(a[i], b[i], True)   # :299
        if minus is not None:
            d = sub(d, minus[i], True)                                       # :300
        bias = 4 * (P.TOP - 1 if i == N - 1 else M52)
        d = Iv(d.lo + carry.lo + bias, d.hi + carry.hi + bias, True)         # :301
        carry = sra52(d)                                                     # :302
        out.append(and52(d))                                                 # :303
    return out, carry


# ----------------------------------------------------------------------------------------------
# helpers
# ----------------------------------------------------------------------------------------------
def to_limbs(P, v):
    """Normalized radix-2^52 digits, the top digit takes everything that is left."""
    out = [(v >> (52 * i)) & M52 for i in range(P.N - 1)]
    out.append(v >> (52 * (P.N - 1)))
    return out


def val(limbs):
    return sum(x << (52 * i) for i, x in enumerate(limbs))


def conc(P, v):
    return [const(x) for x in to_limbs(P, v)]


def elem(P, top_max):
    """Abstract element: limbs 0..N-2 in [0,2^52), top limb in [0, top_max]."""
    return [Iv(0, M52) for _ in range(P.N - 1)] + [Iv(0, top_max)]


def top_of(P, value_bound_exclusive):
    """Largest possible top limb of an integer < bound whose lower limbs are normalized."""
    return (value_bound_exclusive - 1) >> (52 * (P.N - 1))


CHECKS = []


def claim(ok, text):
    CHECKS.append((bool(ok), text))
    print(("  PASS  " if ok else "  FAIL  ") + text)


def fresh_stats():
    global S
    S = Stats()
    return S


def run_abstract(fn):
    global STRICT
    st = fresh_stats()
    STRICT = False
    r = fn()
    STRICT = True
    return r, st


# ----------------------------------------------------------------------------------------------
# the proof for one prime
# ----------------------------------------------------------------------------------------------
def prove(P):
    N, p, R, B = P.N, P.p, P.R52, P.B
    print(f"\n=== {P.name}: N={N}, TOP={P.TOP:#x}, p = {P.cof}*2^{P.e}-1 ({p.bit_length()} bits), R52=2^{52*N}, R64=2^{64*P.NW}")

    # ---- C1: constants from first principles
    claim(p == P.TOP * B ** (N - 1) - 1, "C1a  p == TOP*B^(N-1) - 1 (the sparse form reduce_product relies on)")
    claim(P.TOP < (1 << 52), f"C1b  TOP = {P.TOP} < 2^52 (valid vpmadd52 multiplicand, {P.TOP.bit_length()} bits)")
    claim((-pow(p, -1, B)) % B == 1, "C1c  -p^-1 mod 2^52 == 1, so the Montgomery quotient digit is q_i = t_i mod 2^52")
    claim(val(P.to_simd) == (R * R * pow(P.R64, -1, p)) % p, "C1d  to_simd == R52^2/R64 mod p (canonical residue)")
    claim(val(P.to_sat64) == P.R64 % p, "C1e  to_sat64 == R64 mod p (canonical residue)")
    claim(all(d <= M52 for d in P.to_simd + P.to_sat64), "C1f  every conversion digit < 2^52")
    cover = all(sum(_pack_digit_exact(P, [((1 << b) >> (64 * w)) & (U64 - 1) for w in range(P.NW)], i) << (52 * i)
                    for i in range(N)) == 1 << b for b in range(64 * P.NW))
    claim(N * 52 >= P.NW * 64 and (N - 1) * 52 < P.NW * 64 and cover,
          f"C1g  52N = {52*N} >= 64NW = {64*P.NW}; pack recovers every one of the {64*P.NW} bit positions; last limb starts inside the last word")
    nz = lambda c: sum(1 for d in c if d)
    print(f"        nonzero digits: to_simd {nz(P.to_simd)}, to_sat64 {nz(P.to_sat64)}")

    # ---- self-test of the mirror in concrete mode against big-integer REDC
    rng = random.Random(1)
    extremes = [0, 1, p - 1, p, p + 1, 2 * p - 1, 64 * p - 1, R - 1, B ** (N - 1) - 1, B ** (N - 1)]
    pairs = [(a, b) for a in extremes for b in extremes]
    pairs += [(rng.randrange(R), rng.randrange(R)) for _ in range(300)]
    ok = True
    for a, b in pairs:
        fresh_stats()
        try:
            got = val([x.lo for x in mul(P, conc(P, a), conc(P, b))])
            exp_num = a * b + ((a * b * (-pow(p, -1, R))) % R) * p
            ok &= got == exp_num // R and exp_num % R == 0
            if a == b:
                fresh_stats()
                ok &= val([x.lo for x in square(P, conc(P, a))]) == got
        except Violation as e:
            ok = False
            print("     concrete violation", hex(a), hex(b), e)
    claim(ok, f"C2a  concrete mirror == exact (ab + Qp)/R on {len(pairs)} pairs incl. all limbs 0xFFFFFFFFFFFFF (a=b=R-1), no wrap")

    # ---- C2: limb-level worst case, ANY input with all N limbs < 2^52 (i.e. any value < R)
    full = lambda: [Iv(0, M52) for _ in range(N)]
    out, st = run_abstract(lambda: mul(P, full(), full()))
    claim(not st.violations, f"C2b  mul: all limbs <= 2^52-1 => no 64-bit wrap; max accumulator {st.max_unsigned:#x} ({st.max_unsigned.bit_length()} bits), {st.madd} vpmadd52")
    mul_madd, peaks = st.madd, {"mul": st.max_unsigned}
    out, st = run_abstract(lambda: square(P, full()))
    claim(not st.violations, f"C2c  square: same precondition => max accumulator {st.max_unsigned.bit_length()} bits ({st.max_unsigned:#x}), {st.madd} vpmadd52")
    sq_madd = st.madd
    peaks["square"] = st.max_unsigned
    _, st = run_abstract(lambda: reduce_product(P, [Iv(0, U64 // 4) for _ in range(2 * N)]))
    claim(not st.violations, f"C2d  reduce_product alone: any columns <= 2^62 are safe; it issues {st.madd} vpmadd52 (= 2N, sparse form), generic REDC would need 2N^2 = {2*N*N}")
    red_madd = st.madd
    claim(mul_madd == 2 * N * N + 2 * N and sq_madd == N * (N - 1) + 2 * N + 2 * N and red_madd == 2 * N,
          f"C2e  vpmadd52 per call: mul {mul_madd} = 2N^2+2N, square {sq_madd} = N(N-1)+2N+2N, of which reduction {red_madd}")
    for cname, cf in (("to_simd", P.to_simd), ("to_sat64", P.to_sat64)):
        _, st = run_abstract(lambda: convert(P, full(), cf))
        claim(not st.violations, f"C2f  convert({cname}): no wrap for any limbs < 2^52; max accumulator {st.max_unsigned.bit_length()} bits, {st.madd} vpmadd52")
        peaks["convert(" + cname + ")"] = st.max_unsigned
    # C2g is only a partial-product count (the 2N lo/hi products landing in one column, plus a carry);
    # it ignores the reduction's TOP products and propagated carries, so it is NOT the column maximum.
    # The complete-reduction maxima are the propagated interval peaks of C2b/C2c/C2f, checked in C2h.
    pp_col = 2 * N * M52 + (1 << 12)
    claim(pp_col < U64, f"C2g  partial-product count: one mul column receives <= 2N = {2*N} products < 2^52 (+carry) < 2^{pp_col.bit_length()}; "
                        f"2^64 would need > {U64 // (M52 + 1)} such terms (hand estimate, excludes reduction terms)")
    worst = max(peaks, key=peaks.get)
    claim(all(v < U64 for v in peaks.values()),
          f"C2h  propagated maxima of the complete product+reduction: {worst} peak {peaks[worst]:#x} ({peaks[worst].bit_length()} bits, "
          f"exceeds the C2g count by {peaks[worst] - pp_col if peaks[worst] > pp_col else 0}) < 2^64")

    # ---- C3: value-level closure.  REDC(T) = (T + Q p)/R with 0 <= Q < R  =>  T/R <= out < T/R + p
    value_level(P)

    # ---- C4: Hadamard signed-lane bounds, inputs = REDC outputs (< 2p) and also the real margin (< 4p)
    x = [[[Iv(0, M52, True) for _ in range(8)] for i in range(N)] for _ in range(2)]
    (out, fc), st = run_abstract(lambda: hadamard(P, x))
    claim(not st.violations, f"C4a  hadamard, ANY input limbs < 2^52: signed lanes within [{st.min_signed}, {st.max_signed}] (|.| < 2^{max(abs(st.min_signed), st.max_signed).bit_length()}), no int64 overflow")
    claim(-8 * (4 * p) + 32 * p >= 0 and 16 * (4 * p) + 32 * p < R,
          "C4c  real margin of hadamard: exact for inputs <= 4p (rows with 8 minus signs stay >= 0; row 0 <= 96p < B^N); the chain only feeds < 2p")
    # exact value identity and zero top carry on concrete extremes
    okh = True
    cases = 0
    xs_ext = [0, 1, p - 1, p, 2 * p - 1]
    pats = []
    for a in xs_ext:
        for b in xs_ext:
            pats.append([a if (k % 2 == 0) else b for k in range(16)])
            pats.append([a if k == 0 else b for k in range(16)])
            pats.append([a if bin(k).count("1") % 2 else b for k in range(16)])
            for row in (1, 2, 4, 8, 15):
                pats.append([a if bin(k & row).count("1") % 2 else b for k in range(16)])   # minimizes row `row`
    for _ in range(200):
        pats.append([rng.randrange(2 * p) for _ in range(16)])
    for pat in pats:
        fresh_stats()
        x = [[[const(to_limbs(P, pat[8 * h + k])[i]) for k in range(8)] for i in range(N)] for h in range(2)]
        try:
            out, fc = hadamard(P, x)
        except Violation as e:
            okh = False
            continue
        for h in range(2):
            for k in range(8):
                row = 8 * h + k
                exp = sum((-1) ** bin(row & j).count("1") * pat[j] for j in range(16)) + 32 * p
                got = val([out[h][i][k].lo for i in range(N)])
                okh &= got == exp and fc[h][k].lo == 0 and 0 <= exp < 64 * p
                cases += 1
    claim(okh, f"C4b  concrete hadamard == sum(+-x_j) + 32p exactly, in [0,64p), top carry 0, on {cases} coordinates (extremes 0,1,p-1,p,2p-1 in sign-adversarial layouts + random)")

    # ---- C5: pack / unpack
    words = [Iv(0, U64 - 1) for _ in range(P.NW)]
    dg, st = run_abstract(lambda: pack_digits(P, words))
    claim(not st.violations and all(d.hi <= M52 for d in dg), "C5a  pack: every digit masked to < 2^52 for ANY 64-bit words (even non-canonical fp_t)")
    okp = True
    for v in [0, 1, p - 1, p, P.R64 - 1] + [rng.randrange(P.R64) for _ in range(200)]:
        ws = [const((v >> (64 * w)) & (U64 - 1)) for w in range(P.NW)]
        # exact digit extraction check (the wrapping OR path is modelled exactly here)
        for i in range(N):
            okp &= ((v >> (52 * i)) & M52) == _pack_digit_exact(P, [w.lo for w in ws], i)
    claim(okp, "C5b  pack digit extraction == (x >> 52i) mod 2^52 for all i (exact model incl. the 64-bit wrap of the high-word shift)")
    # unpack: input after convert is < 2p with normalized low limbs
    xin = elem(P, top_of(P, 2 * p))
    (subl, top), st = run_abstract(lambda: unpack_sub(P, xin))
    claim(not st.violations, f"C5c  unpack subtract-p chain: no overflow; sign test value in [{top.lo}, {top.hi}]")
    oku = True
    for v in [0, 1, p - 2, p - 1, p, p + 1, 2 * p - 1] + [rng.randrange(2 * p) for _ in range(500)]:
        fresh_stats()
        subl, top = unpack_sub(P, conc(P, v))
        take = top.lo >= 0
        res = val([s.lo for s in subl]) if take else v
        oku &= (take == (v >= p)) and res == v % p
        # word assembly ifma.c:131-137
        limbs = to_limbs(P, res)
        for w in range(P.NW):
            j, shift = w * 64 // 52, w * 64 % 52
            d = limbs[j] >> shift
            if j + 1 < N:
                d |= (limbs[j + 1] << (52 - shift)) & (U64 - 1)
            if shift > 40 and j + 2 < N:
                d |= (limbs[j + 2] << (104 - shift)) & (U64 - 1)
            oku &= d == (res >> (64 * w)) & (U64 - 1)
    claim(oku, "C5d  unpack: take <=> a >= p, result == a mod p in [0,p) for a < 2p, and the 52->64 regrouping is exact (0, p-1, p, p+1, 2p-1, random)")

    # ---- C6: combine()/vec_fp2_mul
    fp2_level(P)
    return


def _pack_digit_exact(P, words, i):
    w, shift = i * 52 // 64, i * 52 % 64
    d = words[w] >> shift
    if shift > 12 and w + 1 < P.NW:
        d |= (words[w + 1] << (64 - shift)) & (U64 - 1)
    return d & M52


def value_level(P):
    N, p, R, B = P.N, P.p, P.R52, P.B
    F = Fraction
    redc = lambda tmax: F(tmax, R) + p          # strict upper bound of REDC output for T < tmax
    # packed inputs: any 64*NW-bit integer times to_simd
    x_pack = redc(P.R64 * val(P.to_simd))
    claim(x_pack < 2 * p, f"C3a  load (pack+convert): out < p*(1+{float(x_pack / p - 1):.3e}) < 2p even for non-canonical 64-bit input words")
    x_pack_canon = redc(p * val(P.to_simd))
    H = 64 * p                                   # ceiling after a Hadamard
    x_prod = redc(H * H)
    claim(H * H < p * R, f"C3b  (64p)^2 < p*R   [4096p/R = {float(F(4096 * p, R)):.3e}]")
    claim(x_prod < 2 * p, f"C3c  mul/square of any two values < 64p: out < p*(1+{float(x_prod / p - 1):.3e}) < 2p")
    claim(32 * 2 * p + 0 <= 64 * p and 16 * 2 * p + 32 * p <= 64 * p, "C3d  hadamard of 16 values < 2p: sum(+-) in (-32p,32p) -> +32p -> [0,64p)")
    claim(64 * p < R, f"C3e  64p < B^N: the Hadamard's dropped top carry is zero and its masked top limb is exact [64p/R = {float(F(64 * p, R)):.3e}]")
    claim(top_of(P, 64 * p) <= M52, f"C3f  top limb after hadamard <= {top_of(P, 64*p):#x} < 2^52")
    claim(top_of(P, 2 * p) <= M52 and int(x_prod) >> (52 * (N - 1)) <= M52,
          f"C3g  top limb after REDC <= {int(x_prod) >> (52*(N-1)):#x} (unmasked in reduce_product, but < 2^52 with {52 - (int(x_prod) >> (52*(N-1))).bit_length()} spare bits)")
    # closure of the op sequences actually used in isogeny_chain_weil / dbl_iter / eval
    # states: Rd = "< 2p" (REDC output), Hd = "< 64p" (hadamard output)
    seqs = {
        "dbl_iter body": ["sq", "had", "sq", "mul", "had", "mul"],
        "eval(dual=0)": ["sq", "had", "mul"],
        "eval(dual=1)": ["had", "sq", "had", "mul"],
        "codomain(step=0)": ["sq", "had", "store"],
        "codomain(step>0)": ["had", "sq", "had", "store"],
    }
    okc = True
    for name, ops in seqs.items():
        state = "Rd"                        # every live point is a REDC output on entry
        for op in ops:
            if op == "had":
                okc &= state == "Rd"       # precondition: < 2p
                state = "Hd"
            elif op in ("sq", "mul"):
                state = "Rd"               # by C3c for either input state (constants hs/null are Rd)
            elif op == "store":
                okc &= state in ("Rd", "Hd")
                # store_point -> unpack -> convert(to_sat64): leaves the vector state unchanged; the
                # conversion of an Hd (< 64p) value is covered separately by C3i.
        if name.startswith("codomain"):
            okc &= state == "Hd"           # codomain sequences end in Hd before the conversion
        else:
            okc &= state == "Rd"
    claim(okc, "C3h  closure: every hadamard in dbl_iter/eval/codomain is applied to REDC outputs (<2p); dbl_iter/eval end in Rd (<2p); "
               "both codomain sequences end in Hd (<64p) at the store, whose conversion is C3i")
    # unpack after convert(to_sat64): input < 64p
    x_unpack = redc(H * val(P.to_sat64))
    claim(x_unpack < 2 * p, f"C3i  unpack: convert(x<64p) < p*(1+{float(x_unpack / p - 1):.3e}) < 2p, so ONE conditional subtraction canonicalizes")
    # real margins
    k = 1
    while (k * p) ** 2 < p * R and k * p < R:
        k *= 2
    lo, hi = k // 2, k
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if (mid * p) ** 2 < p * R and mid * p < R:
            lo = mid
        else:
            hi = mid
    print(f"        margin: REDC output stays < 2p for operands up to {lo}p each (chain needs 64p); R/p = {float(F(R, p)):.4g}")
    # value at which the unmasked REDC top limb would reach 2^52 (operands both < R is the absolute limit)
    worst = redc((R - 1) * (R - 1))
    print(f"        beyond precondition: operands with all limbs 2^52-1 (value R-1) give out < R+p, top limb up to "
          f"{int(worst) >> (52*(N-1)):#x} {'>= 2^52: the NEXT vpmadd52 would silently truncate it' if (int(worst) >> (52*(N-1))) > M52 else '< 2^52'}")


def fp2_level(P):
    N, p, R = P.N, P.p, P.R52
    F = Fraction
    redc = lambda tmax: F(tmax, R) + p
    xp = redc(P.R64 * val(P.to_simd))            # packed operand bound (strict)
    tp = top_of(P, int(xp) + 1)
    a = elem(P, tp)
    # sa = ar+ai+4p
    (o, c), st = run_abstract(lambda: combine(P, elem(P, tp), elem(P, tp), 1, None))
    ok1 = not st.violations
    s_bound = 2 * xp + 4 * p
    # rr-ii+4p, cross-rr-ii+4p with REDC outputs
    xr = redc(s_bound * s_bound)                 # cross
    xrr = redc(xp * xp)
    tr = top_of(P, int(max(xr, xrr)) + 1)
    (o, c), st2 = run_abstract(lambda: combine(P, elem(P, tr), elem(P, tr), -1, elem(P, tr)))
    ok2 = not st2.violations
    (o, c), st3 = run_abstract(lambda: combine(P, elem(P, tr), elem(P, tr), -1, None))   # re = rr - ii (minus NULL)
    ok3 = not st3.violations
    claim(ok1 and ok2 and ok3, f"C6a  combine(): all three call shapes (+,NULL) (-,NULL) (-,ii): signed lanes stay within int64 "
                               f"(min {min(st.min_signed, st2.min_signed, st3.min_signed)}, max {max(st.max_signed, st2.max_signed, st3.max_signed)})")
    claim(s_bound < R and top_of(P, int(s_bound) + 1) <= M52, f"C6b  sa,sb = a+b+4p < {float(s_bound / p):.4f}p < B^N; top limb < 2^52")
    claim(s_bound * s_bound < p * R, f"C6c  cross = REDC(sa*sb) < p*(1+{float(xr / p - 1):.3e}) < 2p")
    re_lo = 4 * p - xrr                           # rr - ii + 4p > 4p - ii
    im_lo = 4 * p - 2 * xrr                       # cross - rr - ii + 4p
    re_hi = xrr + 4 * p
    im_hi = xr + 4 * p
    claim(re_lo > 0 and im_lo > 0 and re_hi < R and im_hi < R, f"C6d  re in ({float(re_lo/p):.3f}p,{float(re_hi/p):.3f}p), im in ({float(im_lo/p):.3f}p,{float(im_hi/p):.3f}p): non-negative and < B^N, so the dropped carry is 0")
    xu = redc(max(re_hi, im_hi) * val(P.to_sat64))
    claim(xu < 2 * p, f"C6e  unpack(re/im): < p*(1+{float(xu / p - 1):.3e}) < 2p")
    # concrete exactness of combine on extremes
    rng = random.Random(7)
    okc = True
    vals = [0, 1, p - 1, p, int(xp)]
    trip = [(x, y, z) for x in vals for y in vals for z in vals] + [(rng.randrange(2 * p), rng.randrange(2 * p), rng.randrange(2 * p)) for _ in range(200)]
    for x, y, z in trip:
        fresh_stats()
        o, c = combine(P, conc(P, x), conc(P, y), 1, None)
        okc &= val([d.lo for d in o]) == x + y + 4 * p and c.lo == 0
        fresh_stats()
        o, c = combine(P, conc(P, x), conc(P, y), -1, conc(P, z))
        e = x - y - z + 4 * p
        okc &= (val([d.lo for d in o]) == e and c.lo == 0) if 0 <= e else True
    claim(okc, f"C6f  concrete combine() exact on {2*len(trip)} cases (+,NULL) and (-,ii) whenever the true value is >= 0")
    # explicit third shape: re = combine(rr, ii, -1, NULL) on REDC outputs (< 2p), against the integer reference
    okr, nr = True, 0
    rvals = [0, 1, p - 1, p, p + 1, 2 * p - 1, int(xrr)]
    for x, y in [(x, y) for x in rvals for y in rvals] + [(rng.randrange(2 * p), rng.randrange(2 * p)) for _ in range(300)]:
        fresh_stats()
        try:
            o, c = combine(P, conc(P, x), conc(P, y), -1, None)
            okr &= val([d.lo for d in o]) == x - y + 4 * p and c.lo == 0
        except Violation:
            okr = False
        nr += 1
    claim(okr, f"C6g  combine(rr, ii, -1, NULL) (real component): == rr - ii + 4p exactly, top carry 0, on {nr} pairs of REDC outputs (< 2p)")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--kernel", default=str(Path(__file__).resolve().parent.parent / "src" / "ifma.c"),
                    help="kernel the model is claimed for; must be the mirrored revision (C0)")
    kernel = Path(ap.parse_args().kernel)
    h = hashlib.sha256(kernel.read_bytes()).hexdigest() if kernel.is_file() else "missing"
    claim(h == MIRRORED_SHA256, f"C0   {kernel.name} sha256 {h[:16]}... == mirrored revision {MIRRORED_SHA256[:16]}... (model applies to this file only)")
    for P in PRIMES:
        prove(P)
    bad = [t for ok, t in CHECKS if not ok]
    print(f"\n{len(CHECKS) - len(bad)}/{len(CHECKS)} claims hold.")
    if bad:
        print("FAILED:")
        for t in bad:
            print("  " + t)
        sys.exit(1)


if __name__ == "__main__":
    main()
