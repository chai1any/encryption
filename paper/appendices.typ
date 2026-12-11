#import "template.typ": *

#set heading(numbering: "A.1")
#counter(heading).update(0)

= Reproducibility Manifest and Public Artifact Index

All shipped implementations are dual-licensed (`MIT OR Apache-2.0`) and bundled in the unified `encryption` repository (with `cobalt769` maintained separately). Hardware requirements: x86-64 Linux with `VPCLMULQDQ` for `rr-ilrpc` and `AVX-512 IFMA` (`avx512ifma`) for `mike-avx512-ifma` (tested on AMD EPYC 9B45 Zen 5, GCC 14.2, clang 19.1.7 for sanitizers, OpenSSL 3.5.10, Python 3.13). `rr-ilrpc` v2 additionally requires AVX-512. Note: archival Round 1--9 falsification scripts, the Koszul sweep, the Round 5 variable-time `(97,89)` decoder, the Sprint 10A shortening and fill certificates, and the geometric-covering prototype are recorded in our research archive and are not bundled inside the compact C library repositories below.

#figure(
  placement: none,
  booktabs(
    columns: (1.42in, 1.50in, 1fr),
    align: (left, left, left),
    text-size: 7.2pt,
    header: ([Repository / Artifact], [Public Link], [Exact Verification Commands]),
    rows: (
      ([*`rr-ilrpc`* (Breakthrough I)], [#link("https://github.com/chai1any/rr-ilrpc")[`github.com/chai1any/rr-ilrpc`]], [`make && make test && make san` \ `tests/run_all.sh` (correctness campaign) \ `tests/audit_ct.sh 20` (static + trace equality) \ `tests/run_dudect.sh` (11 pairs, $10^7$ each) \ `tests/run_bench.sh` (latency, TCP+GCM, MT)]),
      ([*`mike-avx512-ifma`* (Breakthrough II)], [#link("https://github.com/chai1any/mike-avx512-ifma")[`github.com/chai1any/mike-avx512-ifma`]], [`python3 audit/bounds.py` (`79/79` checks) \ `./src/run.sh` (upstream `https://github.com/tensor-MIKE/mike_c.git` at `6057473e`) \ `./audit/run_audit.sh` (same upstream and pin, `SOURCE=` override; bounds, stress, static, exchanges, PC)]),
      ([`cobalt769` (Separate Lattice Work)], [#link("https://github.com/chai1any/cobalt769")[`github.com/chai1any/cobalt769`] \ #link("https://cobalt769.org")[`cobalt769.org`]], [`cargo test --release --manifest-path cobalt769-rs/Cargo.toml`]),
    ),
  ),
  caption: [Public repositories and exact CLI verification commands matching shipped Makefiles and scripts.],
) <tab:artifacts>

= Consolidated Verification Evidence Ledger

@tab:verification compiles every verification check across our shipped binaries and archival research campaigns, explicitly stating which binary or parameter set each row tested.

#figure(
  placement: none,
  booktabs(
    columns: (0.85in, 1.75in, 0.85in, 1fr),
    align: (left, left, right, left),
    text-size: 7.3pt,
    header: ([Artifact], [Verification Gate & Scope], [Sample], [Observed Outcome]),
    rows: (
      ([`RR v2` (10B)], [Planted defects, full `decaps` + 32-byte key compare (`103-97` $delta = 1..3$, `97-89` $delta = 1, 2$)], [550,000], [`550,000/550,000` correct; 0 out-of-space peels in 500k ground-truth trials]),
      ([`RR v2` (10B)], [Natural unconditioned exchanges], [2,000,000], [`1,000,000/1,000,000` per profile, 0 wrong keys]),
      ([`RR v2` (10B)], [Malformed CTs (8 kinds) vs. independent rejection hash; non-canonical PKs], [40,000 + 400], [All bit-exact implicit rejections; `400/400` PKs rejected]),
      ([`RR v2` (10B)], [GCC 14 + clang 19 ASan+UBSan; KATs; static scan; `trace-pc` (10 / 9 classes $times$ 20)], [per toolchain], [0 reports; KATs `35c38188…` / `b2d20d3f…`; traces `29cc97b0d3410a5f` / `4775660c90d697dd`]),
      ([`RR v2` (10B)], [Full `Decaps` `dudect`, 11 pairs, 262,144 fresh inputs per class (oracle-enabled test build; $9.9 times 10^6$ counted per pair)], [110,000,000], [All max $|t|$ over 101 tests $<= 3.414$ (`103-97`) and $<= 3.173$ (`97-89`); 0 bad outputs]),
      ([`RR v2` (10B)], [Pinned latency (7 runs) & live TCP + AES-256-GCM (7 $times$ 2,000)], [per profile], [Decaps `270.9` / `98.6` µs; RTT `434.9` / `228.4` vs. `189.2` µs (`ML-KEM-1024`)]),
      ([Koszul (10A)], [Exact worst-case shortening & production fill bound], [1,452 maxima], [Certified; `0/2,520` fill cells reach 1; max `0.8800` at `(103,97)`]),
      ([`rr83` (v1, retired)], [Fresh-key round trips (ephemeral DFR check)], [180,000,000], [`9` implicit rejections ($2^(-24.25)$, model $2^(-24.6)$)]),
      ([`RR-ILRPC` (R5)], [Natural fresh-key campaign (`64M` `(97,83)`, `4M` `(97,89)`, `0.8M` 7 sets; VT $delta<=4$)], [68,800,000], [0 failures, 0 wrong keys]),
      ([`RR-ILRPC` (R5)], [Forced-defect & structured strata (`(97,89)` VT)], [426,200], [0 failures (`120k` $delta=1..3$, `50k` $delta=4$, `200` $delta=5$, `16.2k` str.)]),
      ([`RR-ILRPC` (R5)], [Ideal Support-Minors Koszul sweep], [45,072 mats], [`44,856` checked, `216` skipped; `52/52` sampled ranks; `(7,4,3)` counterexample]),
      ([`RR-ILRPC` (R5)], [Standard vs. support-rounded SM control], [14,952 pairs], [`14,216` identical (control `14,256/14,952`)]),
      ([`MIKE IFMA`], [Mechanized interval-bound audit of a hand-mirrored kernel model (`audit/bounds.py`, 661 lines, SHA-256-pinned to `src/ifma.c`)], [79 checks], [`79/79` PASS (57-bit accum. peak, $< 2p$ closure)]),
      ([`MIKE IFMA`], [Extreme stress (`Fast`/`Rig` Release & ASan+UBSan)], [1,649,224], [`611,710` / `612,902` Rel. + `211,710` / `212,902` San. (about 1.65M checks incl. alias comparisons, 18 chain lengths `1..100`): 0 fails]),
      ([`MIKE IFMA`], [Bit-exact exchanges (`ref == broadwell == ifma`)], [128 exch.], [`64/64` Fast-V + `64/64` Rigorous-V (`152,760` R5 / `611,040` R6 ckpts)]),
      ([`MIKE IFMA`], [Static `objdump` (`vec_fp2_mul` + chain) & Fast-V Weil-chain PC trace], [52,967,611 insns], [`0` `div`/indirect; identical chain PC & gather-index hashes; address hashes differ (reported separately)]),
      ([`MIKE` (R3)], [Steinitz freeness sanity check (`2026/3096`)], [4,800 ideals], [`4,800/4,800` free across 12 toy primes (`12 x 400`)]),
    ),
  ),
  caption: [Consolidated verification evidence ledger distinguishing shipped binaries from archival research campaigns.],
) <tab:verification>

= Representative Quantitative Ledger of Rounds 7--9 Falsification

@tab:r79_ledger distinguishes serialized full-width `PK + CT` wires from per-key sizes, projected moduli encodings, and actual fixed-gauge attack inputs across Rounds 7--9.

#figure(
  placement: none,
  booktabs(
    columns: (1.28in, 0.96in, 1.48in, 1fr),
    align: (left, left, left, left),
    text-size: 7.2pt,
    header: ([Experiment (Round)], [Size & Encoding Type], [Tested / Claimed Property], [Measured Live Public Attack]),
    rows: (
      ([Ore 3-factor poly (R7B)], [96 + 32 B (wire)], [Formal deg $2^(378)$, non-commuting], [256 $FF_2$-basis queries recover `32/32` seeds]),
      ([Plane Cremona (R7B)], [224 + 65 B (wire)], [Birational quadratic over 256-bit $FF_p$], [16 pairs interpolate (`35/35`); 34-pair i.i.d. bound]),
      ([Spatial Cremona (R7B)], [192 + 96 B (wire)], [Quartic inverse in $PP^3$], [35 pairs recover `32/32` fresh seeds]),
      ([Formal group, $h=3,4$ (R8A)], [250 / 248 B (per law)], [Non-comm. $cal(O)_(D_(1\/h))$ endomorphisms], [Triangular Artin--Schreier (`72`--`266` s, up to aut.)]),
      ([Wild char-2 chain (R8A)], [238 + 32 B (7-step)], [1,024-step chain, $log_2 deg = 30","801$], [Backward search lists seed `6/6` (`489.6k` nodes, `684.3` preim.)]),
      ([Genus-3 / $FF_p$ (R8A)], [192 B (per key est.)], [Non-commutative $M_3 (QQ(sqrt(-p)))$], [Mass $h|L(-2,chi)|\/96$ (31 of 33 primes $equiv 3 mod 4$ in $[19, 347]$; not 163, 311); split walk $p\/20$]),
      ([Const.-hom. surgery (R8B)], [64 + 80 B (wire)], [Unknot Hopf chain, constant $H_1$], [Slam-dunk continued-fraction collapse (`131/131`)]),
      ([Filling sep. twists (R8B)], [137 + 238 B (wire)], [Pseudo-Anosov, trivial $H_1$ & $tau_1 = 0$], [1 intersection exposes marking + 256 shortenings (`11/11`)]),
      ([Fiber CA (R8B)], [192 + 48 B (wire)], [$3.66 times 10^(23)$ ambient lifts (wire 1)], [64-state DP (`45,056` edges; `35k`--`47k`/8 keys); SAT unique]),
      ([Disguised group (R8B)], [66 + 242 B (wire)], [No pivots, violates $C'(1\/6)$ (piece 24)], [2 cyclic reductions + `16,807`-map search (`64/64`)]),
      ([Mumford $g=2, 3$ (R9A)], [183--366 B (mod. est.); 366--854 B (input)], [Non-abelian Schottky $Gamma <= "PGL"_2 (QQ_p)$], [Fixed-gauge nodal tangents + $p$-adic Newton (`0.02`--`244` s)]),
      ([Yang--Baxter (R9A)], [160 B (5-site proj.)], [Commuting nonlinear transfer maps], [Toy Lax Jacobian DLP (`0.01`--`0.4` s); Shor at full size]),
      ([Crossing circuit (R9B)], [240 + 49 B (wire)], [$K_(128)$ minor, deg 255, `CaDiCaL` `UNKNOWN` (250k)], [24 alphabet matchings strip congruence (`60/60`)]),
      ([2D YB rectangle (R9B)], [43 + 136 B (wire)], [3,843 interior vertices over $FF_p$], [64 boundary probes (`76/76`) + matrix pencil (`4/4` keys)]),
      ([Diffraction grating (R9B)], [122 + 80 B (wire)], [$> 2^(594)$ compatible secret phase maps], [Rank-64 Chebyshev interp. (`76/76`, rank 63 unique `76/76`)]),
    ),
  ),
  caption: [Representative quantitative ledger of Rounds 7--9 live cryptanalytic breaks with explicit encoding types.],
) <tab:r79_ledger>
