#import "template.typ": *

= Methodology: The Nine-Round Iterative Falsification Process <sec:process>

Cryptographic literature naturally exhibits survivorship bias: finished papers present a clean construction without documenting the discarded families and structural obstructions that shaped it. Because our goal was to explore beyond the `2,431` B lattice baseline of `Cobalt-1033`—testing both sub-2 KB non-lattice KEMs and the sub-500-byte frontier—we organized the work as a *nine-round adversarial search-and-falsify loop*.

== Operational Rules

Every round enforced five strict criteria:
1. *Concrete Wire Serialization First:* Every candidate had to specify full-width key generation, encapsulation, and decapsulation on 256-bit seeds, with exact serialized `PK` and `CT` byte counts (or clearly labeled analytical projections when an implementation was not built).
2. *Immediate Hostile Cryptanalysis:* Every prototype was attacked in executable code—using lattice estimators, importance sampling, `CaDiCaL` SAT, Gröbner/F4 elimination, Sage/`passagemath` supersingular isogenies and Kani gluing @kani1997, `Regina` 3-manifold tools, `curver`/`flipper` mapping-class solvers, and `dudect` timing harnesses—before making security claims.
3. *No Assumption-H Blind Spots:* Wherever decryption failure rates (DFRs) relied on heuristic rounding independence, we actively constructed correlated-carry counterexamples and calibrated tail models against large empirical campaigns.
4. *Zero Rebranding of Prior Art:* When a direction converged on an existing paradigm (such as MIKE's rank-2 Hermitian module action @mike2026 or the unreviewed October 2026 `eigenx` lollipop trapdoor @eigenx2026), we credited upstream explicitly and pivoted either to verifiable systems engineering or to a genuinely distinct mathematical territory.
5. *Obstruction-Driven Pivoting:* Every failure had to isolate a *specific algebraic, analytic, or combinatorial cause*, guiding the next round toward structures immune to prior breaks.

== Progression Across Rounds 1--9

@fig:nine_round_map summarizes the full nine-round trajectory, showing how obstructions in earlier rounds drove both the two shipped engineering tracks and the later explorations into non-commutative, topological, and uncharted foundations.

#figure(
  image("figs/fig2_nine_round_map.svg", width: 100%),
  caption: [Nine-round iterative falsification and discovery trajectory. Red cards mark falsified or obstructed construction groups; amber plates highlight tested size floors, heuristics, or prior-art overlaps; emerald cards trace the two shipped deliverables (`RR-ILRPC` and the `MIKE-V` AVX-512 IFMA engine).],
) <fig:nine_round_map>

- *Rounds 1--3 (Lattice Plateau & Local-Structure Breaks):* Attempting to push Artin--Schreier Ring-LWR/NTRU below `1.9` KB at $N = 857$ (`1,823` B) uncovered explicit carry-run weak keys with $"DFR" >= 2^(-49.21)$ (and $2^(-165.67)$ under tight spectral caps), while provable dithered Module-LWR+$E_8$ and Hsu--Kakade--Zhang (HKZ) @hsu2012 parameter sweeps settled at `2.11`--`2.45` KB. In parallel, 13 planted local-CSP families (including girth $>= 5$ graphs and 3--5-uniform hypergraphs) all fell `8/8` in `0.39`--`16.83` ms to public threshold percolation (*Monotone Seed Heuristic*), four non-abelian group-word/dynamical prototypes broke publicly, and unstructured binary Stationary-MinRank at `500`--`989` B collapsed to `22.6`--`37.6` bits of support entropy.
- *Rounds 3--6, Track A (`RR-ILRPC`):* Rank-metric ideal codes ($Theta(lambda^(4\/3))$) emerged as the tightest sub-millisecond non-lattice path. Introducing *Support Rounding*, *Trace-Dual Closure*, *Kernel-Search Repair*, and zero-byte *Plain-Chart FO* produced our `1,765` B and `2,189` B constant-time VPCLMULQDQ C library (`237.3`--`281.7` µs local exchanges) alongside our algebraic discovery and `45,072`-matrix analysis of the *Ideal-Code Support-Minors Koszul Kernel*.
- *Rounds 5--6, Track B (`MIKE-V` AVX-512 IFMA):* Identifying upstream `MIKE` @mike2026 as the sole unbroken sub-500-byte Category 5 scheme (`320`--`384` B), we verified freeness of its specified modules against `ePrint 2026/3096` @steinitz2026 and engineered an 8-way AVX-512 IFMA 4D-theta engine with sparse Montgomery REDC and a `74/74` mechanized interval-bound audit.
- *Round 7 (Dropping Commutativity):* Recognizing that two-party commuting NIKE constrains you to abelian or graded-commutative tensor categories, Round 7 targeted asymmetric `< 500` B trapdoor OWFs across non-commuting algebraic geometry (bare-curve EndRing, genus-2 RM lollipops, orthogonal-mask $E_A^n$, 4D torus-lollipops) and function-field / birational algebra (Drinfeld modules, simple rank-3 Anderson $t$-motives, Ore skew-polynomials, rational and Cremona maps, cubic towers).
- *Round 8 (Exotic Geometry, Characteristic $p$, & Topology):* Round 8 tested genus-3 superspecial threefolds over $FF_p$ (numerically confirming the classical unimodular rank-3 Hermitian mass formula across 31 primes and measuring split-walk hitting times), height-$h >= 3$ formal groups and Dieudonné modules, wild characteristic-$p$ compositions, and 18 serialized `< 375` B profiles across 3-manifold Dehn surgery, Pachner walks, $"Mod"(Sigma_g)$, automata/cellular automata, and confluent string rewriting / small-cancellation groups.
- *Round 9 (The Unknown Route):* Pushing outside standard cryptology, Round 9 built and attacked supersingular K3 period walks and Prym varieties, full-size fixed-gauge $p$-adic Mumford/Schottky curves, cluster algebras and Yang--Baxter/QRT integrable maps, a certified $K_(128)$-minor / degree-$255$ crossing circuit, a 3,843-vertex finite-field 2D tensor rectangle, and a coherent finite-field diffraction grating with $> 2^(594)$ compatible phases—crystallizing the *Three-Way Vice* (@sec:vice).
