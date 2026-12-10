#!/usr/bin/env python3
"""Count vpmadd52 instructions per compiled kernel function and attribute those of `mul` and
`square` whose multiplicand is the broadcast TOP constant (= the Montgomery reduction).
    python3 count_madd.py <binary> <TOP hex, e.g. 0x13d0 | 0xa40000000>"""
import re, subprocess, sys
binary, top = sys.argv[1], sys.argv[2]
dis = subprocess.run(['objdump', '-d', '--no-show-raw-insn', binary], capture_output=True, text=True, check=True).stdout
funcs, cur = {}, None
for line in dis.splitlines():
    m = re.match(r'^[0-9a-f]+ <(.+)>:$', line)
    if m:
        cur = m.group(1); funcs[cur] = []; continue
    m = re.match(r'^\s*[0-9a-f]+:\s+(.*)$', line)
    if m and cur:
        funcs[cur].append(re.sub(r'\s+#.*', '', m.group(1)).strip())
for name, ins in funcs.items():
    n = sum(1 for s in ins if s.startswith('vpmadd52'))
    if not n:
        continue
    msg = f'{name}: {sum(1 for s in ins if s.startswith("vpmadd52l"))} vpmadd52luq + {sum(1 for s in ins if s.startswith("vpmadd52h"))} vpmadd52huq = {n}'
    if name in ('mul', 'square'):
        gp = reg = None
        red = 0
        for s in ins:
            if s.startswith('mov') and re.search(r'\$' + top + r',', s):
                gp = s.split(',')[-1]
                gp = '%r' + gp[2:] if gp.startswith('%e') else re.sub(r'^(%r\d+)d$', r'\1', gp)
            m = re.match(r'vpbroadcastq (%\w+),(%zmm\d+)', s)
            if m and gp and m.group(1) == gp:
                reg = m.group(2)
            elif reg and re.search(r',' + reg + r'$', s) and not s.startswith('vpmadd52'):
                reg = None        # register overwritten
            if reg and s.startswith('vpmadd52') and reg in s.split()[1].split(',')[:2]:
                red += 1
        msg += f'; with TOP={top} as multiplicand (REDC): {red}; schoolbook product: {n - red}'
    print(msg)
