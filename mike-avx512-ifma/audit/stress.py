#!/usr/bin/env python3
"""Exact-integer differential stress of an IFMA kernel at Field level (driver for stress.c).

    python3 stress.py fast|conservative /path/to/<prime>-ifma.stress [--random LANES] [--seed S]

Every result is judged with Python big integers:
  mul/square/convert : raw output limbs == exact Montgomery value (T + Q p)/R52, low limbs normalized,
                       and < 2p whenever the operands are within the chain precondition (< 64p)
  hadamard           : every coordinate == sum(+-x_j) + 32p exactly, all limbs < 2^52
  pack / unpack      : exact conversion; unpack returns the canonical residue in [0,p)
  *FP, FP2, DBL, EVAL: kernel == upstream sat64 scalar code == Python model (Montgomery-64 domain)
Probes that deliberately violate a documented precondition are reported separately ("beyond").
"""
import argparse
import random
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

M52 = (1 << 52) - 1
U64 = (1 << 64) - 1
OP = dict(MUL=1, SQR=2, CONV_SIMD=3, CONV_SAT=4, HAD=5, PACK=6, UNPACK=7, MULFP=8, FP2MUL=9, DBL=10, EVAL=11,
          SQRFP=12, INFO=13, CHAIN=14)
T2W = [0, 1, 2, 3, 2, 4, 5, 6, 1, 7, 4, 8, 3, 8, 6, 9]

ap = argparse.ArgumentParser()
ap.add_argument('prime', choices=['fast', 'conservative'])
ap.add_argument('exe')
ap.add_argument('--random', type=int, default=100000, help='random lanes per arithmetic op')
ap.add_argument('--seed', type=int, default=20261205)
args = ap.parse_args()

if args.prime == 'fast':
    NW, N, COF, E = 10, 13, 317, 628
else:
    NW, N, COF, E = 12, 15, 41, 758
p = COF * (1 << E) - 1
B = 1 << 52
R = 1 << (52 * N)
R64 = 1 << (64 * NW)
TOP = (p + 1) >> (52 * (N - 1))
NPINV = (-pow(p, -1, R)) % R
C_SIMD = R * R * pow(R64, -1, p) % p
C_SAT = R64 % p
R64INV = pow(R64, -1, p)
rng = random.Random(args.seed)


def redc(t):
    q = (t * NPINV) % R
    v, rem = divmod(t + q * p, R)
    assert rem == 0
    return v


def limbs_of(v):
    out = [(v >> (52 * i)) & M52 for i in range(N - 1)]
    out.append(v >> (52 * (N - 1)))
    return out


def val(limbs):
    return sum(x << (52 * i) for i, x in enumerate(limbs))


def enc_field(lanes):            # lanes: 8 lists of N raw limbs
    return b''.join(struct.pack('<%dQ' % N, *l) for l in lanes)


def dec_field(buf, off):
    lanes = [list(struct.unpack_from('<%dQ' % N, buf, off + 8 * N * k)) for k in range(8)]
    return lanes, off + 64 * N


def enc_fp(v):
    return v.to_bytes(8 * NW, 'little')


def dec_fp(buf, off, count):
    return [int.from_bytes(buf[off + 8 * NW * k:off + 8 * NW * (k + 1)], 'little') for k in range(count)], off + 8 * NW * count


class Tally:
    def __init__(self):
        self.rows = {}
        self.fail = []

    def add(self, key, ok, detail=None, n=1):
        r = self.rows.setdefault(key, [0, 0])
        r[0] += n
        if not ok:
            r[1] += n
            if len(self.fail) < 20:
                self.fail.append((key, detail))


T = Tally()
BEYOND = []          # (description, outcome)
records = []         # (bytes, checker)
maxratio = {'mul': 0.0, 'sqr': 0.0}


def chunk8(seq, fill):
    seq = list(seq)
    while len(seq) % 8:
        seq.append(fill)
    return [seq[i:i + 8] for i in range(0, len(seq), 8)]


# --------------------------------------------------------------------------------------------
# value sets
# --------------------------------------------------------------------------------------------
EXT = {
    '0': 0, '1': 1, '2': 2, 'p-1': p - 1, 'p': p, 'p+1': p + 1, '2p-1': 2 * p - 1, '2p': 2 * p,
    '64p-1': 64 * p - 1, '64p+63 (all low limbs max, top=64TOP-1)': 64 * p + 63,
    'B^(N-1)-1': B ** (N - 1) - 1, 'B^(N-1)': B ** (N - 1), 'R-1 (all limbs 2^52-1)': R - 1,
    'alt A': val([0xAAAAAAAAAAAAA] * N), 'alt 5': val([0x5555555555555] * N),
    'alt max/0': val([M52 if i % 2 == 0 else 0 for i in range(N)]),
    'alt 0/max': val([0 if i % 2 == 0 else M52 for i in range(N)]),
    '(p-1)/2': (p - 1) // 2, 'R mod p': R % p, 'R64 mod p': R64 % p,
}
for i in range(N):
    EXT[f'hot limb {i} = 2^52-1'] = M52 << (52 * i)
    EXT[f'limb {i} = 1'] = 1 << (52 * i)
EXT_IN = {k: v for k, v in EXT.items() if v < 64 * p}     # inside the chain precondition


def rand_value():
    c = rng.randrange(6)
    if c == 0:
        return rng.randrange(p)
    if c == 1:
        return rng.randrange(2 * p)
    if c == 2:
        return rng.randrange(64 * p)
    if c == 3:
        return rng.randrange(R)
    if c == 4:
        return val([rng.choice((0, 1, M52, M52 - 1, 1 << 51, rng.getrandbits(52))) for _ in range(N)])
    return 64 * p - 1 - rng.getrandbits(rng.choice((8, 64, 300)))


# --------------------------------------------------------------------------------------------
# MUL / SQR
# --------------------------------------------------------------------------------------------
def check_redc(key, a, b, got_limbs, kind):
    exp = redc(a * b)
    low_ok = all(x <= M52 for x in got_limbs[:-1])
    ok = low_ok and val(got_limbs) == exp
    if ok and a < 64 * p and b < 64 * p:
        ok = exp < 2 * p
        maxratio[kind] = max(maxratio[kind], exp / p)
    T.add(key, ok, (hex(a), hex(b)))


def add_mul(pairs, key):
    for group in chunk8(pairs, (0, 0)):
        payload = struct.pack('<II', OP['MUL'], 0) + enc_field([limbs_of(a) for a, _ in group]) + enc_field([limbs_of(b) for _, b in group])

        def chk(buf, off, group=group):
            r1, off = dec_field(buf, off)
            r2, off = dec_field(buf, off)
            for k, (a, b) in enumerate(group):
                check_redc(key, a, b, r1[k], 'mul')
                T.add(key + ' (out aliases a)', r1[k] == r2[k], (hex(a), hex(b)))
            return off
        records.append((payload, chk))


def add_sqr(vals, key):
    for group in chunk8(vals, 0):
        payload = struct.pack('<II', OP['SQR'], 0) + enc_field([limbs_of(a) for a in group])

        def chk(buf, off, group=group):
            r1, off = dec_field(buf, off)
            r2, off = dec_field(buf, off)
            for k, a in enumerate(group):
                check_redc(key, a, a, r1[k], 'sqr')
                T.add(key + ' (out aliases a)', r1[k] == r2[k], hex(a))
            return off
        records.append((payload, chk))


ext_vals = list(EXT.values())
add_mul([(a, b) for a in ext_vals for b in ext_vals], 'mul extremes x extremes (all values < R)')
add_mul([(a, rand_value()) for a in ext_vals for _ in range(8)], 'mul extreme x random')
add_mul([(rand_value(), rand_value()) for _ in range(args.random)], 'mul random')
add_sqr(ext_vals, 'square extremes')
add_sqr([rand_value() for _ in range(args.random)], 'square random')


# beyond precondition: a multiplicand limb >= 2^52 (cannot arise from values < R with normalized limbs)
def add_beyond_mul(desc, la, lb):
    payload = struct.pack('<II', OP['MUL'], 0) + enc_field([la] * 8) + enc_field([lb] * 8)

    def chk(buf, off):
        r1, off = dec_field(buf, off)
        _, off = dec_field(buf, off)
        a, b = val(la), val(lb)
        true = redc(a * b) if True else None
        trunc = redc(val([x & M52 for x in la]) * val([x & M52 for x in lb]))
        got = val(r1[0])
        if got == true:
            res = 'still exact'
        elif got == trunc:
            res = 'WRONG (equals the product of the operands with bits >= 52 of each limb dropped: silent truncation by vpmadd52); congruent mod p: %s' % ((got - true) % p == 0)
        else:
            res = 'WRONG (neither exact nor truncated model)'
        BEYOND.append((desc, res))
        return off
    records.append((payload, chk))


one = limbs_of(1)
x = limbs_of(p - 1); x[N - 1] = 1 << 52
add_beyond_mul('mul: top limb of a = 2^52 exactly (value >= R), b = 1', x, one)
x = limbs_of(p - 1); x[N - 1] = (1 << 52) + TOP
add_beyond_mul('mul: top limb of a = 2^52 + TOP, b = 1', x, one)
x = limbs_of(p - 1); x[3] = (1 << 52) + 5
add_beyond_mul('mul: unnormalized inner limb a[3] = 2^52+5, b = p-1', x, limbs_of(p - 1))


def add_chain_r1():
    # R-1 squared gives an unmasked top limb >= 2^52; feed it straight back into mul
    payload = struct.pack('<II', OP['SQR'], 0) + enc_field([limbs_of(R - 1)] * 8)

    def chk(buf, off):
        r1, off = dec_field(buf, off)
        _, off = dec_field(buf, off)
        BEYOND.append(('square(R-1): output top limb', '%#x (%s 2^52); value/p = %.4g' % (r1[0][-1], '>=' if r1[0][-1] > M52 else '<', val(r1[0]) / p)))
        return off
    records.append((payload, chk))


add_chain_r1()

# --------------------------------------------------------------------------------------------
# convert
# --------------------------------------------------------------------------------------------
for opname, c in (('CONV_SIMD', C_SIMD), ('CONV_SAT', C_SAT)):
    vals = ext_vals + [rand_value() for _ in range(2000)]
    for group in chunk8(vals, 0):
        payload = struct.pack('<II', OP[opname], 0) + enc_field([limbs_of(a) for a in group])

        def chk(buf, off, group=group, c=c, opname=opname):
            r, off = dec_field(buf, off)
            for k, a in enumerate(group):
                exp = redc(a * c)
                T.add('convert ' + opname, val(r[k]) == exp and all(x <= M52 for x in r[k][:-1]) and exp < 2 * p, hex(a))
            return off
        records.append((payload, chk))

# --------------------------------------------------------------------------------------------
# hadamard
# --------------------------------------------------------------------------------------------
def had_expect(pt):
    return [sum((-1) ** bin(r & j).count('1') * pt[j] for j in range(16)) + 32 * p for r in range(16)]


def add_had(points, key, expect_ok=True, desc=None):
    for pt in points:
        payload = struct.pack('<II', OP['HAD'], 0) + enc_field([limbs_of(v) for v in pt[:8]]) + enc_field([limbs_of(v) for v in pt[8:]])

        def chk(buf, off, pt=pt):
            r0, off = dec_field(buf, off)
            r1, off = dec_field(buf, off)
            got = r0 + r1
            exp = had_expect(pt)
            good = [val(got[r]) == exp[r] and all(x <= M52 for x in got[r]) for r in range(16)]
            if expect_ok:
                for r in range(16):
                    T.add(key, good[r] and 0 <= exp[r] < 64 * p * (1 if max(pt) < 2 * p else 2), [hex(v) for v in pt])
            else:
                BEYOND.append((desc, 'all 16 coordinates exact' if all(good) else 'WRONG in %d/16 coordinates (true value of first bad coordinate: %.3f p)' % (16 - sum(good), exp[good.index(False)] / p)))
            return off
        records.append((payload, chk))


hx = [0, 1, p - 1, p, p + 1, 2 * p - 1]
pts = []
for a in hx:
    for b in hx:
        pts.append([a if k % 2 == 0 else b for k in range(16)])
        pts.append([a if k == 0 else b for k in range(16)])
        for row in (1, 2, 3, 4, 8, 5, 10, 15):
            pts.append([a if bin(k & row).count('1') % 2 else b for k in range(16)])
add_had(pts, 'hadamard extremes (0,1,p-1,p,p+1,2p-1; sign-adversarial layouts), coordinates')
add_had([[rng.randrange(2 * p) for _ in range(16)] for _ in range(max(1, args.random // 16))], 'hadamard random (< 2p), coordinates')
add_had([[rng.choice((0, 2 * p - 1, p, rng.randrange(2 * p))) for _ in range(16)] for _ in range(2000)], 'hadamard random mix of {0, p, 2p-1, random}, coordinates')
# real margin: inputs up to 4p keep every row non-negative
pts4 = []
for row in (1, 2, 4, 8, 15, 6):
    pts4.append([4 * p if bin(k & row).count('1') % 2 else 0 for k in range(16)])
pts4.append([4 * p] * 16)
add_had(pts4, 'hadamard margin: inputs = 4p in the negated half (row value exactly 0) / all 4p, coordinates')
add_had([[4 * p + 1 if bin(k & 1).count('1') % 2 else 0 for k in range(16)]], None, False,
        'hadamard: inputs 4p+1 in the eight negated positions of row 1 (true row value -8)')
add_had([[64 * p - 1] * 16], None, False, 'hadamard of hadamard outputs (all 16 inputs = 64p-1, row 0 = 1056p-16)')
add_had([[(R - 1) // 16] * 16], None, False, 'hadamard: all inputs = (R-1)/16 (row 0 = R-1+32p >= B^N, top carry dropped)')

# --------------------------------------------------------------------------------------------
# pack / unpack
# --------------------------------------------------------------------------------------------
mont = lambda v: v * R64 % p
fp_ext = [0, 1, 2, p - 1, p - 2, mont(1), mont(p - 1), mont(2), (p - 1) // 2, 1 << (64 * NW - 4) if (1 << (64 * NW - 4)) < p else 1,
          (1 << 624) - 1, 1 << 52, (1 << 64) - 1, 1 << 64]
fp_ext += [(1 << (52 * i)) for i in range(N) if (1 << (52 * i)) < p] + [((1 << (64 * w + 64)) - 1) % p for w in range(NW)]
pack_vals = fp_ext + [p, p + 1, R64 - 1, R64 - p] + [rng.randrange(p) for _ in range(4000)] + [rng.randrange(R64) for _ in range(500)]
for group in chunk8(pack_vals, 0):
    payload = struct.pack('<II', OP['PACK'], 0) + b''.join(enc_fp(v) for v in group)

    def chk(buf, off, group=group):
        r, off = dec_field(buf, off)
        for k, v in enumerate(group):
            exp = redc(v * C_SIMD)
            T.add('pack (incl. non-canonical 64-bit inputs)', val(r[k]) == exp and exp < 2 * p and exp % p == v * R * R64INV % p, hex(v))
        return off
    records.append((payload, chk))

unp_vals = [0, 1, p - 1, p, p + 1, 2 * p - 1, 2 * p, 32 * p, 63 * p, 64 * p - 1, R - 1, B ** (N - 1) - 1]
unp_vals += [k * p for k in range(3, 64)] + [k * p + d for k in (0, 1, 31, 63) for d in (1, 2, p - 1, p - 2)]
unp_vals += [(1 * R * R64INV) % p, ((p - 1) * R * R64INV) % p]      # values whose image is 1 and p-1
unp_vals += [rng.randrange(64 * p) for _ in range(6000)] + [rng.randrange(R) for _ in range(2000)]
for group in chunk8(unp_vals, 0):
    payload = struct.pack('<II', OP['UNPACK'], 0) + enc_field([limbs_of(v) for v in group])

    def chk(buf, off, group=group):
        r, off = dec_fp(buf, off, 8)
        for k, v in enumerate(group):
            exp = v * R64 * pow(R, -1, p) % p
            T.add('unpack -> canonical [0,p) (inputs up to R-1, multiples of p)', r[k] == exp and r[k] < p, hex(v))
        return off
    records.append((payload, chk))

# --------------------------------------------------------------------------------------------
# end-to-end field ops against upstream sat64 (canonical Montgomery-64 inputs)
# --------------------------------------------------------------------------------------------
fpv = fp_ext
pairs = [(a, b) for a in fpv for b in fpv] + [(rng.randrange(p), rng.randrange(p)) for _ in range(20000)]
for group in chunk8(pairs, (0, 0)):
    payload = struct.pack('<II', OP['MULFP'], 0) + b''.join(enc_fp(a) for a, _ in group) + b''.join(enc_fp(b) for _, b in group)

    def chk(buf, off, group=group):
        got, off = dec_fp(buf, off, 8)
        ref, off = dec_fp(buf, off, 8)
        for k, (a, b) in enumerate(group):
            exp = a * b * R64INV % p
            T.add('pack->mul->unpack == upstream fp_mul == a*b/R64 mod p', got[k] == exp == ref[k], (hex(a), hex(b)))
        return off
    records.append((payload, chk))
for group in chunk8(fpv + [rng.randrange(p) for _ in range(20000)], 0):
    payload = struct.pack('<II', OP['SQRFP'], 0) + b''.join(enc_fp(a) for a in group)

    def chk(buf, off, group=group):
        got, off = dec_fp(buf, off, 8)
        ref, off = dec_fp(buf, off, 8)
        for k, a in enumerate(group):
            exp = a * a * R64INV % p
            T.add('pack->square->unpack == upstream fp_sqr == a^2/R64 mod p', got[k] == exp == ref[k], hex(a))
        return off
    records.append((payload, chk))

small = [0, 1, p - 1, mont(1), mont(p - 1), (p - 1) // 2]
quads = [(a, b, c, d) for a in small for b in small for c in small for d in small]
quads += [tuple(rng.randrange(p) for _ in range(4)) for _ in range(8000)]
for group in chunk8(quads, (0, 0, 0, 0)):
    payload = struct.pack('<II', OP['FP2MUL'], 0) + b''.join(enc_fp(q[0]) + enc_fp(q[1]) for q in group) + b''.join(enc_fp(q[2]) + enc_fp(q[3]) for q in group)

    def chk(buf, off, group=group):
        got, off = dec_fp(buf, off, 16)
        ref, off = dec_fp(buf, off, 16)
        for k, (ar, ai, br, bi) in enumerate(group):
            ere = (ar * br - ai * bi) * R64INV % p
            eim = (ar * bi + ai * br) * R64INV % p
            T.add('vec_fp2_mul == upstream fp2_mul == Python', got[2 * k] == ere == ref[2 * k] and got[2 * k + 1] == eim == ref[2 * k + 1], (hex(ar), hex(ai), hex(br), hex(bi)))
        return off
    records.append((payload, chk))


# --------------------------------------------------------------------------------------------
# theta doubling / evaluation with extreme coordinates
# --------------------------------------------------------------------------------------------
def mm(a, b):
    return a * b * R64INV % p


def had_f(v):
    return [sum((-1) ** bin(r & j).count('1') * v[j] for j in range(16)) % p for r in range(16)]


def dbl_model(pt, hs, null, count):
    xv = list(pt)
    for _ in range(count):
        xv = [mm(a, a) for a in xv]
        xv = had_f(xv)
        xv = [mm(a, a) for a in xv]
        xv = [mm(xv[i], hs[T2W[i]]) for i in range(16)]
        xv = had_f(xv)
        xv = [mm(xv[i], null[T2W[i]]) for i in range(16)]
    return xv


def eval_model(pt, null, dual):
    xv = list(pt)
    if dual:
        xv = had_f(xv)
    xv = [mm(a, a) for a in xv]
    xv = had_f(xv)
    return [mm(xv[i], null[T2W[i]]) for i in range(16)]


def theta_coord():
    return rng.choice((0, 1, p - 1, mont(1), mont(p - 1))) if rng.randrange(3) == 0 else rng.randrange(p)


theta_cases = []
for a in (0, mont(1), mont(p - 1), p - 1, 1):
    theta_cases.append(([a] * 16, [a] * 10, [a] * 10))
for _ in range(600):
    theta_cases.append(([theta_coord() for _ in range(16)], [theta_coord() for _ in range(10)], [theta_coord() for _ in range(10)]))
for idx, (pt, hs, null) in enumerate(theta_cases):
    count = (1, 2, 5)[idx % 3]
    payload = struct.pack('<II', OP['DBL'], count) + b''.join(map(enc_fp, pt)) + b''.join(map(enc_fp, hs)) + b''.join(map(enc_fp, null))

    def chk(buf, off, pt=pt, hs=hs, null=null, count=count):
        got, off = dec_fp(buf, off, 16)
        ref, off = dec_fp(buf, off, 16)
        T.add('dbl_iter (1,2,5 doublings; coords incl. 0,1,p-1) == theta_DBL_iter_weil == Python, points', got == ref == dbl_model(pt, hs, null, count), None)
        return off
    records.append((payload, chk))
    dual = idx % 2
    payload = struct.pack('<II', OP['EVAL'], dual) + b''.join(map(enc_fp, pt)) + b''.join(map(enc_fp, null))

    def chk(buf, off, pt=pt, null=null, dual=dual):
        got, off = dec_fp(buf, off, 16)
        ref, off = dec_fp(buf, off, 16)
        T.add('eval (dual 0/1) == isogeny_weil_eval == Python, points', got == ref == eval_model(pt, null, dual), None)
        return off
    records.append((payload, chk))

# whole chain on arbitrary (non-geometric, adversarial) field inputs and many lengths: the kernel's
# isogeny_chain_weil against upstream's loop rebuilt from upstream's scalar pieces (ref_chain)
chain_cases = []
for ln in (1, 2, 3, 4, 5, 6, 7, 8, 9, 15, 16, 17, 31, 32, 33, 64, 65, 100):
    for mode in range(6):
        if mode < 4:
            a = (0, mont(1), p - 1, 1)[mode]
            vals = [a] * 62
        elif mode == 4:
            vals = [theta_coord() for _ in range(62)]
        else:
            vals = [rng.randrange(p) for _ in range(62)]
        chain_cases.append((ln, vals))
for ln, vals in chain_cases:
    payload = struct.pack('<II', OP['CHAIN'], ln) + b''.join(map(enc_fp, vals))

    def chk(buf, off, ln=ln):
        got, off = dec_fp(buf, off, 30)
        ref, off = dec_fp(buf, off, 30)
        T.add('isogeny_chain_weil (len 1..100; inputs all-0, all-1, all-(p-1), mixed, random) == upstream loop: codomain+precomp', got == ref, ln)
        return off
    records.append((payload, chk))

# --------------------------------------------------------------------------------------------
# run
# --------------------------------------------------------------------------------------------
info = struct.pack('<II', OP['INFO'], 0)
with tempfile.TemporaryDirectory() as tmp:
    fin, fout = Path(tmp) / 'in', Path(tmp) / 'out'
    fin.write_bytes(info + b''.join(r for r, _ in records))
    subprocess.run([args.exe, str(fin), str(fout)], check=True)
    buf = fout.read_bytes()
n_, nw_, top_, sz_ = struct.unpack_from('<4Q', buf, 0)
assert (n_, nw_, top_, sz_) == (N, NW, TOP, 8 * NW), (n_, nw_, top_, sz_)
off = 32
for _, chk in records:
    off = chk(buf, off)
assert off == len(buf), (off, len(buf))

print(f'# stress {args.prime}: N={N} NWORDS={NW} TOP={TOP:#x} exe={args.exe} seed={args.seed}')
bad = 0
for key, (n, f) in T.rows.items():
    print(f'{"PASS" if f == 0 else "FAIL"}  {n:>7} cases, {f} failures : {key}')
    bad += f
print(f'max observed REDC output / p for operands < 64p: mul {maxratio["mul"]:.12f}, square {maxratio["sqr"]:.12f} (proved bound: < 1 + 4096p/R = {1 + 4096 * p / R:.12f})')
print('beyond-precondition probes (informational, not failures):')
for d, r in BEYOND:
    print(f'  - {d}: {r}')
for key, detail in T.fail:
    print('FAILURE', key, detail)
print(f'TOTAL {sum(n for n, _ in T.rows.values())} checked cases, {bad} failures')
sys.exit(1 if bad else 0)
