#import "template.typ": *

= Unified Comparative Analysis, Deployment Regimes, and Open Problems <sec:synth>

Synthesizing all nine rounds produces six concrete operating profiles spanning four independent post-quantum hardness families (@tab:deploy). Each point reflects a distinct tradeoff between PK+CT bytes, decapsulation latency, decryption-failure assurance, and maturity of cryptanalysis.

#figure(
  booktabs(
    columns: (1.12in, 0.92in, 0.42in, 0.56in, 1fr, 1.15in),
    align: (left, left, right, right, left, left),
    text-size: 7.4pt,
    header: ([Profile], [Hardness Family], [Wire], [Decaps], [Verification & Caveats], [Best-Fit Regime]),
    rows: (
      ([`ML-KEM-1024`], [Cyclotomic MLWE], [3,136 B], [48.2 µs], [NIST FIPS 203 (OpenSSL 3.5.9, CPU 39)], [Default general TLS/SSH]),
      ([`Cobalt-1033`], [Artin--Schreier NTRU], [2,431 B], [79.1 µs], [Safe Rust, 0 `div`, `dudect` (separate repo)], [Non-cyclotomic lattice hedge]),
      ([*`RR-ILRPC-103-89`*], [Ideal Rank-Metric], [*2,189 B*], [*158.2 µs*], [CT-FO, 800k `dudect` ($<=3.32$), $P[delta>=2]=2^(-64.6)$], [Static non-lattice sub-ms]),
      ([*`RR-ILRPC-83-89`*], [Ideal Rank-Metric], [*1,765 B*], [*152.9 µs*], [Ephemeral CT-FO, DFR $approx 2^(-24.25)$ (no CCA)], [Ephemeral sub-2 KB non-lattice]),
      ([*`FastMIKE-V` (IFMA)*], [4D Herm. Isogeny], [*320 B*], [*6.36 ms*], [74/74 audit, 611k stress, chain PC trace; pre-`1486`], [Ultra-constrained MTU / IoT]),
      ([*`RigorousMIKE-V` (IFMA)*], [4D Herm. Isogeny], [*384 B*], [*14.20 ms*], [74/74 audit, 612k stress; pre-`1486` Cat 5], [Conservative sub-400 B isogeny]),
    ),
  ),
  caption: [Deployment guide across six Category 5 profiles spanning four hardness families. All Decaps values are pinned EPYC 9B45 native measurements (`MIKE-V` shows DH Decaps; FO Decaps is `15.38` / `35.88` ms).],
) <tab:deploy>

== Key Methodological Lessons

1. *Local Complexity Proxies Are Not Security Proofs:* In our Round 8B and 9B counterexamples, a cellular automaton with $3.66 times 10^(23)$ ambient preimages fell to a 64-state DP in `45,056` edge visits, and a `289` B circuit with a certified $K_(128)$ minor and Boolean degree $255$ timed out `CaDiCaL` at `250,000` conflicts yet surrendered to 24 local alphabet matchings. Compactness (`<= 250` B) routinely exposes local congruences that bypass worst-case SAT or algebraic-degree barriers.
2. *Adversarial Verification Changes What You Ship:* Compiling our own shipped `rr83` binary for `180,000,000` fresh exchanges exposed its exact $2^(-24.25)$ ephemeral DFR (`9` failures), and testing special coordinate triples at $(7, 4, 3)$ disproved universal Koszul vanishing ($dim S'_4 (3) = 7$ on ${0, 1, 5}$). Publishing those boundaries alongside the positive artifacts turns fragile heuristics into auditable engineering.
3. *Geometry-to-SIMD Alignment:* On `MIKE-V`, mapping 16-coordinate 4D theta points onto two 8-lane AVX-512 IFMA vectors and applying sparse Montgomery REDC over $p = "TOP" dot B^(N-1) - 1$ delivered the `4.42x` hot-chain speedup (`17.69 -> 4.00` ms) while mechanized interval bounds prevented silent `vpmadd52` top-bit truncation.

== Concrete Open Problems

1. *Formal `RR-ILRPC` IND-CCA & Koszul Proofs:* Closing the gap between our calibrated DFR model (`2^(-146.2)` VT at `(97,89)`, `2^(-64.6)` CT-1 at `(103,89)`) and a formal QROM/HHK proof ruling out key-oblivious failing ciphertexts; characterizing exact generic-position hypotheses for $dim S'_j (a)$ and checking higher-degree Macaulay lifts beyond $r <= 5, b <= 9$; and completing dedicated quantum rank-decoding cost analysis.
2. *`RR-ILRPC` High-Sample `dudect` & Constant-Time $delta <= 2$ Repair:* Re-running `dudect` at $>= 10^7$ samples using naturally harvested $delta = 1$ events (resolving the `|t| = 3.32` fixture margin on `103-89`) and exploring whether branchless $delta <= 2$ repair can push static CT-FO DFR below $2^(-128)$ near `2.2` KB.
3. *Concrete Impact of Wesolowski `2026/1486` on `MIKE-V`:* Determining concrete memory-aware crossover costs for the heuristic $p^(1\/3 + o(1))$ solver @wesolowski2026 on `FastMIKE-V` (`637` bits) and `RigorousMIKE-V` (`764` bits).
4. *DHKEM-`MIKE` IND-CCA Proof, Binary Formal Verification, & Scalar Vectorization:* Proving IND-CCA2 security for the RFC 9180 wrapper over MIKE's GapCDH NIKE, verifying `src/ifma.c` directly with CBMC/Frama-C (replacing hand-mirrored `bounds.py`), and vectorizing MIKE's scalar KeyGen/gluing/precomputation to bring `RigorousMIKE-V` (`384` B) under `10` ms.
5. *Global Hidden-Partition Evaluators:* Determining whether any compact ($<= 250$ B) non-isogeny evaluator can hide a global 256-bit boundary partition without exposing a local congruence, linear projection, or low-width state cut.

= Conclusion <sec:conclusion>

Across nine adversarial rounds spanning 22 tested construction groups, we found no original non-MIKE post-quantum Category 5 KEM below `500` bytes; every compact non-MIKE candidate we built fell inside the Three-Way Vice of algebraic-group attacks, local rigidity stripping, or noise/module-action floors. Yet the same disciplined search delivered two concrete, verified, dual-licensed engineering artifacts on opposite ends of the Category 5 Pareto frontier: *`RR-ILRPC`* (`1,765` B ephemeral / `2,189` B static CT-1 rank-metric KEMs at `153`--`158` µs Decaps, alongside our Koszul kernel analysis) and an *8-way AVX-512 IFMA 4D-theta engine* bringing upstream `320` B `FastMIKE-V` below `10` ms per DH operation (`9.05` / `6.36` ms) with a `74/74` mechanized interval-bound audit. Alongside standalone `Cobalt-769/1033`, these results offer concrete, transparently scoped post-quantum diversity across lattices, rank-metric codes, and higher-dimensional isogenies.
