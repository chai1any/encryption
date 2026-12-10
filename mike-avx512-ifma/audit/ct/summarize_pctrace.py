#!/usr/bin/env python3
"""Aggregate results/pctrace/*.txt (one file per traced process) into a verdict per prime and root."""
import collections, glob, os, re, sys
tag = sys.argv[1] if len(sys.argv) > 1 else ''
here = os.path.dirname(os.path.abspath(__file__))
ok_all = True
for kind in ('chain', 'exchange'):
    for prime in ('fast', 'conservative'):
        files = sorted(glob.glob(f'{here}/../results/pctrace/{tag}{kind}-{prime}-*.txt'))
        inv, fn = [], collections.defaultdict(lambda: [None, 0])
        for f in files:
            for line in open(f):
                m = re.match(r'invocation\s+\d+: insns (\d+) \(outside table (\d+)\)\s+pc-hash (\w+)\s+mem-operand accesses (\d+)\s+addr-hash (\w+)\s+gathers\+scatters (\d+) index-hash (\w+)', line)
                if m:
                    inv.append((os.path.basename(f), *m.groups()))
                m = re.match(r'\s+(\S.*?)\s+insns min (\d+) max (\d+)', line)
                if m:
                    lo, hi = int(m.group(2)), int(m.group(3))
                    e = fn[m.group(1)]
                    e[0] = lo if e[0] is None else min(e[0], lo)
                    e[1] = max(e[1], hi)
        if not inv:
            print(f'{kind:8s} {prime:12s}: no completed invocations yet ({len(files)} files)')
            continue
        d = lambda i: len({x[i] for x in inv})
        same = d(1) == d(3) == d(5) == d(7) == 1
        print(f'{kind:8s} {prime:12s}: {len(inv)} invocations from {len({x[0] for x in inv})} processes (each a different secret key and public key); '
              f'instructions {min(int(x[1]) for x in inv)}..{max(int(x[1]) for x in inv)}, outside-binary {max(int(x[2]) for x in inv)}; '
              f'distinct PC-trace hashes {d(3)}; distinct address-trace hashes {d(5)} ({inv[0][4]} operand accesses); '
              f'gather/scatter executions {inv[0][6]}, distinct index-vector hashes {d(7)}  => {"INVARIANT" if same else "NOT INVARIANT"}')
        if kind == 'chain':
            ok_all &= same
        var = {k: v for k, v in fn.items() if v[0] != v[1]}
        if kind == 'exchange':
            tot = sum(v[1] for v in fn.values())
            print(f'    functions executed: {len(fn)}; with secret/public-key dependent instruction counts: {len(var)}')
            for k, (lo, hi) in sorted(var.items(), key=lambda kv: -(kv[1][1] - kv[1][0])):
                print(f'      VARIES {k}: {lo}..{hi}')
            for k, (lo, hi) in sorted(fn.items(), key=lambda kv: -kv[1][1])[:12]:
                print(f'      {"      " if lo == hi else "(var) "}{k}: {hi} insns')
sys.exit(0 if ok_all else 1)
