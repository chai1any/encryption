#!/usr/bin/env python3
"""Static constant-time audit of the compiled IFMA kernel inside a Release driver binary.

    python3 static_audit.py /tmp/mike-round6b-audit/fast-ifma.bin [root-regex ...]

Roots default to the kernel entry points (isogeny_chain_weil, vec_fp2_mul).  The script
  1. disassembles the binary, builds the direct call graph and takes the closure of the roots,
  2. for every function in the closure tabulates: conditional branches (with the instruction that
     set the flags and the source line from DWARF), indirect jumps/calls, div/idiv, rep-string ops,
     gathers/scatters (with the instruction that last defined the index vector), every transfer
     from a vector or mask register into a general-purpose register, cmov/setcc, and every
     general-purpose load from memory (grouped by source line),
  3. prints vpmadd52 counts per function.
The classification "public / secret" of each source line is done by a human in AUDIT.md; this tool
guarantees the table is complete (nothing in the closure is skipped)."""
import collections
import re
import subprocess
import sys

binary = sys.argv[1]
roots_re = [re.compile(r) for r in (sys.argv[2:] or [r'isogeny_chain_weil', r'^vec_fp2_mul$'])]

dis = subprocess.run(['objdump', '-d', '--no-show-raw-insn', binary], capture_output=True, text=True, check=True).stdout
funcs = collections.OrderedDict()
cur = None
for line in dis.splitlines():
    m = re.match(r'^([0-9a-f]+) <(.+)>:$', line)
    if m:
        cur = m.group(2)
        funcs[cur] = []
        continue
    m = re.match(r'^\s*([0-9a-f]+):\s+(\S+)\s*(.*)$', line)
    if m and cur:
        funcs[cur].append((int(m.group(1), 16), m.group(2), re.sub(r'\s+#.*$', '', m.group(3)).strip()))

calls = {f: set() for f in funcs}
for f, ins in funcs.items():
    for addr, op, args in ins:
        if op in ('call', 'jmp') or (op.startswith('j')):
            m = re.search(r'<([^>+]+)(\+0x[0-9a-f]+)?>', args)
            if m and m.group(1) != f and m.group(1) in funcs and (op == 'call' or m.group(2) is None):
                calls[f].add(m.group(1))
roots = [f for f in funcs if any(r.search(f) for r in roots_re)]
closure, todo = [], list(roots)
while todo:
    f = todo.pop()
    if f in closure:
        continue
    closure.append(f)
    todo.extend(sorted(calls[f]))

FLAG_SETTERS = re.compile(r'^(cmp|test|sub|add|dec|inc|and|or|xor|neg|shr|shl|sar|sal|adc|sbb|adcx|adox|bt|kortest|ktest|vptest|vucomis|vcomis|ucomis|comis|imul|mul|popcnt|lzcnt|tzcnt|bsf|bsr|andn|blsr|blsi|rol|ror|shld|shrd)')
NONFLAG = re.compile(r'^(mulx|adcx_never)')
VEC_TO_GP = re.compile(r'^(vmovq|vmovd|movq|movd|vpextr[bwdq]|pextr[bwdq]|kmov[bwdq]|vmovmskp[sd]|vpmovmskb|vcvt\w+2si)\b')
GP = r'%(r[a-d]x|r[sd]i|r[sb]p|r\d+[dwb]?|e[a-d]x|e[sd]i|e[sb]p|[a-d][lh]|[sd]il|[a-d]x)'


def lines_for(addrs):
    if not addrs:
        return {}
    out = subprocess.run(['addr2line', '-e', binary, '-i', '-a'] + [hex(a) for a in addrs], capture_output=True, text=True).stdout
    res, cur_a = {}, None
    for l in out.splitlines():
        if l.startswith('0x'):
            cur_a = int(l, 16)
            res[cur_a] = []
        else:
            l = re.sub(r'^.*/(src/src|src|mike-[^/]+)/', '', l.replace(' (inlined by) ', ''))
            l = re.sub(r' \(discriminator \d+\)', '', l)
            res[cur_a].append(l)
    return {a: ' <- '.join(v) for a, v in res.items()}


print(f'# static audit of {binary}')
print(f'# roots: {roots}')
print(f'# closure ({len(closure)} functions): ')
tot = collections.Counter()
for f in closure:
    ins = funcs[f]
    c = collections.Counter()
    for addr, op, args in ins:
        if op.startswith('j') and op != 'jmp':
            c['jcc'] += 1
        if op in ('jmp', 'call') and '*' in args:
            c['indirect'] += 1
        if op in ('div', 'idiv') or op.startswith(('div', 'idiv')) and not op.startswith('divs') and not op.startswith('divp'):
            c['div'] += 1
        if op.startswith('rep'):
            c['rep'] += 1
        if 'gather' in op:
            c['gather'] += 1
        if 'scatter' in op:
            c['scatter'] += 1
        if op.startswith('cmov'):
            c['cmov'] += 1
        if op.startswith('set') and len(op) <= 6:
            c['setcc'] += 1
        if op == 'vpmadd52luq':
            c['madd52lo'] += 1
        if op == 'vpmadd52huq':
            c['madd52hi'] += 1
        if op == 'call':
            c['call'] += 1
        if VEC_TO_GP.match(op) and re.search(GP + r'$', args) and re.search(r'%(xmm|ymm|zmm|k)\d', args.split(',')[0]):
            c['vec->gp'] += 1
    tot.update(c)
    print(f'  {f}: {len(ins)} insns; ' + ', '.join(f'{k}={v}' for k, v in sorted(c.items())) + ('; calls ' + ', '.join(sorted(calls[f])) if calls[f] else ''))
print('# totals: ' + ', '.join(f'{k}={v}' for k, v in sorted(tot.items())))
print(f"# div/idiv in closure: {tot['div']}; indirect jumps/calls: {tot['indirect']}; vector/mask->GP transfers: {tot['vec->gp']}")

for f in closure:
    ins = funcs[f]
    print(f'\n## {f}')
    br = [(i, a, op, args) for i, (a, op, args) in enumerate(ins) if op.startswith('j') and op != 'jmp']
    src = lines_for([a for _, a, _, _ in br])
    groups = collections.OrderedDict()
    for i, a, op, args in br:
        setter = None
        for k in range(i - 1, max(-1, i - 40), -1):
            pop = ins[k][1]
            if FLAG_SETTERS.match(pop) and not pop.startswith('mulx'):
                setter = f'{pop} {ins[k][2]}'
                break
        tgt = re.sub(r'<.*\+', '<+', args)
        kind = 'backward' if re.match(r'^[0-9a-f]+', args) and int(args.split()[0], 16) <= a else 'forward'
        groups.setdefault(src.get(a, '?'), []).append(f'{a:x}: {op} ({kind})  flags from: {setter}')
    print(f'conditional branches: {len(br)}')
    for s, items in groups.items():
        print(f'  [{s}]')
        for it in items:
            print(f'      {it}')
    # rep string ops
    for i, (a, op, args) in enumerate(ins):
        if op.startswith('rep'):
            cnt = None
            for k in range(i - 1, max(-1, i - 12), -1):
                if re.search(r'%[er]cx$', ins[k][2]) and ins[k][1].startswith(('mov', 'lea')):
                    cnt = f'{ins[k][1]} {ins[k][2]}'
                    break
            print(f'  rep: {a:x}: {op} {args}   count set by: {cnt}   [{lines_for([a]).get(a)}]')
    # gathers/scatters
    gs = [(i, a, op, args) for i, (a, op, args) in enumerate(ins) if 'gather' in op or 'scatter' in op]
    if gs:
        src = lines_for([a for _, a, _, _ in gs])
        defs = collections.Counter()
        mdefs = collections.Counter()

        def last_def(i, reg, depth=0):
            # nearest preceding (linear order) instruction whose destination is `reg`; register copies are followed
            for k in range(i - 1, -1, -1):
                pop, pargs = ins[k][1], ins[k][2]
                is_dest = re.search(r'%' + reg + r'(\{%k\d\}(\{z\})?)?$', pargs) if not pop.startswith('vpscatter') else None
                if pop.startswith('vpgather') and re.search(r'\{%' + reg + r'\}$', pargs):
                    return 'ZEROED by previous gather (mask consumed)'
                if is_dest:
                    mcp = re.match(r'^%((?:zmm|k)\d+),%' + reg + '$', pargs)
                    if pop in ('vmovdqa64', 'kmovb', 'kmovw', 'kmovq') and mcp and depth < 6:
                        return last_def(k, mcp.group(1), depth + 1)
                    return re.sub(r'%zmm\d+', '%zmm', re.sub(r'-?0x[0-9a-f]+\(%r[sb]p\)', 'STACK', f'{pop} {pargs}'))
            return 'function entry'
        for i, a, op, args in gs:
            m = re.search(r'\(%\w+,%(zmm\d+),8\)', args)
            idx = m.group(1) if m else '?'
            km = re.search(r'\{%(k\d)\}', args).group(1)
            line = [l for l in src.get(a, '?').split(' <- ') if 'intrin' not in l][:1]
            defs[(op, line[0] if line else '?', last_def(i, idx))] += 1
            mdefs[(op, last_def(i, km))] += 1
        print(f'gathers/scatters: {len(gs)}')
        for (op, s, d), n in sorted(defs.items(), key=lambda x: -x[1]):
            print(f'  {n:3d} x {op} [{s}] index vector defined by (nearest preceding def, copies followed): {d}')
        for (op, d), n in sorted(mdefs.items(), key=lambda x: -x[1]):
            print(f'  {n:3d} x {op} write-mask defined by: {d}')
    # mask-register writers
    kw = collections.Counter()
    for a, op, args in ins:
        if re.search(r'%k\d$', args):
            kw[(op, re.sub(r'%k\d', '%k', re.sub(r'%zmm\d+', '%zmm', re.sub(r'%(e[a-z]+|r\d+d)', '%gp32', args))))] += 1
    if kw:
        print('mask-register writers: ' + '; '.join(f'{o} {a} x{n}' for (o, a), n in kw.most_common()))
    # vector -> GP transfers
    v2g = [(a, op, args) for a, op, args in ins
           if VEC_TO_GP.match(op) and re.search(GP + r'$', args) and re.search(r'%(xmm|ymm|zmm|k)\d', args.split(',')[0])]
    if v2g:
        src = lines_for([a for a, _, _ in v2g])
        agg = collections.Counter()
        for a, op, args in v2g:
            agg[(op, args.split(',')[-1], re.sub(r':\d+', ':*', src.get(a, '?').split(' <- ')[0]))] += 1
        print(f'vector/mask -> GP transfers: {len(v2g)}')
        for (op, dst, s), n in agg.most_common():
            print(f'  {n:3d} x {op} %xmm -> {dst}  [{s}]')
        # what loads those xmm registers (GP->xmm or memory->xmm)?
        srcs = collections.Counter()
        for a, op, args in ins:
            if op in ('vmovq', 'vmovd', 'vpinsrq') and re.search(r'%xmm\d+$', args):
                srcs[(op, re.sub(r'-?0x[0-9a-f]+\(%r[sb]p\)', 'STACKSLOT', re.sub(GP, '%gp', re.sub(r'%xmm\d+', '%xmm', args))))] += 1
        print('  xmm registers written by: ' + '; '.join(f'{o} {a} x{n}' for (o, a), n in srcs.most_common()))
    # GP loads from memory, grouped by source line
    loads = [(a, op, args) for a, op, args in ins
             if re.match(r'^(mov|movz|movs|movabs|add|sub|cmp|test|and|or|xor|lea|imul)', op) and not op.startswith('lea')
             and '(' in args.split(',')[0] and re.search(GP + r'$', args)]
    if loads:
        src = lines_for([a for a, _, _ in loads])
        byline = collections.Counter()
        ex = {}
        for a, op, args in loads:
            s = src.get(a, '?')
            byline[s] += 1
            ex.setdefault(s, f'{op} {args}')
        print(f'general-purpose loads from memory: {len(loads)} (by source line)')
        for s, n in byline.most_common():
            print(f'  {n:3d} x [{s}] e.g. {ex[s]}')
    idxmem = collections.Counter()
    for a, op, args in ins:
        for m in re.finditer(r'\((%\w+)?,(%r\w+),(\d)\)', args):
            idxmem[(op.split()[0], m.group(0))] += 1
    if idxmem:
        print('memory operands with a GP index register (op, operand, count): ' + '; '.join(f'{o} {m} x{n}' for (o, m), n in idxmem.most_common(12)) + (' ...' if len(idxmem) > 12 else ''))
