#!/usr/bin/env bash
# Fresh-seed bit-exact re-verification: complete binary transcripts of ref vs broadwell vs IFMA,
# CHECK_CHAIN checkpoints, and the ASan+UBSan build.  No timing is taken from these runs.
#   MIKE_WORK=/tmp/mike-ifma-audit TAG= ./run_exchanges.sh
set -euo pipefail
cd "$(dirname "$0")"
W=${MIKE_WORK:-/tmp/mike-ifma-audit}
TAG=${TAG:-}
SEEDS=${SEEDS:-"910001 910002 910003 910004 910005 910006 910007 910008"}
COUNT=${COUNT:-7}            # driver runs COUNT+1 trials per seed (one unprinted warmup trial)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
out=../results/${TAG}exchanges.txt
: > "$out"
for prime in fast conservative; do
    trials=0; bytes=0
    for seed in $SEEDS; do
        pids=()
        for be in ref broadwell ${TAG}ifma; do
            "$W/$prime-$be.bin" "$seed" "$COUNT" "$tmp/$prime-$be-$seed" > "$tmp/$prime-$be-$seed.csv" & pids+=($!)
        done
        for p in "${pids[@]}"; do wait "$p"; done
        cmp "$tmp/$prime-ref-$seed" "$tmp/$prime-broadwell-$seed"
        cmp "$tmp/$prime-ref-$seed" "$tmp/$prime-${TAG}ifma-$seed"
        echo "$prime seed=$seed trials=$((COUNT+1)) bytes=$(stat -c %s "$tmp/$prime-ref-$seed") sha256=$(sha256sum "$tmp/$prime-ref-$seed" | cut -d' ' -f1) ref==broadwell==${TAG}ifma" >> "$out"
        trials=$((trials+COUNT+1))
    done
    python3 verify_transcript.py "$prime" "$tmp"/$prime-ref-9????? >> "$out"
    echo "$prime TOTAL: $trials trials (each: 2 keygens, 1 DH round trip = 2 exchanges, 1 FO round trip = 3 exchanges) identical across ref/broadwell/${TAG}ifma" >> "$out"
done
# CHECK_CHAIN: every iterated doubling, evaluation and codomain inside the live chain is recomputed
# with upstream's scalar code and memcmp'ed (abort on mismatch).
for prime in fast conservative; do
    for seed in 920001 920002; do
        "$W/$prime-${TAG}ifma.check" "$seed" 3 "$tmp/chk" > /dev/null 2> "$tmp/chk.err"
        "$W/$prime-ref.bin" "$seed" 3 "$tmp/chkref" > /dev/null
        cmp "$tmp/chk" "$tmp/chkref"
        echo "$prime check-chain seed=$seed: $(cat "$tmp/chk.err") ; transcript == ref" >> "$out"
    done
done
# ASan + UBSan (driver.c + kernel instrumented; the prebuilt upstream archives are not).
for prime in fast conservative; do
    for seed in 930001 930002; do
        ASAN_OPTIONS=detect_leaks=1:abort_on_error=1 UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 \
            "$W/$prime-${TAG}ifma.san" "$seed" 1 "$tmp/san" > /dev/null 2> "$tmp/san.err"
        "$W/$prime-ref.bin" "$seed" 1 "$tmp/sanref" > /dev/null
        cmp "$tmp/san" "$tmp/sanref"
        echo "$prime asan+ubsan seed=$seed: exit 0, stderr $(wc -c < "$tmp/san.err") bytes, 2 trials, transcript == ref" >> "$out"
    done
    FIELD_TEST=1 "$W/$prime-${TAG}ifma.san" 930003 0 "$tmp/san" > /dev/null 2> "$tmp/san.err" && \
        echo "$prime asan+ubsan vec_fp2_mul field_test: exit 0, stderr $(wc -c < "$tmp/san.err") bytes" >> "$out" || \
        echo "$prime asan+ubsan vec_fp2_mul field_test: FAILED or unavailable" >> "$out"
done
cat "$out"
