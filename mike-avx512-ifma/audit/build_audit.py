"""Audit builds. Derived from src/build.py; adds:
  --kernel PATH   kernel source to audit (default: src/ifma.c)
  --tag NAME      prefix for produced executables when auditing another kernel (default: none)
  --sanitize      ASan+UBSan build of driver.c + kernel  ->  <prime>-ifma.san
  --stress        Field-level harness (audit/stress.c)   ->  <prime>-ifma.stress
  --stress-san    the same harness under ASan+UBSan      ->  <prime>-ifma.stress-san
  --check-chain   CHECK_CHAIN differential build         ->  <prime>-ifma.check
  --plain         the Release driver build               ->  <prime>-<backend>.bin
The pinned upstream archives are built with Release, -O3, LTO."""
import argparse
import os
from pathlib import Path
import shlex
import subprocess

HERE = Path(__file__).resolve().parent
SRCDIR = HERE.parent / 'src'
PIN = '6057473e460165cc8721c05dc3fbbb73a009d147'      # same pin as src/build.py
URL = 'https://github.com/tensor-MIKE/mike_c.git'      # same upstream as src/build.py
ROOT = Path(os.environ.get('MIKE_WORK', '/tmp/mike-ifma-audit')).resolve()
SRC = ROOT / 'src'
p = argparse.ArgumentParser()
p.add_argument('--source', default=URL, help='git URL or local clone containing PIN (used only when $MIKE_WORK/src is absent)')
p.add_argument('--kernel', default=str(SRCDIR / 'ifma.c'))
p.add_argument('--tag', default='')
p.add_argument('--prime', choices=['fast', 'conservative'])
for flag in ('sanitize', 'stress', 'stress-san', 'check-chain', 'plain'):
    p.add_argument('--' + flag, action='store_true')
args = p.parse_args()
KERNEL = str(Path(args.kernel).resolve())
SAN = ['-fsanitize=address,undefined', '-fno-sanitize-recover=all', '-fno-omit-frame-pointer']


def run(*cmd, cwd=None):
    subprocess.run(cmd, check=True, cwd=cwd)


ROOT.mkdir(exist_ok=True, parents=True)
if not SRC.exists():
    run('git', 'clone', '-q', '--no-checkout', args.source, SRC)
run('git', 'checkout', '-q', '--detach', PIN, cwd=SRC)
if subprocess.check_output(['git', 'diff', 'HEAD', '--name-only'], cwd=SRC):
    raise SystemExit('Pinned upstream checkout contains changes')
assert subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=SRC, text=True).strip() == PIN

for choice, prime in [('fast', 'p628_317'), ('conservative', 'p758_41')]:
    if args.prime and choice != args.prime:
        continue
    for backend in ['broadwell', 'ref']:
        build = ROOT / (choice + '-' + backend)
        target = 'benchmark_' + prime
        run('cmake', '-S', SRC, '-B', build, '-G', 'Unix Makefiles',
            '-DMIKE_BUILD_TYPE=' + backend, '-DMIKE_PRIME_CHOICE=' + choice,
            '-DCMAKE_BUILD_TYPE=Release')
        run('cmake', '--build', build, '-j8', '--target', target)
        directory = build / 'test' / 'CMakeFiles' / (target + '.dir')
        flags = []
        for line in (directory / 'flags.make').read_text().splitlines():
            if line.startswith(('C_DEFINES =', 'C_INCLUDES =', 'C_FLAGS =')):
                flags.extend(shlex.split(line.split('=', 1)[1]))
        link = shlex.split((directory / 'link.txt').read_text())
        libs = [str((build / 'test' / x).resolve()) for x in link if x.endswith('.a')]
        code = (SRC / 'src/nike/ref/lvlx/keygen.c').read_text()
        before = 'protocols_keygen(public_key_t *pk, secret_key_t *sk)'
        after = 'keygen_from_coins(public_key_t *pk, secret_key_t *sk, unsigned char xbytes[SECRETKEY_BYTES])'
        rng = '    unsigned char xbytes[SECRETKEY_BYTES];\n    randombytes(xbytes, SECRETKEY_BYTES);'
        assert code.count(before) == code.count(rng) == 1
        (build / 'coins.c').write_text(code.replace(before, after).replace(rng, ''))
        iso = (SRC / 'src/theta/ref/lvlx/isogeny_dim4.c').read_text()
        (build / 'hiip.h').write_text(iso[iso.index('static void'):iso.index('void\nisogeny_weil_compute_codomain')])
        ifma = ['-mavx512ifma', '-mavx512dq', '-mavx512vl', '-DIFMA', '-I' + str(build), '-I' + str(SRCDIR)]
        driver = [str(SRCDIR / 'driver.c'), str(build / 'coins.c')]
        cc = [link[0], *flags, '-g', '-no-pie']
        tag = args.tag
        if args.plain:
            if backend == 'broadwell':
                run(*cc, *ifma, KERNEL, *driver, *libs, '-lcrypto', '-o', ROOT / f'{choice}-{tag}ifma.bin')
            run(*cc, *driver, *libs, '-lcrypto', '-o', ROOT / f'{choice}-{backend}.bin')
        if backend != 'broadwell':
            continue
        if args.check_chain:
            run(*cc, *ifma, '-DCHECK_CHAIN', KERNEL, *driver, *libs, '-lcrypto', '-o', ROOT / f'{choice}-{tag}ifma.check')
        if args.sanitize:
            run(*cc, *SAN, *ifma, KERNEL, *driver, *libs, '-lcrypto', '-o', ROOT / f'{choice}-{tag}ifma.san')
        stress = [*ifma, f'-DKERNEL="{KERNEL}"', str(HERE / 'stress.c'), *libs, '-lcrypto']
        if args.stress:
            run(*cc, *stress, '-o', ROOT / f'{choice}-{tag}ifma.stress')
        if args.stress_san:
            run(*cc, *SAN, *stress, '-o', ROOT / f'{choice}-{tag}ifma.stress-san')
