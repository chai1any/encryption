#!/usr/bin/env bash
# Reproduce the full audit for src/ifma.c.
#   ./run_audit.sh                         audit src/ifma.c into /tmp/mike-ifma-audit
#   KERNEL=/path/kernel.c TAG=r6- ./run_audit.sh     audit another kernel (binaries get the TAG prefix)
#   PCTRACE=0 ./run_audit.sh               skip the slow ptrace single-step traces (~20-40 min wall, 24 processes)
# Requires an AVX-512 IFMA host, gcc, cmake, python3, binutils, libssl-dev, and the pinned upstream
# clone (default https://github.com/MIKE-isogenies/mike_c; override with SOURCE=<git url or clone>).
set -euo pipefail
cd "$(dirname "$0")"
export MIKE_WORK=${MIKE_WORK:-/tmp/mike-ifma-audit}
SRCDIR=$(cd ../src && pwd)
KERNEL=${KERNEL:-$SRCDIR/ifma.c}
TAG=${TAG:-}
SOURCE=${SOURCE:-https://github.com/MIKE-isogenies/mike_c}
mkdir -p results ct exchanges

echo "== 1. limb-bound proof (pure Python; models src/ifma.c line by line)"
python3 bounds.py | tee results/bounds.txt

echo "== builds"
python3 build_audit.py --source "$SOURCE" --kernel "$KERNEL" --tag "$TAG" \
    --plain --check-chain --sanitize --stress --stress-san > "results/${TAG}build.log" 2>&1

echo "== 2. exact-integer Field-level stress (Release harness, then ASan+UBSan harness)"
for prime in fast conservative; do
    python3 stress.py "$prime" "$MIKE_WORK/$prime-${TAG}ifma.stress" | tee "results/${TAG}stress-$prime.txt"
    python3 stress.py "$prime" "$MIKE_WORK/$prime-${TAG}ifma.stress-san" --random 20000 | tee "results/${TAG}stress-san-$prime.txt"
done

echo "== 3a. static constant-time audit of the Release binaries"
for prime in fast conservative; do
    python3 ct/static_audit.py "$MIKE_WORK/$prime-${TAG}ifma.bin" > "ct/${TAG}static-$prime.txt"
    head -16 "ct/${TAG}static-$prime.txt"
done

echo "== 4. fresh-seed transcripts, CHECK_CHAIN, ASan+UBSan exchanges"
TAG=$TAG ./exchanges/run_exchanges.sh

if [[ ${PCTRACE:-1} == 1 ]]; then
    echo "== 3b. dynamic PC / address traces (detached; single-stepping ~5 us per instruction)"
    TAG=$TAG ./ct/run_pctrace.sh
    for pid in $(pgrep -x pctrace); do tail --pid="$pid" -f /dev/null; done
    python3 ct/summarize_pctrace.py "$TAG" | tee "results/${TAG}pctrace-summary.txt"
fi
