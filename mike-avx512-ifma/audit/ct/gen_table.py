#!/usr/bin/env python3
"""Emit the instruction table used by pctrace: one line per instruction of the binary's .text
    <addr hex> <function id> <n mem operands> {<base reg|-> <index reg|-> <scale> <disp>}...
and a function-name table.  Memory operands of lea/nop/prefetch are skipped (no access); a vector
index register of vpgatherqq/vpscatterqq is emitted as zN; pctrace then reads zmmN of the tracee
and traces all eight lane addresses."""
import re, subprocess, sys
binary, out_tab, out_fn = sys.argv[1:4]
dis = subprocess.run(['objdump', '-d', '--no-show-raw-insn', binary], capture_output=True, text=True, check=True).stdout
REGS = ['r15', 'r14', 'r13', 'r12', 'rbp', 'rbx', 'r11', 'r10', 'r9', 'r8', 'rax', 'rcx', 'rdx', 'rsi', 'rdi', 'orig_rax', 'rip', 'cs', 'eflags', 'rsp']
mem = re.compile(r'(?:%[a-z]s:)?(-?0x[0-9a-f]+|\d+)?\((%\w+)?(?:,(%\w+))?(?:,(\d))?\)')
fn, names, rows = -1, [], []
for line in dis.splitlines():
    m = re.match(r'^([0-9a-f]+) <(.+)>:$', line)
    if m:
        names.append(m.group(2)); fn = len(names) - 1
        continue
    m = re.match(r'^\s*([0-9a-f]+):\s+(\S+)\s*(.*)$', line)
    if not m or fn < 0:
        continue
    addr, op, args = int(m.group(1), 16), m.group(2), m.group(3)
    if op in ('rep', 'repz', 'repnz', 'lock', 'notrack', 'bnd', 'data16', 'cs', 'ds'):
        parts = args.split(None, 1)
        op, args = parts[0], (parts[1] if len(parts) > 1 else '')
    ops = []
    if not (op.startswith(('lea', 'nop', 'prefetch')) or op in ('call', 'jmp') and '*' not in args):
        for mm in mem.finditer(re.sub(r'<[^>]*>', '', args)):
            disp, base, index, scale = mm.groups()
            if base == '%rip':
                continue
            b = base[1:] if base else '-'
            i = index[1:] if index else '-'
            if i != '-' and i.startswith('zmm'):
                assert op in ('vpgatherqq', 'vpscatterqq'), line      # 8 qword indices
                i = 'z' + i[3:]
            assert b == '-' or b in REGS, (line, b)
            assert i == '-' or i in REGS or i[0] == 'z', (line, i)
            ops.append((b, i, scale or '1', int(disp, 0) if disp else 0))
    rows.append(f'{addr:x} {fn} {len(ops)}' + ''.join(f' {b} {i} {s} {d}' for b, i, s, d in ops))
open(out_tab, 'w').write('\n'.join(rows) + '\n')
open(out_fn, 'w').write('\n'.join(names) + '\n')
