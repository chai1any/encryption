#!/usr/bin/env bash
# Rebuild all six time-comparison executables and reproduce their evidence.
set -euo pipefail
if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    echo "Usage: ./run.sh [--source GIT_URL_OR_CLONE | --diagnostics]"
    exit 0
fi
cd "$(dirname "$0")"
export MIKE_CPU=${MIKE_CPU:-12}
export MIKE_WORK=${MIKE_WORK:-/tmp/mike-round5b}
mkdir -p results
if [[ ${1:-} != --diagnostics ]]; then
    python3 build.py --baseline-only "$@" >results/upstream-build.log
    python3 build.py "$@"
    python3 measure.py
fi
python3 build.py --profile
python3 build.py --only ifma --check-chain
python3 build.py --only ifma --micro
python3 build.py --prime fast --only ref --legacy-link
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pin=(taskset -c "$MIKE_CPU")
{
    date -u
    uptime
    lscpu
    cat "/sys/devices/system/cpu/cpu$MIKE_CPU/topology/thread_siblings_list"
    cc --version
    cmake --version
    openssl version
    uname -a
    cat "$MIKE_WORK/fast-broadwell/test/CMakeFiles/benchmark_p628_317.dir/flags.make"
} >results/environment.txt
echo 'prime,run,ifma_fp_ns_per_8,scalar_fp_ns_per_8,ifma_dbl_ns,scalar_dbl_ns' >results/kernels.csv
echo 'prime,backend,madd52lo_sites,madd52hi_sites' >results/instructions.csv
for prime in fast conservative; do
    for backend in ref broadwell ifma; do
        "${pin[@]}" "$MIKE_WORK/$prime-$backend.profile" 42 10 /dev/null > "results/$prime-$backend-profile.csv"
        objdump -d "$MIKE_WORK/$prime-$backend.bin" > "$work/disasm"
        awk -v p="$prime" -v b="$backend" '/vpmadd52luq/{lo++} /vpmadd52huq/{hi++} END{print p "," b "," lo+0 "," hi+0}' "$work/disasm" >>results/instructions.csv
    done
    "${pin[@]}" "$MIKE_WORK/$prime-ifma.check" 83 1 "$work/a" > /dev/null 2>"results/$prime-coordinate-check.txt"
    "${pin[@]}" "$MIKE_WORK/$prime-ref.bin" 83 1 "$work/b" > /dev/null
    cmp "$work/a" "$work/b"
done
for run in 1 2 3 4 5; do
    for prime in fast conservative; do
        numbers=$("${pin[@]}" "$MIKE_WORK/$prime-ifma.micro" run)
        echo "$prime,$run,$numbers" >>results/kernels.csv
    done
done
echo 'run,backend,trial,keygen,nike_shared,dh_enc,dh_dec,dh_serial,fo_enc,fo_dec' >results/legacy-link.csv
for run in 1 2 3 4 5; do
    for ext in legacy bin; do
        "${pin[@]}" "$MIKE_WORK/fast-ref.$ext" "$run" 1 "$work/$ext" | sed "s/^/$run,$ext,/" >>results/legacy-link.csv
    done
    cmp "$work/bin" "$work/legacy"
done
