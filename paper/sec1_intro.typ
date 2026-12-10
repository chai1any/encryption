#import "template.typ": *

= Introduction <sec:intro>

Post-quantum key encapsulation at NIST Category 5 (commonly screened against a $2^(272)$ classical gate estimate for AES-256 exhaustive search, alongside quantum depth and memory models) exhibits a wide structural divide. The NIST standard `ML-KEM-1024` (FIPS 203 @fips203) sends $1","568$ bytes of public key and $1","568$ bytes of ciphertext ($3","136$ PK+CT bytes in aggregate, each direction alone exceeding a $1","500$-byte Ethernet MTU before protocol headers) while concentrating internet transport security onto cyclotomic Module-LWE. In separate standalone work, *Cobalt* @cobalt769 eliminated cyclotomic structure using the degree-$Q$ Artin--Schreier extension $FF_Q [x] \/ (x^Q - x - 1)$ and reduced wire totals by $22.5\%$ at Category 5 (`Cobalt-1033`, $2","431$ B vs. `ML-KEM-1024`) and $23.5\%$ at Category 3 (`Cobalt-769`, $1","739$ B vs. `ML-KEM-768`).

Breaking past that lattice plateau raised two deeper research questions:
1. *How far below $2$ KB can an original, sub-millisecond, non-lattice Category 5 KEM reach with constant-time software execution and transparent algebraic cryptanalysis?*
2. *Does any original post-quantum trapdoor outside the MIKE rank-2 Hermitian module-action paradigm @mike2026 (`320`--`384` B) survive below $500$ bytes PK+CT at Category 5?*

Rather than relying on folklore, we executed a *nine-round adversarial search-and-falsify program* in which every mathematical hypothesis was implemented on concrete 256-bit seeds and immediately attacked in executable code (Python, Sage/`passagemath`, C, Rust, `Regina`, `curver`/`flipper`, and `CaDiCaL`). Each break yielded an explicit mathematical obstruction that directed the next round into genuinely untouched territory.

== Scope, Attribution, and Related Work

To keep scholarly credit unambiguous, this monograph separates four bodies of work:
- *Standalone Lattice Prior Work (Separate):* `Cobalt-769`, `Cobalt-769D`, and `Cobalt-1033` @cobalt769 remain published independently (`https://cobalt769.org`). We include `Cobalt-1033` (`2,431` B, `79.1` µs native Decaps) solely as a measured Category 5 lattice baseline.
- *Nine-Round Falsification Map (@sec:process and @sec:impossibility):* Live constructions and breaks across *22 groups of tested families*—including the exact $N = 857$ Artin--Schreier carry-run weak key, the *Monotone Seed Heuristic* for planted local CSPs, the *34-Pair Plane Cremona Prediction Theorem*, numerical confirmation of the rank-3 unimodular Hermitian mass formula over $FF_p$, full-size fixed-gauge $p$-adic Mumford/Schottky Newton recovery, and public alphabet-partition stripping of a certified $K_(128)$-minor / degree-$255$ crossing circuit.
- *Original Non-Lattice Primitive — `RR-ILRPC` & Koszul Kernel Analysis (@sec:rr):* *Support-Rounded Ideal-LRPC* (`1,765` B ephemeral / `2,189` B static CT-1) and our algebraic study of the *Ideal-Code Support-Minors Koszul Kernel* (`45,072` matrices, plus an explicit counterexample showing universal vanishing fails for special coordinate guesses).
- *Verified Arithmetic Engineering for Upstream `MIKE-V` (@sec:mike):* `MIKE` is the cryptographic primitive of Basso, Dartois, Duparc, Eriksen, Kunzweiler, Meyer, Pope, Reijnders, Robert, Rueger, and Schaeffler @mike2026 (commit `6057473e`). We do *not* claim or rebrand MIKE; our contribution is the drop-in *8-way AVX-512 IFMA 4D-theta engine* with sparse Montgomery REDC, its `74/74` mechanized interval-bound audit, `611,710+` extreme stress cases, and scoped Fast-V Weil-chain PC-trace audit.

*Related Work.* Compact post-quantum encryption sits at the intersection of four literatures: (i) rank-metric LRPC and ROLLO @lrpc2013 @rollo, where algebraic Support Minors @bardet2020sm @bbbgnrt2020 and decoding-failure repair govern parameter floors; (ii) Hamming-metric codes such as `BIKE` @bike (`10,276` B at L5), `HQC` @hqc (`21,658` B), and Classic McEliece (whose `~200` B ciphertexts require `~1` MB public keys); (iii) higher-dimensional isogeny PKE/NIKE constructions including `POKÉ` @poke2025, `PIKE` @pike2026, `INKE` @inke2025, `CORAL` @coral2026, Robert's module action @robert2024module, and `MIKE` @mike2026, alongside late-2026 attacks @wesolowski2026 @santos2026 @steinitz2026; and (iv) AVX-512 IFMA multi-limb prime-field arithmetic @gueronkrasnov2016 @cheng2022ifma, which we adapt to 16-coordinate 4D theta points over sparse primes $p = "TOP" dot 2^(52(N-1)) - 1$.

== Category 5 Landscape and Shared Notation

@tab:master and @fig:landscape compare our shipped implementations against standardized and 2025--2026 baselines. To ensure apples-to-apples latency comparisons, we benchmarked native OpenSSL 3.5.9 `ML-KEM-1024` (`EVP_PKEY`) on the same pinned AMD EPYC 9B45 core (CPU 39, 5-run medians of 500 trials): `54.8` µs KeyGen, `31.8` µs Encaps, `48.2` µs Decaps, and `135.1` µs total exchange.

#figure(
  placement: top,
  booktabs(
    columns: (1.28in, 0.78in, 0.34in, 0.34in, 0.38in, 0.42in, 0.72in, 1fr),
    align: (left, left, right, right, right, right, right, left),
    text-size: 7.2pt,
    header: ([Scheme], [Family], [PK], [CT], [Wire], [$Delta$], [Decaps], [DFR / Threat-Model Scope]),
    rows: (
      ([`ML-KEM-1024` @fips203], [Module-LWE], [1,568], [1,568], [3,136], [base], [48.2 µs], [NIST FIPS 203 (OpenSSL 3.5.9)]),
      ([`Cobalt-1033` @cobalt769], [NTRU-LWR], [1,293], [1,138], [2,431], [$-22.5\%$], [79.1 µs], [Prior work (separate repo)]),
      ([`INKE-V` (PKE) @inke2025], [Isogeny (2D)], [1,289], [904], [2,193], [$-30.1\%$], [—], [External (Dec. 2026 comp. PKE)]),
      ([*`RR-ILRPC-103-89`*], [*Rank-Metric*], [*1,146*], [*1,043*], [*2,189*], [*$-30.2\%$*], [*158.2 µs*], [*CT-FO*, $P[delta>=2]=2^(-64.6)$ (model)]),
      ([`RR-ILRPC-97-89`], [Rank-Metric], [1,080], [983], [2,063], [$-34.2\%$], [61.0 µs], [VT-FO ($delta<=4$), DFR $2^(-146.2)$ (model)]),
      ([*`RR-ILRPC-83-89`*], [*Rank-Metric*], [*924*], [*841*], [*1,765*], [*$-43.7\%$*], [*152.9 µs*], [*Ephemeral CT-FO*, DFR $approx 2^(-24.25)$]),
      ([`RR-ILRPC-79-83`], [Rank-Metric], [820], [741], [1,561], [$-50.2\%$], [—], [Min ephemeral param. point]),
      ([`PIKE-V` (PKE) @pike2026], [Isogeny (2D)], [551], [808], [1,359], [$-56.7\%$], [—], [External (Dec. 2026 comp. PKE)]),
      ([`POKÉ-V` (PKE) @poke2025], [Isogeny (2D)], [540], [624], [1,164], [$-62.9\%$], [—], [External (EC 2025 comp. PKE)]),
      ([`4D Torus-Lollipop`], [Isogeny (4D)], [320], [320], [640], [$-79.6\%$], [—], [Analytical est.; overlaps `eigenx`]),
      ([*`RigorousMIKE-V`*], [*Isogeny (4D)*], [*192*], [*192*], [*384*], [*$-87.8\%$*], [*14.20 ms*], [IFMA DH (FO `35.88` ms, `416` B)$dagger$]),
      ([*`FastMIKE-V`*], [*Isogeny (4D)*], [*160*], [*160*], [*320*], [*$-89.8\%$*], [*6.36 ms*], [IFMA DH (FO `15.38` ms, `352` B)$dagger$]),
    ),
  ),
  caption: [Master NIST Category 5 comparison (wire counts in bytes; $Delta$ vs. `ML-KEM-1024`). Native latencies measured on pinned AMD EPYC 9B45 cores (`ML-KEM-1024` & `RR-83`/`103` on CPU 39; `Cobalt-1033` & `MIKE-V` on CPU 12; `RR-97` VT on CPU 8). External compressed PKE sizes follow @inke2025 (Dec. 2026 rev., Table 1). $dagger$ `MIKE-V` Category 5 parameters assume the pre-`2026/1486` cost model; under an asymptotic free-memory $p^(1\/3)$ charge @wesolowski2026, $637$- and $764$-bit primes give $approx 212$ and $255$ bits.],
) <tab:master>

#figure(
  image("figs/fig1_cat5_landscape.svg", width: 100%),
  caption: [Category 5 wire size and latency landscape: (a) stacked PK and CT bytes relative to the $500$-byte moonshot target and $1","500$-byte single-packet Ethernet MTU; (b) measured decapsulation latency on pinned AMD EPYC 9B45 across lattices (including native OpenSSL 3.5.9 `ML-KEM-1024` at `48.2` µs), rank-metric CT-FO (`RR-ILRPC`), and our AVX-512 IFMA speedup for upstream `MIKE-V`.],
) <fig:landscape>

Because this monograph spans lattices, rank-metric codes, isogenies, and formal arithmetic, @tab:notation disambiguates recurring symbols across sections.

#figure(
  booktabs(
    columns: (0.75in, 1.45in, 1fr),
    align: (left, left, left),
    text-size: 7.7pt,
    header: ([Symbol], [Section Scope], [Meaning]),
    rows: (
      ([$n, m, r, d$], [@sec:rr (`RR-ILRPC`)], [Ideal code degree ($n$), $FF_(2^m)$ extension ($m$), error rank ($r$), key rank ($d$)]),
      ([$E_T, T$], [@sec:rr (`RR-ILRPC`)], [Chart error support $E_T = {(a, T a)}$ and binary chart matrix $T in FF_2^((m-r) times r)$]),
      ([$S, delta$], [@sec:rr.3 vs. @sec:rr.4], [Syndrome span $S subset.eq E dot F$ & defect $delta = dim(E dot F) - dim S$; in @sec:rr.4, $S = omega_K and Lambda^(r-2) (V)$]),
      ([$a, b, kappa_b$], [@sec:rr.4 (Koszul)], [Hybrid column guesses ($a$), Support-Minors Macaulay degree ($b$), public kernel dim ($kappa_b$)]),
      ([$p, B, N$], [@sec:mike (`MIKE-V`)], [Sparse prime $p = "TOP" dot B^(N-1) - 1$, IFMA radix $B = 2^(52)$, limb count $N in {13, 15}$]),
    ),
  ),
  caption: [Disambiguation of recurring mathematical symbols across sections.],
) <tab:notation>
