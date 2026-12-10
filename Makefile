.PHONY: all cli test bench san mike-bounds paper clean

all: cli

cli:
	$(MAKE) -C rr-ilrpc build/librr_ilrpc.a build/librr_ilrpc.so build/rr-ilrpc

test:
	$(MAKE) -C rr-ilrpc test
	python3 mike-avx512-ifma/audit/bounds.py

bench:
	cd rr-ilrpc && tests/run_bench.sh

san:
	$(MAKE) -C rr-ilrpc san

mike-bounds:
	python3 mike-avx512-ifma/audit/bounds.py

paper:
	typst compile --root . paper/monograph.typ paper/monograph.pdf

clean:
	$(MAKE) -C rr-ilrpc clean
