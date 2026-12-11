<p align="center">
  <a href="https://encryption.red">
    <img src="logo/encryption-red.svg" alt="ENCRYPTION.red" width="420" />
  </a>
</p>

<p align="center">
  <a href="https://chony.si">
    <img src="logo/chony-badge.png" alt="Chony Inc" height="24" align="absmiddle" />
  </a>
  &nbsp;A research by <a href="https://chony.si"><strong>Chony Inc</strong></a>
</p>

<p align="center">
  <strong>Category 5 Post-Quantum Cryptography Beyond Lattices</strong><br/>
  <a href="https://encryption.red">Website</a> &middot;
  <a href="https://encryption.red/monograph.pdf">Monograph (PDF)</a> &middot;
  <a href="https://encryption.red/benchmarks">Benchmarks</a> &middot;
  <a href="https://encryption.red/process">9-Round Process</a> &middot;
  <a href="https://cobalt769.org">Cobalt-769 (prior lattice work)</a>
</p>

---

**Authors:** Chaitanya Mishra (`chaitanya@chony.si`) and Aditya Singh Bhandari (Mony) at [Chony](https://chony.si), built with Tow, Fusion, and Dork.
**License:** dual-licensed `MIT OR Apache-2.0`.

> Standalone lattice prior work (**Cobalt-769 / 769D / 1033**) lives in its own repository at [`chai1any/cobalt769`](https://github.com/chai1any/cobalt769) / [`cobalt769.org`](https://cobalt769.org).

## Install the `rr-ilrpc` CLI (Linux x86-64, AVX-512 + VPCLMULQDQ)

```sh
curl -fsSL https://encryption.red/install.sh | sh
```

Installs `~/.local/bin/rr-ilrpc`, `librr_ilrpc.a`, `librr_ilrpc.so`, and `rr_ilrpc.h` (verified against `SHA256SUMS.txt`, or pass `--from-source` to compile natively). `--version X.Y.Z` selects the `vX.Y.Z` release (with `--from-source` it clones tag `vX.Y.Z` and fails if the tag is missing); the staged build must pass `selftest` before anything under `--prefix` is touched:

```sh
rr-ilrpc keygen -o alice.sk                      # RR-ILRPC-103-97 (2,395 B) by default
rr-ilrpc encrypt -r alice.sk.pub -i msg.txt -o msg.enc
rr-ilrpc decrypt -k alice.sk -i msg.enc -o msg.out
rr-ilrpc selftest
rr-ilrpc bench 500
```

## Category 5 Headline Numbers (Pinned AMD EPYC 9B45)

| Scheme | Family | PK + CT | vs ML-KEM-1024 | Enc / Dec | Notes |
|---|---|---:|---:|---:|---|
| **`FastMIKE-V` + IFMA\*** | 4D Isogeny | **320 B** | **−89.8%** | **9.05 / 6.36 ms** | Upstream MIKE-V + our 8-way AVX-512 IFMA (`4.42×` hot chain) |
| **`RigorousMIKE-V` + IFMA\*** | 4D Isogeny | **384 B** | **−87.8%** | **21.76 / 14.20 ms** | Upstream MIKE-V + our 8-way IFMA (`3.10×` vs Broadwell) |
| **`RR-ILRPC-97-89` (v2)** | Rank-Metric | **2,063 B** | **−34.2%** | **12.3 / 98.6 µs** | Ephemeral CT-2, modeled $\mathrm{DFR} \le 2^{-71.99}$, `297.15 b` RD |
| **`RR-ILRPC-103-97` (v2)** | Rank-Metric | **2,395 B** | **−23.6%** | **13.7 / 270.9 µs** | Static-key CT-3, modeled $\mathrm{DFR} \le 2^{-135.73}$, `312.47 b` RD |
| `Cobalt-1033` (prior) | NTRU-LWR | 2,431 B | −22.5% | 64.0 / 79.1 µs | Separate repo (`cobalt769.org`) |
| `ML-KEM-1024` (OpenSSL 3.5.10) | Module-LWE | 3,136 B | baseline | 50.4 / 45.3 µs | NIST FIPS 203 baseline on same pinned core 39 |

*\*MIKE-V timings are DHKEM operations (< 10 ms per Fast-V DHKEM op, including the DH KDF; Fast-V FO decaps is `15.38 ms` with a `352 B` FO wire, Rigorous-V FO `416 B`); MIKE is upstream's primitive (`ePrint 2026/2377`) accelerated by our drop-in IFMA engine.*

## Monorepo Layout

- **`rr-ilrpc/`** — Standalone constant-time AVX-512 VPCLMULQDQ C library, `rr-ilrpc` CLI (`tools/rr_ilrpc_cli.c`), and verification suite (`550,000` planted defect trials with `0` wrong peels, `2,000,000` natural exchanges, `40,000` malformed CTs, GCC 14 + clang 19 ASan/UBSan, identical PC-traces across 10 input classes (9 for `97-89`), `11 × 10,000,000`-sample fresh-input `dudect` in the oracle-enabled test build with `max |t| <= 3.414`, and pinned-core + live TCP+GCM + 64-thread benchmarks).
- **`mike-avx512-ifma/`** — Drop-in 8-way AVX-512 IFMA 4D-theta engine (`src/ifma.c`) with sparse Montgomery REDC (`13×` fewer REDC ops), `79/79` mechanized interval-bound audit of a hand-mirrored kernel model (`audit/bounds.py`), `1,649,224`-check (≈`1.65M`) field stress harness, `128/128` bit-exact exchange checks, and `52.97M`-instruction Fast-V Weil-chain PC-trace audit.
- **`paper/`** — Combined technical monograph (`monograph.pdf`), Typst sources, IEEE bibliography, and vector SVG figure generators (`generate_diagrams.py`, `generate_plots.py`).
- **`site/`** — Static site deployed at [`https://encryption.red`](https://encryption.red) via Cloudflare CLI 1.0 (`cf deploy`), including `install.sh` and verified release tarballs.
- **`logo/`** — `ENCRYPTION.red` vector and raster brand assets.

## Build & Verify from Source

```sh
make cli          # build rr-ilrpc CLI + librr_ilrpc.{a,so}
make test         # run RR-ILRPC v2 test suite + immutable KAT check + MIKE-V 79/79 limb-bound model checks
make paper        # compile paper/monograph.pdf via Typst
```

## Status & Caveats

These are new research artifacts, not NIST standards, and have not been externally peer-reviewed. RR-ILRPC's modeled DFRs (`<= 2^-135.73`, `<= 2^-71.99`) assume full product rank and perfect repair through depth, which is measured, not proved. Measurement-only 95% Clopper–Pearson bounds are `< 3.00e-6` per profile (`0 / 1,000,000` natural trials) and `< 2.73e-5` per planted stratum (`0 / 110,000`); the `~2^-46` figure for 103-97 is only an illustrative single-stratum model-weighted contribution (it uses the modeled `2^-31` factor and the planted sampling law), not a bound. The archived `dudect` runs used the oracle-enabled test build; `dudect` covers Zen 5 + GCC 14; MIKE-V's concrete security under July 2026 heuristic $p^{1/3}$ isogeny solvers (`ePrint 2026/1486`) remains open. Community cryptanalysis and code audits are actively invited.
