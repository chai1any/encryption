#!/usr/bin/env python3
"""Aggregate results/pctrace/*.txt (one file per traced process) into a verdict per prime and root.

    python3 summarize_pctrace.py [TAG]

The expected trace manifest mirrors run_pctrace.sh: one file per seed in $SEEDS (chain root) and
$XSEEDS (exchange root) for each prime, each holding $PCTRACE_INVOCATIONS (default 2) completed
invocations and a SUMMARY line.  $PCTRACE_DIR overrides the trace directory.

PC agreement, gather/scatter index agreement and memory-address agreement are reported separately.
The chain verdict requires PC and index agreement across every invocation of every seed; address
hashes are reported only (they include stack and heap layout, which differs across processes).
The exchange root is reported for information.  The script exits non-zero when any expected trace
is missing, empty or incomplete, when a group has fewer than two invocations, or when the chain
PC/index verdict fails.
"""
import collections, os, re, sys

tag = sys.argv[1] if len(sys.argv) > 1 else ''
here = os.path.dirname(os.path.abspath(__file__))
tdir = os.environ.get('PCTRACE_DIR', f'{here}/../results/pctrace')
seeds = {'chain': os.environ.get('SEEDS', '940001 940002 940003 940004 940005 940006 940007 940008 940009').split(),
         'exchange': os.environ.get('XSEEDS', '950001 950002 950003').split()}
per_proc = int(os.environ.get('PCTRACE_INVOCATIONS', '2'))
INV = re.compile(r'invocation\s+\d+: insns (\d+) \(outside table (\d+)\)\s+pc-hash (\w+)\s+mem-operand accesses (\d+)\s+'
                 r'addr-hash (\w+)\s+gathers\+scatters (\d+) index-hash (\w+)')
FN = re.compile(r'\s+(\S.*?)\s+insns min (\d+) max (\d+)')
errors = []
ok_all = True
for kind in ('chain', 'exchange'):
    for prime in ('fast', 'conservative'):
        inv, fn = [], collections.defaultdict(lambda: [None, 0])
        addr_within = True
        for seed in seeds[kind]:
            f = f'{tdir}/{tag}{kind}-{prime}-{seed}.txt'
            if not os.path.isfile(f):
                errors.append(f'{kind} {prime}: missing trace {f}')
                continue
            mine, summary = [], False
            for line in open(f):
                m = INV.match(line)
                if m:
                    mine.append((seed, *m.groups()))
                if line.startswith('SUMMARY '):
                    summary = True
                m = FN.match(line)
                if m:
                    lo, hi = int(m.group(2)), int(m.group(3))
                    e = fn[m.group(1)]
                    e[0] = lo if e[0] is None else min(e[0], lo)
                    e[1] = max(e[1], hi)
            if len(mine) != per_proc or not summary:
                errors.append(f'{kind} {prime}: {os.path.basename(f)} has {len(mine)}/{per_proc} invocations'
                              f'{"" if summary else ", no SUMMARY line"}')
            addr_within &= len({(x[4], x[5]) for x in mine}) <= 1
            inv.extend(mine)
        if len(inv) < 2:
            errors.append(f'{kind} {prime}: {len(inv)} completed invocations (need at least 2 to compare)')
            print(f'{kind:8s} {prime:12s}: {len(inv)} completed invocations; no comparison possible')
            ok_all = False
            continue
        d = lambda i: len({x[i] for x in inv})
        pc_same = d(1) == d(3) == 1            # instruction count and PC-trace hash
        idx_same = d(6) == d(7) == 1           # gather/scatter count and index-vector hash
        addr_same = d(4) == d(5) == 1          # operand-access count and address hash
        print(f'{kind:8s} {prime:12s}: {len(inv)} invocations from {len({x[0] for x in inv})} processes '
              f'(each a different secret key and public key)')
        print(f'    PC agreement:      {"YES" if pc_same else "NO"}  (instructions {min(int(x[1]) for x in inv)}..'
              f'{max(int(x[1]) for x in inv)}, distinct PC-trace hashes {d(3)}, outside-binary max {max(int(x[2]) for x in inv)})')
        print(f'    index agreement:   {"YES" if idx_same else "NO"}  (gather/scatter executions {sorted({int(x[6]) for x in inv})}, '
              f'distinct index-vector hashes {d(7)})')
        print(f'    address agreement: {"YES" if addr_same else "NO"} across processes, '
              f'{"YES" if addr_within else "NO"} within each process  (distinct address hashes {d(5)}, '
              f'operand accesses {sorted({int(x[4]) for x in inv})}; reported only, not part of the verdict)')
        if kind == 'chain':
            print(f'    verdict (PC + index): {"INVARIANT" if pc_same and idx_same else "NOT INVARIANT"}')
            ok_all &= pc_same and idx_same
        var = {k: v for k, v in fn.items() if v[0] != v[1]}
        if kind == 'exchange':
            print(f'    functions executed: {len(fn)}; with secret/public-key dependent instruction counts: {len(var)}')
            for k, (lo, hi) in sorted(var.items(), key=lambda kv: -(kv[1][1] - kv[1][0])):
                print(f'      VARIES {k}: {lo}..{hi}')
            for k, (lo, hi) in sorted(fn.items(), key=lambda kv: -kv[1][1])[:12]:
                print(f'      {"      " if lo == hi else "(var) "}{k}: {hi} insns')
for e in errors:
    print(f'ERROR: {e}', file=sys.stderr)
ok = ok_all and not errors
print(f'RESULT: {"PASS" if ok else "FAIL"}')
sys.exit(0 if ok else 1)
