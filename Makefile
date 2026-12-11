.PHONY: all cli test bench san mike-bounds paper og deploy clean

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
	cp paper/monograph.pdf site/monograph.pdf

og:
	typst compile --root . --format png --ppi 72 paper/og.typ site/og.png

deploy:
	npm run deploy

clean:
	$(MAKE) -C rr-ilrpc clean
