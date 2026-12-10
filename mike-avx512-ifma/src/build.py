"""Build pinned, unmodified upstream archives and link a per-backend research driver."""
import argparse
import os
from pathlib import Path
import shlex
import subprocess
import sys

sys.dont_write_bytecode = True
from phases import sources

HERE = Path(__file__).resolve().parent
PIN = '6057473e460165cc8721c05dc3fbbb73a009d147'
URL = 'https://github.com/tensor-MIKE/mike_c.git'
ROOT = Path(os.environ.get('MIKE_WORK', '/tmp/mike-round5b')).resolve()
SRC = ROOT / 'src'
p = argparse.ArgumentParser()
p.add_argument('--source', default=URL)
p.add_argument('--profile', action='store_true')
p.add_argument('--only', choices=['ref','broadwell','ifma'])
p.add_argument('--prime', choices=['fast','conservative'])
p.add_argument('--legacy-link',action='store_true')
p.add_argument('--micro',action='store_true')
p.add_argument('--check-chain', action='store_true')
p.add_argument('--baseline-only', action='store_true')
args = p.parse_args()

def run(*cmd, cwd=None):
    subprocess.run(cmd, check=True, cwd=cwd)

ROOT.mkdir(exist_ok=True, parents=True)
if not SRC.exists():
    run('git', 'clone', '-q', '--no-checkout', args.source, SRC)
run('git', 'checkout', '-q', '--detach', PIN, cwd=SRC)
if subprocess.check_output(['git', 'diff', 'HEAD', '--name-only'], cwd=SRC):
    raise SystemExit('Pinned upstream checkout contains changes')
for choice, prime in [('fast', 'p628_317'), ('conservative', 'p758_41')]:
    if args.prime and choice != args.prime: continue
    for backend in ['broadwell', 'ref']:
        if args.only and backend != ('broadwell' if args.only=='ifma' else args.only): continue
        build = ROOT / (choice + '-' + backend)
        target = 'benchmark_' + prime
        run('cmake', '-S', SRC, '-B', build, '-G', 'Unix Makefiles',
            '-DMIKE_BUILD_TYPE=' + backend, '-DMIKE_PRIME_CHOICE=' + choice,
            '-DCMAKE_BUILD_TYPE=Release')
        run('cmake', '--build', build, '-j8', '--target', target)
        if args.baseline_only:
            run('taskset', '-c', os.getenv('MIKE_CPU','12'), build/'test'/target,
                '--iterations=12')
            continue
        directory = build/'test'/'CMakeFiles'/ (target+'.dir')
        flags = []
        for line in (directory/'flags.make').read_text().splitlines():
            if line.startswith(('C_DEFINES =','C_INCLUDES =','C_FLAGS =')):
                flags.extend(shlex.split(line.split('=',1)[1]))
        link = shlex.split((directory/'link.txt').read_text())
        libs = [str((build/'test'/x).resolve()) for x in link if x.endswith('.a')]
        code = (SRC/'src/nike/ref/lvlx/keygen.c').read_text()
        before = 'protocols_keygen(public_key_t *pk, secret_key_t *sk)'
        after = 'keygen_from_coins(public_key_t *pk, secret_key_t *sk, unsigned char xbytes[SECRETKEY_BYTES])'
        rng = '    unsigned char xbytes[SECRETKEY_BYTES];\n    randombytes(xbytes, SECRETKEY_BYTES);'
        assert code.count(before) == code.count(rng) == 1
        (build/'coins.c').write_text(code.replace(before,after).replace(rng,''))
        for mode in ([backend, 'ifma'] if backend == 'broadwell' else [backend]):
            if args.only and mode != args.only: continue
            extra = []
            if mode == 'ifma':
                extra = ['-mavx512ifma','-mavx512dq','-mavx512vl','-DIFMA',
                         str(HERE/'ifma.c')]
                iso = (SRC/'src/theta/ref/lvlx/isogeny_dim4.c').read_text()
                (build/'hiip.h').write_text(iso[iso.index('static void'):iso.index('void\nisogeny_weil_compute_codomain')])
                extra.append('-I'+str(build))
            suffix = '.bin'
            if args.check_chain:
                if mode!='ifma': continue
                suffix = '.check'
                extra.append('-DCHECK_CHAIN')
            if args.profile:
                suffix = '.profile'
                extra += ['-DPROFILE', *sources(SRC,build,mode=='ifma')]
            driver = [HERE/'driver.c', build/'coins.c']
            if args.micro:
                if mode!='ifma': continue
                extra.remove(str(HERE/'ifma.c'))
                driver=[HERE/'micro.c']
                suffix='.micro'
            if args.legacy_link:
                if mode!='ref': continue
                flags=[f for f in flags if f.startswith(('-I','-D'))]+['-O2','-DNDEBUG']
                suffix='.legacy'
            run(link[0], *flags, '-g','-no-pie', *extra, *driver,
                *libs, '-lcrypto','-o', ROOT/(choice+'-'+mode+suffix))
