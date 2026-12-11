#import "template.typ": *

#show: monograph.with(
  title: "Beyond Lattice Monoculture at NIST Category 5: A Nine-Round Systematic Search, Support-Rounded Ideal-LRPC, and Sub-10 ms AVX-512 IFMA 4D-Theta Isogenies",
  subtitle: "An Empirical Falsification Map Across 22 Construction Groups, Hardened Sub-2.4 KB Rank-Metric KEMs, and Verified 320-Byte Isogeny Engineering",
  running-title: "Beyond Lattice Monoculture at NIST Category 5",
  author: "Chaitanya Mishra  ·  Aditya Singh Bhandari (Mony)",
  affiliation: "Chony Inc",
  email: "chaitanya@chony.si",
  collab: "Built with Tow, Fusion, and Dork",
  date: "December 2026",
  artifacts: [Portal: #link("https://encryption.red")[`encryption.red`] · Monorepo: #link("https://github.com/chai1any/encryption")[`chai1any/encryption`] · Prior Lattice Work: #link("https://cobalt769.org")[`cobalt769.org`]],
  abstract: [
    NIST Category 5 post-quantum key encapsulation is dominated by cyclotomic Module-LWE (`ML-KEM-1024`, $3","136$ bytes PK+CT). After reducing lattice wire overhead by $22.5\%$--$23.5\%$ in the standalone *Cobalt* monograph (`Cobalt-1033`, $2","431$ bytes), we ran a nine-round experimental search asking: (i) how compact can an original, sub-millisecond, non-lattice Category 5 KEM become once its failure rate and key derivation are hardened, and (ii) can any original trapdoor outside the MIKE rank-2 Hermitian module-action paradigm (`320`--`384` bytes) fit below $500$ bytes?

    First, we document a reproducible falsification map across *22 groups of tested constructions*: sub-1.9 KB Artin--Schreier BCH/NTRU (explicit $2^(-49.21)$ carry-run weak key), 13 planted local-CSP families, non-abelian group words, Drinfeld and simple rank-3 Anderson $t$-motives, Ore skew-polynomials, rational and Cremona maps (proving a *34-pair i.i.d. prediction bound* $> 1\/2$, via a nonzero-evaluation rule, on any distribution avoiding the base loci of the map and its inverse), height-$h >= 3$ formal groups and Dieudonné modules, wild characteristic-$p$ compositions, 18 low-dimensional topology / $"Mod"(Sigma_g)$ / automata / rewriting profiles, non-MIKE isogenies in genera 1--3, supersingular K3 / Prym varieties, $p$-adic Mumford/Schottky curves, cluster / Yang--Baxter / QRT systems, a certified $K_(128)$-minor / degree-$255$ crossing circuit, 2D tensor rectangles, and coherent diffraction gratings. Across all tested designs, failure organizes into a *Three-Way Vice* (algebraic-group Shor/Kuperberg, local rigidity stripping, and noise/Eilenberg--Watts floors).

    Second, we present *`RR-ILRPC` v2* (*Support-Rounded Ideal-LRPC*), an original rank-metric KEM shipped in two hardened profiles: `RR-ILRPC-97-89` ($2","063$ B, $-34.2\%$ vs. `ML-KEM-1024`, ephemeral, CT-2 repair, modeled DFR $<= 2^(-71.99)$, generic rank-decoding estimate $297.15$ bits, `98.6` µs Decaps) and the static-key candidate `RR-ILRPC-103-97` ($2","395$ B, $-23.6\%$, CT-3 repair, modeled DFR $<= 2^(-135.73)$ assuming full product rank and perfect repair to depth, $312.47$ bits, `270.9` µs Decaps). v2 retires our v1 profiles (`83-89`, measured DFR $2^(-24.25)$; `103-89`, modeled $2^(-64.6)$). It also removes a 256-bit intermediate KDF that our audit showed capped v1's end-to-end IND margin below $2^(277)$ gates. Its always-on *rank-one peeling* decoder with a constant-time bounded 16-slot plurality vote runs about $190 times$ faster than a complete $11","811$-plane geometric covering. Verification comprises $550","000$ planted defects and $2","000","000$ natural exchanges with zero wrong keys, $40","000$ malformed ciphertexts, identical control-flow traces, GCC/clang sanitizers, and eleven $10^7$-measurement `dudect` pairs in the oracle-enabled test build ($max |t| = 3.414$). Repair through depth is verified empirically, not proved. For the *Ideal-Code Support-Minors Koszul Kernel*, we replace a sampled generic law with worst-case certificates over *all* coordinate choices. We certify $1","452$ exact small-field maxima, which explain our $(7,4,3)$ counterexample by seven singular Moore minors. We also prove a production upper bound under which $0 \/ 2","520$ fill cells reach the solving threshold (at most `0.8800` at $(103, 97)$), while an optimistic out-of-grid endpoint of `284.42` bits remains open. Third, we present a drop-in *8-way AVX-512 IFMA 4D-theta engine* with sparse REDC for upstream `MIKE-V` (`ePrint 2026/2377`), cutting the hot 4D chain by $4.42 times$ (`17.69 -> 4.00` ms) to achieve sub-10 ms `320` B DHKEM operations (`9.05` ms Encaps, `6.36` ms Decaps; `15.38` ms experimental `352` B FO Decaps; `18.07` ms full DHKEM exchange including key generation), backed by a `79/79` mechanized interval-bound audit of a hand-mirrored kernel model, `611,710+` stress tests, and identical `52.97M`-instruction Fast-V Weil-chain PC traces.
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
