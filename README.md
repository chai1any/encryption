# encryption

**Beyond Lattice Monoculture at NIST Category 5: A Nine-Round Systematic Search, Support-Rounded Ideal-LRPC (`RR-ILRPC`), and Sub-10 ms AVX-512 IFMA 4D-Theta Isogenies (`MIKE-V`)**

Authors: **Chaitanya Mishra** (`chaitanya@chony.si`) and **Aditya Singh Bhandari (Mony)** — [Chony](https://chony.si) · Project domain: [`encryption.red`](https://encryption.red)
*Built with Tow, Fusion, and Dork.*

> Standalone lattice prior work (**Cobalt-769 / Cobalt-769D / Cobalt-1033**) remains separate at [`chai1any/cobalt769`](https://github.com/chai1any/cobalt769) and [`https://cobalt769.org`](https://cobalt769.org).

## Repository Layout

- **`paper/`** — Combined MIT-style technical monograph (`monograph.pdf`, Typst sources, verified IEEE bibliography, and vector SVG figure scripts `generate_diagrams.py` & `generate_plots.py`) documenting:
  - The complete **9-round iterative falsification map** across **22 construction groups** and the **Three-Way Vice** empirical taxonomy.
  - **Breakthrough I (`RR-ILRPC`):** Support-Rounded Ideal-LRPC + the **Ideal-Code Support-Minors Koszul Kernel** analysis (`45,072` matrices, `52/52` sampled generic-position $\mathbb{F}_2$ ranks, plus an explicit $(7,4,3)$ counterexample to universal vanishing).
  - **Breakthrough II (`MIKE-V` AVX-512 IFMA):** Drop-in 8-way AVX-512 IFMA 4D-theta engine with sparse Montgomery REDC for upstream MIKE (`ePrint 2026/2377`), backed by a `74/74` mechanized interval-bound audit (`audit/bounds.py`) and scoped Fast-V Weil-chain constant-time PC-trace audit.
- **`rr-ilrpc/`** — Standalone, constant-time VPCLMULQDQ C library (`RR-ILRPC-83-89` ephemeral-only at `1,765 B` / `237.3 µs` exchange, measured DFR `9/180,000,000 ≈ 2^-24.25`; `RR-ILRPC-103-89` static CT-1 at `2,189 B` / `281.7 µs` exchange, modeled $P[\delta \ge 2] = 2^{-64.6}$), `800k`-sample `dudect` harness (`|t| <= 3.32`), and live loopback TCP + AES-256-GCM benchmark vs OpenSSL 3.5.9 `ML-KEM-1024`.
- **`mike-avx512-ifma/`** — Drop-in 8-way AVX-512 IFMA 4D-theta engine (`FastMIKE-V` `320 B` at `9.05 ms` DH Encaps / `6.36 ms` DH Decaps per op; `RigorousMIKE-V` `384 B` at `21.76 / 14.20 ms` on Zen 5 EPYC 9B45), `audit/bounds.py` (`74/74` checks), `611,710+` extreme stress harness, static `objdump` auditor, and Fast-V Weil-chain PC-trace verifier. *(Upstream MIKE primitive by Andrea Basso, Pierrick Dartois, Max Duparc, Jonathan Komada Eriksen, Sabrina Kunzweiler, Michael Meyer, Giacomo Pope, Krijn Reijnders, Damien Robert, Ryan Rueger, and Sina Schaeffler, `ePrint 2026/2377`, commit `6057473e`.)*

## Category 5 Headline Numbers (Pinned AMD EPYC 9B45)

| Scheme | Family | PK (B) | CT (B) | Wire (B) | vs. ML-KEM-1024 | Native Decaps | Scope / Status |
|---|---|---:|---:|---:|---:|---:|---|
| `ML-KEM-1024` | Module-LWE | 1,568 | 1,568 | 3,136 | baseline | `48.2 µs` | NIST FIPS 203 (OpenSSL 3.5.9, CPU 39) |
| `Cobalt-1033` | NTRU-LWR | 1,293 | 1,138 | 2,431 | `−22.5%` | `79.1 µs` | Separate repo (CPU 12) |
| **`RR-ILRPC-103-89`** | **Rank-Metric** | **1,146** | **1,043** | **2,189** | **`−30.2%`** | **`158.2 µs`** | **CT-FO, modeled $P[\delta \ge 2] = 2^{-64.6}$** |
| **`RR-ILRPC-83-89`** | **Rank-Metric** | **924** | **841** | **1,765** | **`−43.7%`** | **`152.9 µs`** | **Ephemeral CT-FO, DFR $\approx 2^{-24.25}$** |
| **`RigorousMIKE-V` (IFMA)** | **4D Isogeny** | **192** | **192** | **384** | **`−87.8%`** | **`14.20 ms`** | **IFMA DH (FO `35.88 ms`, `416 B`; pre-`1486`)** |
| **`FastMIKE-V` (IFMA)** | **4D Isogeny** | **160** | **160** | **320** | **`−89.8%`** | **`6.36 ms`** | **IFMA DH (FO `15.38 ms`, `352 B`; pre-`1486`)** |

## Quick Verification

```sh
# 1. RR-ILRPC constant-time library, sanitizers, and live TCP+GCM benchmark (VPCLMULQDQ)
make -C rr-ilrpc all && make -C rr-ilrpc test && make -C rr-ilrpc san

# 2. MIKE-V AVX-512 IFMA mechanized 74/74 interval-bound audit
python3 mike-avx512-ifma/audit/bounds.py

# 3. Compile combined monograph PDF
typst compile --root paper paper/monograph.typ paper/monograph.pdf
```

## License

Dual-licensed under `MIT OR Apache-2.0` (see `LICENSE-MIT` and `LICENSE-APACHE`).
