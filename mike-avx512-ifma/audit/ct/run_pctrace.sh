#!/usr/bin/env bash
# Launch the ptrace PC/address traces detached, one process per seed (2 chain invocations each =
# 2 different secret keys per seed).  ~5 us per single-stepped instruction on this box: a Fast-V
# chain is ~53M instructions (~5 min), Rigorous-V about twice that.
#   MIKE_WORK=... TAG= CPUS="20-39,60-79" ./run_pctrace.sh        then: python3 summarize_pctrace.py
set -euo pipefail
cd "$(dirname "$0")"
W=${MIKE_WORK:-/tmp/mike-round6b-audit}
TAG=${TAG:-}
CPUS=${CPUS:-20-39,60-79}
SEEDS=${SEEDS:-"940001 940002 940003 940004 940005 940006 940007 940008 940009"}
XSEEDS=${XSEEDS:-"950001 950002 950003"}
gcc -O2 -Wall -o pctrace pctrace.c
mkdir -p ../results/pctrace
rm -f ../results/pctrace/${TAG}chain-*.txt ../results/pctrace/${TAG}exchange-*.txt
PIDS=../results/pctrace/${TAG}pids
: > "$PIDS"
for prime in fast conservative; do
    bin=$W/$prime-${TAG}ifma.bin
    python3 gen_table.py "$bin" "$W/$prime-${TAG}ifma.tab" "$W/$prime-${TAG}ifma.fn"
    chain=$(nm "$bin" | awk '/isogeny_chain_weil/{print $1; exit}')
    exch=$(nm "$bin" | awk '/_mike_exchange$/{print $1; exit}')
    for seed in $SEEDS; do
        nohup nice -n 10 taskset -c "$CPUS" ./pctrace "$W/$prime-${TAG}ifma.tab" "$W/$prime-${TAG}ifma.fn" "$chain" 2 -- \
            "$bin" "$seed" 0 "$W/pct-$prime-$seed.out" > "../results/pctrace/${TAG}chain-$prime-$seed.txt" 2>&1 &
        echo $! >> "$PIDS"
    done
    for seed in $XSEEDS; do
        nohup nice -n 10 taskset -c "$CPUS" ./pctrace "$W/$prime-${TAG}ifma.tab" "$W/$prime-${TAG}ifma.fn" "$exch" 2 -- \
            "$bin" "$seed" 0 "$W/pct-$prime-$seed.out" > "../results/pctrace/${TAG}exchange-$prime-$seed.txt" 2>&1 &
        echo $! >> "$PIDS"
    done
done
echo "launched $(wc -l < "$PIDS") traces; PIDs in results/pctrace/${TAG}pids (wait with: tail --pid=<pid> -f /dev/null)"
