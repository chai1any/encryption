#!/usr/bin/env bash
# Reproduce the full audit for src/ifma.c.
#   ./run_audit.sh                         audit src/ifma.c into /tmp/mike-ifma-audit
#   KERNEL=/path/kernel.c TAG=r6- ./run_audit.sh     audit another kernel (binaries get the TAG prefix; step 1
#                                                    fails unless bounds.py's mirror is re-reviewed for it)
#   PCTRACE=0 ./run_audit.sh               skip the slow ptrace single-step traces (~20-40 min wall, 24 processes)
#   SOURCE=<git url or local clone> ./run_audit.sh   use another upstream source (it must contain the pin)
# Requires an AVX-512 IFMA host, gcc, cmake, python3, binutils and libssl-dev.  The upstream is cloned
# into $MIKE_WORK/src (default https://github.com/tensor-MIKE/mike_c.git, the same URL as src/build.py)
# and checked out at the pin 6057473e460165cc8721c05dc3fbbb73a009d147 (PIN in build_audit.py).  An
# existing $MIKE_WORK/src is reused, so SOURCE only takes effect in an empty work directory.
# Step 4 also runs the integrated exchange check (exchanges/run_exchanges.sh).
set -euo pipefail
cd "$(dirname "$0")"
export MIKE_WORK=${MIKE_WORK:-/tmp/mike-ifma-audit}
SRCDIR=$(cd ../src && pwd)
KERNEL=${KERNEL:-$SRCDIR/ifma.c}
TAG=${TAG:-}
SOURCE=${SOURCE:-https://github.com/tensor-MIKE/mike_c.git}
mkdir -p results ct exchanges

echo "== 1. limb-bound checks (pure Python interval/exact model hand-mirrored from src/ifma.c; C0 rejects any other kernel revision)"
python3 bounds.py --kernel "$KERNEL" | tee results/bounds.txt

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
    while read -r pid; do tail --pid="$pid" -f /dev/null; done < "results/pctrace/${TAG}pids"
    # Exits non-zero (and, with pipefail, fails this script) on missing/incomplete traces or a PC/index mismatch.
    python3 ct/summarize_pctrace.py "$TAG" | tee "results/${TAG}pctrace-summary.txt"
fi
