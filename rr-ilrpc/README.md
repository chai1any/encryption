# RR-ILRPC — Sub-2 KB Constant-Time Rank-Metric Key Encapsulation at NIST Category 5

**RR-ILRPC** (*Support-Rounded Ideal-LRPC*) is a standalone, non-lattice, non-isogeny post-quantum Key Encapsulation Mechanism over binary extension-field ideal codes $\mathbb{F}_{2^m}[X]/(P(X))$.

By combining **support-rounded ciphertexts** (omitting $n \cdot r$ low-order ciphertext bits via chart-basis cancellation), **trace-dual closure** $E = (F \cdot S^\perp)^\perp$, **always-on constant-time $\delta=1$ kernel-search repair**, and a **zero-byte Plain-chart Fujisaki–Okamoto transform**, RR-ILRPC cuts NIST Category 5 wire overhead by **30.2% to 43.7%** relative to ML-KEM-1024 (`3,136 B`) while completing full constant-time exchanges in **237–282 µs** on a single Zen 5 core.

- **Authors:** Chaitanya Mishra (`chaitanya@chony.si`) and Aditya Singh Bhandari (Mony) at [Chony](https://chony.si)
- **Built with:** Tow, Fusion, and Dork
- **Whitepaper:** [`../paper/monograph.pdf`](../paper/monograph.pdf)
- **License:** Dual-licensed under `MIT OR Apache-2.0`

## Category 5 Profiles & Measured Benchmarks

All timings are 5-run medians on a pinned AMD EPYC 9B45 core (`-O3 -march=native`), covering full constant-time KeyGen, Encaps, and Decaps (including always-on $\delta=1$ repair, FO re-encryption, and implicit rejection). Live TCP+GCM medians are measured over 200 real loopback (`127.0.0.1`) handshakes against OpenSSL 3.5.9 `ML-KEM-1024`.

| Profile `(n, m, r, d)` | PK | CT | Total Wire | vs ML-KEM-1024 | Security (vs `2^272`, $\omega=2$) | KeyGen / Enc / Dec | Live TCP+GCM RTT |
|---|---:|---:|---:|---:|---|---:|---:|
| ML-KEM-1024 *(baseline)* | 1,568 B | 1,568 B | 3,136 B | — | Cat 5 (lattice) | 54.8 / 31.8 / 48.2 µs | 251.1 µs |
| **`RR-ILRPC-83-89`** *(ephemeral CT-FO; DFR $\approx 2^{-24.25}$)* | **924 B** | **841 B** | **1,765 B** | **−43.7%** | **`2^283.05`** (`+11.1 b`) | **73.5 / 10.8 / 152.9 µs** | **320.3 µs** |
| **`RR-ILRPC-103-89`** *(static CT-1; $P[\delta \ge 2]=2^{-64.6}$)* | **1,146 B** | **1,043 B** | **2,189 B** | **−30.2%** | **`2^297.32`** (`+25.3 b`) | **109.7 / 13.5 / 158.2 µs** | **325.8 µs** |

*(Additional parameter tiers documented in the whitepaper: Cat 1 ephemeral `(67,71,7,8)` = `1,131 B` [−27.9% vs ML-KEM-512]; Cat 3 ephemeral `(83,79,8,8)` = `1,557 B` [−31.5% vs ML-KEM-768]; Cat 5 minimal ephemeral `(79,83,8,9)` = `1,561 B` [−50.2% vs ML-KEM-1024]; Cat 5 variable-time $\delta \le 4$ FO `(97,89,8,9)` = `2,063 B` [−34.2%, modeled DFR `2^-146.2`].)*

## Security & Constant-Time Verification Summary

- **Algebraic & MinRank Cryptanalysis:** Audited against AGHT, guessing-enhanced GRS, hybrid MaxMinors, hybrid Support Minors (`SM+`), subsupport guessing (`2025/2168`), refined Ourivski–Johansson (`2026/1291`), and field-equation MinRank 2.0 (`2026/2733`).
- **Ideal-Code Support-Minors Koszul Kernel:** Across 45,072 Support-Minors matrices ($b = 1\text{–}3$, $a = 0\text{–}5$), we prove an exact degree-$(1,1)$ rank-transfer identity ($y \notin G$) and verify a generic-position Koszul dimension formula for $S'_j(a)$ across 52/52 sampled $\mathbb{F}_2$ ranks (noting in the monograph an explicit $(7,4,3)$ counterexample disproving universal vanishing for arbitrary coordinate triples). For $a \le 6, b \le 9$, the modeled fill ratio stays $< 0.796 < 1.0$ on `(83,89)` and `(97,89)`. Support rounding shows no systematic solving-degree drop (`14,216/14,952` vs `14,256/14,952` control).
- **Constant-Time Verification (`dudect`):** 800,000 measurements across 4 classes (valid vs bit-flip invalid, valid vs all-zero ciphertext, normal vs forced $\delta=1$ repair, fixed-secret vs random-secret, 64-input pools) all stay at max-crop $|t| \le 3.32$.
- **Validation & Sanitizers:** Shipped `rr83` measured `9 / 180,000,000` implicit rejections (`DFR ≈ 2^-24.25`, confirming ephemeral-only scope); extended validation passed `10,000` fresh + `1,000` forced $\delta=1$ + `1,000` invalid per profile (`make test` defaults to `2,000/200/200`); ASan + UBSan clean.
- **Honest Caveats:** Research-grade implementation requiring external peer review before production deployment. Modeled DFRs below $2^{-64}$ extrapolate from empirical verification at $2^{-24}$; QROM and find-failing-plaintext-without-key proofs remain open.

## Quick Start

```sh
make test          # build librr_ilrpc.a, run validation + live TCP+GCM benchmark vs ML-KEM-1024
make san           # run AddressSanitizer + UndefinedBehaviorSanitizer suite
./build/test_rr103 bench 500
./build/test_rr103 timing 2 100000   # dudect: normal vs forced delta=1 repair
```
