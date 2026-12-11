<p align="center">
  <a href="https://encryption.red">
    <img src="../logo/encryption-red.svg" alt="ENCRYPTION.red" width="380" />
  </a>
</p>

<p align="center">
  <a href="https://chony.si">
    <img src="../logo/chony-badge.png" alt="Chony Inc" height="22" align="absmiddle" />
  </a>
  &nbsp;A research by <a href="https://chony.si"><strong>Chony Inc</strong></a>
</p>

# AVX-512 IFMA 8-Way 4D Theta Engine for MIKE-V (320 B Category 5, < 10 ms per DHKEM operation)

> Part of the unified [`chai1any/encryption`](https://github.com/chai1any/encryption) monorepo &middot; [encryption.red](https://encryption.red) &middot; [Monograph PDF](https://encryption.red/monograph.pdf)

A drop-in, constant-time, 8-way **AVX-512 IFMA** (`vpmadd52luq` / `vpmadd52huq`) 4D-theta arithmetic engine for the **MIKE** post-quantum non-interactive key exchange ([ePrint 2026/2377](https://eprint.iacr.org/2026/2377), upstream commit `6057473e460165cc8721c05dc3fbbb73a009d147`), paired with machine-checked interval-arithmetic limb-bound checks on a hand-mirrored kernel model (`79/79`), a 1,649,224-check (≈1.65M) extreme-input stress harness, and an RFC 9180-style DHKEM evaluation.

> **Attribution:** MIKE is the cryptographic primitive invented by Andrea Basso, Pierrick Dartois, Max Duparc, Jonathan Komada Eriksen, Sabrina Kunzweiler, Michael Meyer, Giacomo Pope, Krijn Reijnders, Damien Robert, Ryan Rueger, and Sina Schaeffler ([ePrint 2026/2377](https://eprint.iacr.org/2026/2377)). This repository contributes the **AVX-512 IFMA vectorized 4D-theta implementation, formal limb-bound verification, constant-time PC-trace audit, and DHKEM benchmark analysis** — not a new cryptographic primitive.

- **Authors:** Chaitanya Mishra (`chaitanya@chony.si`) and Aditya Singh Bhandari (Mony) at [Chony](https://chony.si)
- **Built with:** Tow, Fusion, and Dork
- **Monograph:** [`../paper/monograph.pdf`](../paper/monograph.pdf) ([encryption.red/monograph.pdf](https://encryption.red/monograph.pdf))
- **License:** Dual-licensed under `MIT OR Apache-2.0`

## Measured Pinned-Core Benchmarks (AMD EPYC 9B45 Zen 5, Single Core)

Medians of 5 interleaved run medians on logical CPU 12 (`GCC 14.2`, `-O3 -DNDEBUG -flto=auto`). DHKEM wire sizes are recipient PK + ephemeral CT (`160 + 160 = 320 B` for Fast-V, **−89.8%** vs ML-KEM-1024's `3,136 B`; `192 + 192 = 384 B` for Rigorous-V, **−87.8%**). The experimental FO wrapper adds a 32-byte masked message: `160 + (160 + 32) = 352 B` (Fast-V) and `416 B` (Rigorous-V). DHKEM timings include the DH KDF on both sides and, for Encaps, ephemeral key generation.

| Parameter Set (DHKEM / FO wire) | Backend | KeyGen | DHKEM Encaps | DHKEM Decaps | FO Decaps |
|---|---|---:|---:|---:|---:|
| **Fast-V (`320` / `352 B`)** | Upstream Reference C | 4.16 ms | 33.28 ms | 29.08 ms | 62.45 ms |
| **Fast-V (`320` / `352 B`)** | Upstream Broadwell x64 | 2.67 ms | 20.87 ms | 18.14 ms | 38.98 ms |
| **Fast-V (`320` / `352 B`)** | **AVX-512 IFMA (this repo)** | **2.66 ms** | **9.05 ms** | **6.36 ms** | **15.38 ms** |
| **Rigorous-V (`384` / `416 B`)** | Upstream Reference C | 9.48 ms | 74.64 ms | 65.14 ms | 139.57 ms |
| **Rigorous-V (`384` / `416 B`)** | Upstream Broadwell x64 | 7.51 ms | 51.51 ms | 43.96 ms | 95.44 ms |
| **Rigorous-V (`384` / `416 B`)** | **AVX-512 IFMA (this repo)** | **7.54 ms** | **21.76 ms** | **14.20 ms** | **35.88 ms** |

- **4.42× hot-chain speedup:** Keeping the 16 base-field 4D theta coordinates in two 8-lane 52-bit radix vectors with sparse REDC ($p = \mathrm{TOP} \cdot 2^{52(N-1)} - 1$, $2N$ `vpmadd52` ops instead of $2N^2$) cuts the Fast-V Weil chain from **17.69 ms → 4.00 ms**.
- **Under 10 ms per Fast-V DHKEM operation:** All 25/25 timed Fast-V DHKEM Encaps (`8.95–9.08 ms`) and DHKEM Decaps (`6.33–6.38 ms`) calls finish under 10 ms. A sequential Enc+Dec exchange is `15.42 ms` (`18.07 ms` with recipient key generation), so a whole exchange is not under 10 ms.

## Formal & Empirical Verification

- **Machine-checked interval model (`audit/bounds.py`):** **79/79** checks pass for both `p628_317` ($N=13$) and `p758_41` ($N=15$) on a *hand-mirrored* Python model of the `src/ifma.c` arithmetic kernels (pinned by SHA-256, check `C0`): within that model, no 64-bit unsigned wrap, no signed lane overflow, no `vpmadd52` >52-bit multiplicand truncation, and exact canonical reduction. Gather/scatter indices, object layout, aliasing, the chain scheduler and the imported HIIP solver are outside the model and are covered only by the C-level stress, `CHECK_CHAIN` and exchange evidence below.
- **Extreme-input stress test (`audit/stress.c`):** **611,710/611,710** cases pass with `0` failures; ASan + UBSan clean.
- **Bit-exact agreement:** Matches upstream `ref` and `broadwell` byte-for-byte on **64/64 Fast-V + 64/64 Rigorous-V exchanges** and **152,760** live chain checkpoints (iterated doublings, evaluations, codomains, projective scales).
- **Constant-time audit (`audit/ct/`):** `0` `div`/`idiv`, `0` indirect branches, and **exact identical `52,967,611`-instruction PC-hash (`16a2e21a25826408`) and `53,114` gather/scatter index-hash (`1267f5dbd7d6e0ee`)** across distinct secret keys, on the Fast-V 4D Weil chain only. Complete memory-address hashes differ across processes. `summarize_pctrace.py` reports PC, index and address agreement separately and fails on a missing or incomplete trace set.

## Reproduce

```sh
python3 audit/bounds.py          # 79/79 limb-bound checks on the hand-mirrored kernel model
cd src && MIKE_CPU=12 ./run.sh   # clone pinned upstream MIKE, build ref/broadwell/ifma, verify & benchmark
```
