#import "template.typ": *

#show: monograph.with(
  title: "Beyond Lattice Monoculture at NIST Category 5: A Nine-Round Systematic Search, Support-Rounded Ideal-LRPC, and Sub-10 ms AVX-512 IFMA 4D-Theta Isogenies",
  subtitle: "An Empirical Falsification Map Across 22 Construction Groups, Original Sub-2 KB Rank-Metric KEMs, and Verified 320-Byte Isogeny Engineering",
  running-title: "Beyond Lattice Monoculture at NIST Category 5",
  author: "Chaitanya Mishra  ·  Aditya Singh Bhandari (Mony)",
  affiliation: "Chony",
  email: "chaitanya@chony.si",
  collab: "Built with Tow, Fusion, and Dork",
  date: "December 2026",
  artifacts: [Portal: #link("https://encryption.red")[`encryption.red`] · Code: #link("https://github.com/chai1any/rr-ilrpc")[`rr-ilrpc`] · #link("https://github.com/chai1any/mike-avx512-ifma")[`mike-avx512-ifma`] · Prior Lattice Work: #link("https://cobalt769.org")[`cobalt769.org`]],
  abstract: [
    NIST Category 5 post-quantum key encapsulation is dominated by cyclotomic Module-LWE (`ML-KEM-1024`, $3","136$ bytes PK+CT). After reducing lattice wire overhead by $22.5\%$--$23.5\%$ in the standalone *Cobalt* monograph (`Cobalt-1033`, $2","431$ bytes), we ran a nine-round experimental search asking: (i) how far below $2$ KB can an original, sub-millisecond, non-lattice Category 5 KEM reach, and (ii) can any original trapdoor outside the MIKE rank-2 Hermitian module-action paradigm (`320`--`384` bytes) fit below $500$ bytes?

    First, we document a reproducible falsification map across *22 groups of tested constructions*: sub-1.9 KB Artin--Schreier BCH/NTRU (explicit $2^(-49.21)$ carry-run weak key), 13 planted local-CSP families, non-abelian group words, Drinfeld and simple rank-3 Anderson $t$-motives, Ore skew-polynomials, rational and Cremona maps (proving a *34-pair i.i.d. prediction bound* $> 1\/2$ on any base-point-avoiding distribution), height-$h >= 3$ formal groups and Dieudonné modules, wild characteristic-$p$ compositions, 18 low-dimensional topology / $"Mod"(Sigma_g)$ / automata / rewriting profiles, non-MIKE isogenies in genera 1--3, supersingular K3 / Prym varieties, $p$-adic Mumford/Schottky curves, cluster / Yang--Baxter / QRT systems, a certified $K_(128)$-minor / degree-$255$ crossing circuit, 2D tensor rectangles, and coherent diffraction gratings. Across all tested designs, failure organizes into a *Three-Way Vice* (algebraic-group Shor/Kuperberg, local rigidity stripping, and noise/Eilenberg--Watts floors).

    Second, we present *`RR-ILRPC`* (*Support-Rounded Ideal-LRPC*), an original rank-metric KEM achieving $1","765$ B (`RR-ILRPC-83-89`, $-43.7\%$ vs. `ML-KEM-1024`, modeled attack $2^(283.05)$, ephemeral-only with measured DFR $9 \/ 180","000","000 approx 2^(-24.25)$) and $2","189$ B (`RR-ILRPC-103-89`, $-30.2\%$, modeled attack $2^(297.32)$, always-on CT $delta = 1$ repair, modeled $P[delta >= 2] = 2^(-64.6)$) at `237.3`--`281.7` µs constant-time VPCLMULQDQ exchanges (`800k`-sample `dudect` $|t| <= 3.32$), alongside our analysis of the *Ideal-Code Support-Minors Koszul Kernel* (`45,072` matrices, plus an explicit counterexample at $(7,4,3)$ disproving universal vanishing for arbitrary coordinate choices). Third, we present a drop-in *8-way AVX-512 IFMA 4D-theta engine* with sparse REDC for upstream `MIKE-V` (`ePrint 2026/2377`), cutting the hot 4D chain by $4.42 times$ (`17.69 -> 4.00` ms) to achieve per-operation sub-10 ms `320` B DH timings (`9.05` ms Encaps, `6.36` ms Decaps; `15.38` ms experimental FO Decaps; `18.07` ms full DH exchange), backed by a `74/74` mechanized interval-bound audit, `611,710+` stress tests, and identical `52.97M`-instruction Fast-V Weil-chain PC traces.
  ],
)

#include "sec1_intro.typ"
#include "sec2_process.typ"
#include "sec3_impossibility.typ"
#include "sec4_rr_ilrpc.typ"
#include "sec5_mike_ifma.typ"
#include "sec6_synthesis.typ"

#v(0.8em)
#{
  set text(size: 8.5pt)
  set par(leading: 0.52em, spacing: 0.55em)
  bibliography("references.bib", title: "References", style: "ieee")
}

#v(0.8em)
#include "appendices.typ"
