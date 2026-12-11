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
      ([`ML-KEM-1024`], [Cyclotomic MLWE], [3,136 B], [45.3 µs], [NIST FIPS 203 (OpenSSL 3.5.10, CPU 39)], [Default general TLS/SSH]),
      ([`Cobalt-1033`], [Artin--Schreier NTRU], [2,431 B], [79.1 µs], [Safe Rust, 0 `div`, `dudect` (separate repo)], [Non-cyclotomic lattice hedge]),
      ([*`RR-ILRPC-103-97`*], [Ideal Rank-Metric], [*2,395 B*], [*270.9 µs*], [CT-3 peeling, model DFR $<= 2^(-135.73)$ (perfect repair), 330k planted, 10M `dudect` (max $3.414$, test build); no static-key QROM proof], [Static-key candidate, non-lattice]),
      ([*`RR-ILRPC-97-89`*], [Ideal Rank-Metric], [*2,063 B*], [*98.6 µs*], [CT-2 peeling, model DFR $<= 2^(-71.99)$, 220k planted, 10M `dudect` (max $3.173$, test build)], [Ephemeral non-lattice, smallest `RR-ILRPC` wire]),
      ([*`FastMIKE-V` (IFMA)*], [4D Herm. Isogeny], [*320 B*], [*6.36 ms*], [79/79 model audit, 611k stress, chain PC trace; pre-`1486`], [Ultra-constrained MTU / IoT]),
      ([*`RigorousMIKE-V` (IFMA)*], [4D Herm. Isogeny], [*384 B*], [*14.20 ms*], [79/79 model audit, 612k stress; pre-`1486` Cat 5], [Conservative sub-400 B isogeny]),
    ),
  ),
  caption: [Deployment guide across six Category 5 profiles spanning four hardness families. All Decaps values are pinned EPYC 9B45 native measurements (`MIKE-V` shows DHKEM Decaps; FO Decaps is `15.38` / `35.88` ms). `dudect` evidence covers Zen 5 with GCC 14 only.],
) <tab:deploy>

== Key Methodological Lessons

1. *Local Complexity Proxies Are Not Security Proofs:* In our Round 8B and 9B counterexamples, a cellular automaton with $3.66 times 10^(23)$ ambient preimages fell to a 64-state DP in `45,056` edge visits, and a `289` B circuit with a certified $K_(128)$ minor and Boolean degree $255$ timed out `CaDiCaL` at `250,000` conflicts yet surrendered to 24 local alphabet matchings. Compactness (`<= 250` B) routinely exposes local congruences that bypass worst-case SAT or algebraic-degree barriers.
2. *Adversarial Verification Changes What You Ship:* Running our own v1 `rr83` binary for `180,000,000` fresh exchanges exposed its $2^(-24.25)$ ephemeral DFR (`9` failures). Testing special coordinate triples at $(7, 4, 3)$ disproved universal Koszul vanishing ($dim S'_4 (3) = 7$ on ${0, 1, 5}$). Sprint 10A then explained that counterexample exactly (seven singular Moore minors), turned the sampled law into a worst-case theorem, and found that v1's 256-bit intermediate KDF capped the end-to-end margin below $2^(277)$ gates regardless of parameters. In Sprint 10B, ground-truth diagnostics caught spurious rank-one hits (`16/3,000` failures) and correlated schedule misses (`5/100,000`) before any campaign ran. Each finding changed what we shipped: v1 was retired, the KDF made direct, and the decoder given a bounded plurality vote and a wider schedule.
3. *Geometry-to-SIMD Alignment:* On `MIKE-V`, mapping 16-coordinate 4D theta points onto two 8-lane AVX-512 IFMA vectors and applying sparse Montgomery REDC over $p = "TOP" dot B^(N-1) - 1$ delivered the `4.42x` hot-chain speedup (`17.69 -> 4.00` ms) while mechanized interval bounds prevented silent `vpmadd52` top-bit truncation.

== Concrete Open Problems

1. *Formal `RR-ILRPC` v2 IND-CCA & Repair Proofs:* Writing a static-key IND-CCA reduction for the v2 direct-KDF wrapper in the QROM that accounts for adversarially searched failing ciphertexts. Proving that rank-one peeling succeeds at every defect up to its depth (rank-nullity covers only $t = 7$, $delta <= 2$; the $t = 5$, $delta = 3$ scans and the bounded vote are heuristic), and bounding product rank loss separately. Today the modeled $<= 2^(-135.73)$ / $<= 2^(-71.99)$ assume full product rank and perfect repair. The measurement-only 95% Clopper--Pearson bounds are $< 3.00 times 10^(-6)$ per profile (`0/1,000,000` natural) and $< 2.73 times 10^(-5)$ per planted stratum (`0/110,000`). The $approx 2^(-46)$ figure is only an illustrative model-weighted contribution of one stratum, using the modeled factor $2^(-31)$ and the planted sampling law. Determining the exact minimum covering sizes ($281 <= L_2 <= 346$, $5","325 <= L_3 <= 6","379$).
2. *Structured Koszul Optimum & Reversible Costs:* Deciding whether the optimistic out-of-grid Support-Minors endpoint of `284.42` bits at $(103, 97)$ ($a = 24$, $b = 2$) is attainable. Identifying the exact maximizing production subsets behind the `0.8800` fill bound. Proving the conjectural generic syzygy count used in the cost formula. Replacing the optimistic quantum placeholders ($G = w$, $d_o = 1$) with concrete reversible circuits for the structured oracle. Extending constant-time evidence beyond Zen 5 and GCC 14.
3. *Concrete Impact of Wesolowski `2026/1486` on `MIKE-V`:* Determining concrete memory-aware crossover costs for the heuristic $p^(1\/3 + o(1))$ solver @wesolowski2026 on `FastMIKE-V` (`637` bits) and `RigorousMIKE-V` (`764` bits).
4. *DHKEM-`MIKE` IND-CCA Proof, Binary Formal Verification, & Scalar Vectorization:* Proving IND-CCA2 security for the RFC 9180 wrapper over MIKE's GapCDH NIKE, verifying `src/ifma.c` directly with CBMC/Frama-C (replacing hand-mirrored `bounds.py`), and vectorizing MIKE's scalar KeyGen/gluing/precomputation to bring `RigorousMIKE-V` (`384` B) under `10` ms.
5. *Global Hidden-Partition Evaluators:* Determining whether any compact ($<= 250$ B) non-isogeny evaluator can hide a global 256-bit boundary partition without exposing a local congruence, linear projection, or low-width state cut.

= Conclusion <sec:conclusion>

Across nine adversarial rounds spanning 22 tested construction groups, we found no original non-MIKE post-quantum Category 5 KEM below `500` bytes; every compact non-MIKE candidate we built fell inside the Three-Way Vice of algebraic-group attacks, local rigidity stripping, or noise/module-action floors. Yet the same disciplined search delivered two concrete, verified, dual-licensed engineering artifacts on opposite ends of the Category 5 Pareto frontier: *`RR-ILRPC` v2* (`2,063` B ephemeral CT-2 and `2,395` B static-key-candidate CT-3 rank-metric KEMs at `98.6` and `270.9` µs Decaps, with a direct KDF, rank-one peeling repair, and proved worst-case Koszul fill bounds) and an *8-way AVX-512 IFMA 4D-theta engine* bringing upstream `320` B `FastMIKE-V` below `10` ms per DHKEM operation (`9.05` / `6.36` ms) with a `79/79` mechanized interval-bound audit. Alongside standalone `Cobalt-769/1033`, these results offer concrete, transparently scoped post-quantum diversity across lattices, rank-metric codes, and higher-dimensional isogenies.
