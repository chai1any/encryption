#import "template.typ": *

= Breakthrough I: `RR-ILRPC` and the Ideal-Code Support-Minors Koszul Kernel <sec:rr>

Whereas provable Category 5 lattices in our search plateaued at `2.1`--`2.45` KB and Hamming-metric codes scale as $Theta(lambda^2)$ (`BIKE` @bike `10,276` B, `HQC` @hqc `21,658` B), rank-metric ideal codes scale as $Theta(lambda^(4\/3))$. We introduce *`RR-ILRPC`* (*Support-Rounded Ideal-LRPC*), an original non-lattice, non-isogeny KEM that breaks below $2$ KB at Category 5 (`1,765` B ephemeral, `2,189` B static-key CT-1) with sub-millisecond constant-time software execution.

== Algebraic Setting, Chart Supports, and Rounded Ideal-RSD

Let $n$ and $m$ be distinct primes, $FF = FF_(2^m)$, $K = FF_2 [X] \/ (P(X))$ for a fixed irreducible degree-$n$ polynomial $P in FF_2 [X]$, and $R = FF [X] \/ (P(X)) tilde.equiv K times.o_(FF_2) FF$. Let $r$ and $d$ denote the error and secret-key rank weights (for Category 5, $r = 8$ and $d = 9$, so $r d = 72$). In standard LRPC / ROLLO @lrpc2013 @rollo, a ciphertext $c = h dot e_2 + e_1 in R$ consumes all $n m$ bits because $e_1, e_2$ lie in an unconstrained $r$-dimensional subspace $E subset FF_(2^m)$.

#definition(name: "Chart Support and Canonical Chart Matrix")[
  Fix the standard $FF_2$-basis of $FF_(2^m) tilde.equiv FF_2^m$, partitioned into $r$ low bits and $m - r$ high bits. An $r$-dimensional $FF_2$-subspace $E subset FF_(2^m)$ is a *chart support* if its projection onto the low $r$ bits is bijective. Equivalently, $E$ is the graph $E_T = {(a, T a) : a in FF_2^r}$ of a unique binary *chart matrix* $T in FF_2^((m-r) times r)$, with canonical basis $g_k = e_k + sum_(i=0)^(m-r-1) T_(i,k) e_(r+i)$ ($0 <= k < r$).
]

There are exactly $2^(r(m-r))$ chart supports out of the Grassmannian $"Gr"(r, m)$, representing the exact fraction
$ frac(2^(r(m-r)), |"Gr"(r, m)|) = frac(product_(j=0)^(r-1) (1 - 2^(j - r)), product_(j=0)^(r-1) (1 - 2^(j - m))) approx product_(i=1)^r (1 - 2^(-i)) approx 0.2899 $
at $(m, r) = (83, 8)$—costing only $1.786$ bits of uniform support entropy. Given $w = h dot e_2 in R$, for each coordinate $j in {0, dots, n-1}$ let $a_j = "low"_r (w_j) in FF_2^r$ and choose $e_(1,j) = (a_j, T a_j) in E_T$. Then $c_j = w_j + e_(1,j)$ has identically zero low $r$ bits, so rounding is algebraically the quotient map with kernel $E_T$ applied to $h dot e_2$, shrinking ciphertexts by $n r$ bits:
$ |"PK"| = ceil(n m \/ 8) text(" B"), quad |"CT"| = ceil(n(m - r) \/ 8) text(" B"). $

*Hardness Assumption (Rounded Ideal-RSD & LRPC Indistinguishability).* Passive IND-CPA security rests on two assumptions: (i) public-key indistinguishability of $h = x^(-1) y in R$ (with $x, y in F^n$, $dim F = d$) from uniform in $R$ (structural key recovery requires finding the weight-$d$ ideal codeword $(x, y)$), and (ii) *Rounded Ideal-RSD*: given $(h, c)$ where $c = h dot e_2 + e_1$ has zero low $r$ bits and $e_1, e_2 in E_T^n$ for a uniform chart $T$, recovering $E_T$ is computationally hard. Section 4.4 tests whether support rounding reduces Support-Minors or Macaulay rank relative to standard Ideal-RSD.

== Plain-Chart Zero-Byte Fujisaki--Okamoto Construction

Because $T$ uniquely determines $E_T$, $T$ serves directly as the FO plaintext in a zero-byte-overhead Fujisaki--Okamoto wrapper @fo1999 @hhk2017 (Algorithm 1), using the exact `SHA3-256` and `SHAKE256` domain separators implemented in `rr-ilrpc/src/rr.c`.

#algorithm(
  "RR-ILRPC Constant-Time KEM (Plain-Chart Zero-Byte FO)",
  inputs: [Parameters $(n, m, r, d, P)$; secret key $(F, x, h, H_("pk"), z)$ for `Decaps`, where $H_("pk") = "SHA3-256"("pk")$],
  outputs: [Key pair $("pk", "sk")$, ciphertext $c$ ($ceil(n(m-r)\/8)$ B), shared key $K in {0,1}^(256)$],
)[
  *`KeyGen()`*:
  1. Sample uniform $d$-dimensional subspace $F = chevron.l f_0, dots, f_(d-1) chevron.r subset FF_(2^m)$ and $x, y in F^n$ with $x != 0$ and $dim_(FF_2) chevron.l x, y chevron.r = d$.
  2. Compute $h = x^(-1) y in R$ (norm-based ring inversion + Itoh--Tsujii field inversion); pack $"pk" = "Pack"_(n,m)(h)$ and compute $H_("pk") = "SHA3-256"("pk")$.
  3. Sample $z <- {0,1}^(256)$ and return $("pk", "sk" = (F, x, h, H_("pk"), z))$.

  *`Encaps(pk)`*:
  1. Unpack $h$; sample uniform chart matrix $T <- FF_2^((m-r) times r)$ (`81` B at $m = 89, r = 8$).
  2. Derive deterministic coins $"coins" = "SHAKE256"("RR5-ILRPC/v1/coins" || H_("pk") || T)$ and sample $e_2 in E_T^n$.
  3. Compute $w = h dot e_2 in R$; for each $j in [0, n)$, set $e_(1,j) = "ChartEval"(T, "low"_r (w_j)) in E_T$ and $c_j = "high"_(m-r) (w_j + e_(1,j))$.
  4. Pack $c = "Pack"_(n, m-r)(c_0, dots, c_(n-1))$. Compute $"cs" = "SHAKE256"("RR5-ILRPC/v1/chart-secret" || H_("pk") || T)$ and $K = "SHAKE256"("RR5-ILRPC/v1/key" || "cs" || c)$. Return $(c, K)$.

  *`Decaps(sk, c)`*:
  1. Unpack $c$ with zero low $r$ bits; record bit $"ok"_"pad"$ checking unused high padding bits are zero.
  2. Compute syndrome $s = x dot c = x dot e_1 + y dot e_2 in (E_T dot F)^n$ and its $FF_2$-span $S = chevron.l s_0, dots, s_(n-1) chevron.r_2$.
  3. Run branchless *Trace-Dual Closure* (@sec:rr.3) and always-on constant-time $delta = 1$ *Kernel-Search Repair* to recover candidate chart matrix $hat(T)$.
  4. Re-encode $hat(c) = "EncapsDet"(h, H_("pk"), hat(T))$; set $"ok" = "ok"_"pad" and "CTEq"(hat(c), c)$.
  5. Compute $K_"real"$ from $hat(T)$ and $K_"rej" = "SHAKE256"("RR5-ILRPC/v1/rej" || z || c)$; return $"CTSelect"("ok", K_"real", K_"rej")$.
]

== Trace-Dual Closure, Kernel-Search Repair, and Honest DFR Accounting <sec:rr.3>

Let $S = chevron.l s_0, dots, s_(n-1) chevron.r_2 subset.eq E dot F$, $b = dim_(FF_2)(E dot F) <= r d$, and $delta = b - dim S$ be the *syndrome defect*. Let $tau(u, v) = "Tr"_(FF_(2^m)\/FF_2)(u v)$ be the nondegenerate trace pairing on $FF_(2^m)$.

#proposition(name: "Trace-Dual Closure and Partial-Subspace Repair")[
  For *every* $FF_2$-subspace $S subset FF_(2^m)$ and $F = chevron.l f_0, dots, f_(d-1) chevron.r$, the LRPC intersection satisfies the exact dual identity
  $ inter.big_(i=0)^(d-1) f_i^(-1) S = (F dot S^perp)^perp. $
  1. *Zero-defect inclusion:* If $E dot F subset.eq S$ (i.e., $delta = 0$ in the syndrome setting $S subset.eq E dot F$), then $E subset.eq (F dot S^perp)^perp$ (with equality iff closure surplus is $0$).
  2. *Positive-defect repair:* When $delta >= 1$, for any $t$-dimensional subspace $T subset F$, $A_T = (T dot S^perp)^perp$ contains every $a in E$ such that $a dot T subset S$, and is generically junk-free whenever $t(m - dim S) > m$. Since every $a in E$ admits such a $T$ of dimension at least $d - delta$, structural junk-free coverage holds through $delta <= 4$ at $(m, d) = (89, 9)$ (requiring $t >= 5$ as $5(89 - 68) = 105 > 89$).
]
#proof[
  An element $a in FF_(2^m)$ lies in $inter.big_i f_i^(-1) S$ iff $tau(a f_i, u) = tau(a, f_i u) = 0$ for all $i$ and $u in S^perp$, i.e., iff $a in (F dot S^perp)^perp$. When $E dot F subset.eq S$, every $a in E$ satisfies $a f_i in S$, proving (1). Replacing $F$ by $T$ gives $a in A_T <=> a dot T subset S$; the linear map $v mapsto a dot v mod S$ from $F$ into $(E dot F) \/ S$ has kernel of dimension at least $d - delta$, proving (2).
]

*Always-On Constant-Time $delta = 1$ Repair (`src/repair.h`):* When $delta = 1$ ($dim S = r d - 1 = 71$, $dim S^perp = 18$), $S$ misses a single hyperplane of $E dot F$, inducing a rank-1 defect across the $d = 9$ blocks of $F dot S^perp$. Rather than branching on $dim S$, our constant-time solver `missing()` enumerates all $2^9 - 1 = 511$ nonzero linear combinations of the $d = 9$ basis elements of $F$, extracts the candidate missing dual vector per combination, and aggregates the unique rank-1 defect vector via a fixed-schedule branchless majority vote before eliminating it from $S^perp$ and running final dual closure. By contrast, a variable-time repair leaks whether a defect occurred (roughly $25$ bits of timing/oracle information per event on a static key).

*DFR Derivation, Campaign Provenance, and What Is and Is Not Proved:* Under the independent-column model of $n$ syndrome coordinates spanning a $b = r d = 72$-dimensional space, the probability of defect $delta >= k$ is approximated by the Gaussian-binomial tail
$ P[delta >= k] approx frac(2^(-k(n - r d + k)), product_(i=1)^k (1 - 2^(-i))). $
This formula has *major practical consequences* that must be stated transparently for every shipped profile:
1. *`RR-ILRPC-83-89` (`1,765` B) is strictly ephemeral-only:* At $n = 83$, the shipped constant-time decoder repairs only $delta <= 1$, giving modeled $P[delta >= 2] approx 2^(-2(83 - 72 + 2)) \/ 0.375 approx 2^(-24.6)$ (roughly $1$ failure per $25$ million exchanges). Direct testing of our unmodified shipped `rr83` binary across *$180,000,000$ fresh exchanges* measured exactly *$9$ implicit rejections of valid ciphertexts* ($2^(-24.25)$, matching `7.2` expected; an independent `8M`-sample rank histogram observed `3,971` single defects and `1` double defect). Because of this non-negligible DFR, `RR-ILRPC-83-89` carries *no* static-key IND-CCA claim and is designated exclusively for ephemeral key exchange.
2. *`RR-ILRPC-103-89` (`2,189` B) CT-1 static-key profile:* Raising $n$ to $103$ drops modeled $P[delta >= 2]$ to *$2^(-64.6)$* (and closure surplus $>= 1$ to $2^(-72)$). Note honestly that under a $2^(64)$-query limit, an event rate of $2^(-64.6)$ yields $approx 0.66$ expected failures ($approx 48\%$ probability of at least one event), and the standard Hofheinz--Hövelmanns--Kiltz (HHK) FO bound @hhk2017 contains a $q_G dot delta$ offline-hash term that becomes vacuous past $2^(64.6)$ offline queries. Thus `RR-ILRPC-103-89` is an *engineering static-key CT-FO profile*, not a formally proved Category 5 IND-CCA construction under HHK.
3. *`RR-ILRPC-97-89` (`2,063` B) variable-time $delta <= 4$ campaign (research prototype, not in shipped C library):* In our separate Round 5 research decoder (combining $delta <= 4$ kernel search, $2^8$ surplus-1 checks, and an exhaustive $43,435$-subspace backstop that also resolved `200/200` $delta = 5$ cases beyond the junk-free $delta <= 4$ bound), modeled $"DFR" = P[delta > 4] + P["surplus" >= 2] = 2^(-148.3) + 2^(-146.6) = 2^(-146.2)$. Sub-models matched observable rates: at `(79, 89)` across `2,000,000` trials, $delta = 1$ occurred `15,709` times (predicted `15,579`) and $delta = 2$ occurred `20` times (predicted `20.3`); at `(97, 83)` across `64,000,000` trials, surplus $>= 1$ occurred `3` times (predicted `3.8`). Across `68,800,000` natural fresh-key exchanges (`64M` at `(97,83)`, `4M` at `(97,89)`, `0.8M` across seven sets) and `426,200` forced-defect ciphertexts at `(97,89)` (`120k` each at $delta = 1,2,3$; `50k` at $delta = 4$; `200` at $delta = 5$; `16.2k` structured strata), zero failures occurred—with the caveat that extrapolating from $2^(-24)$ to $2^(-146)$ relies on the calibrated model and a formal QROM proof ruling out key-oblivious failing ciphertexts remains open.

== Cryptanalysis: The Ideal-Code Support-Minors Koszul Kernel <sec:rr.4>

During toy algebraic cryptanalysis of ideal-LRPC instances, MaxMinors @bbbgnrt2020 and Support Minors @bardet2020sm returned larger kernels than generic equation counts predict. Let $V = FF_2^(2n) tilde.equiv K^2$ be the ambient space of an ideal $[2n, n]$ code $G$ over $B = FF_(2^m)$. Because $G^perp$ is a 1-dimensional line over $K times.o_(FF_2) B$, every $K$-bilinear determinant 2-form $omega_gamma (psi, psi') = lambda(gamma dot det_K (psi, psi'))$ ($gamma in K$) vanishes on $G^perp$, placing the public subspace
$ S_j = omega_K and Lambda^(j - 2) (V) subset.eq Lambda^j (V) $
inside the MaxMinors kernel of every ideal $[2n, n]$ code (verified on `29,526/29,526` ideal matrices). Extending scalars to $K$ splits $V times.o K tilde.equiv plus.o.big_(i=1)^n K^2$, where killing all $omega_gamma$ kills the $Lambda^2 (K^2)$ factor on every coordinate block, immediately yielding the Hilbert series $(1 + 2 t)^n$ and proving $dim(Lambda^j (V) \/ S_j) = 2^j binom(n, j)$, i.e., $dim S_j = binom(2n, j) - 2^j binom(n, j)$ at $a = 0$.

#theorem(name: "Degree-(1,1) Support-Minors Rank-Transfer Identity")[
  For an ideal $[2n, n]$ code $G$ over $B = FF_(2^m)$ and target $y in.not G$, the full, unpunctured, raw affine degree-$(1, 1)$ Support-Minors matrix (binary Plücker unknowns $p_I$ and extension-field unknowns $x_j p_I$) satisfies
  $ "rank"_2 ("SM") = m [binom(2n, r + 1) - binom(n, r + 1)] + "rank"_2 ("MM"_(chevron.l G, y chevron.r)). $
  Hence any ideal-code MaxMinors rank loss transfers one-for-one to mixed Support Minors.
]
#proof[
  Pair unfolded equations with $(r + 1)$-forms over $B$ via trace. Product columns $x_j p_I$ are annihilated iff contraction by $G$ vanishes—precisely $Lambda^(r + 1) (G^perp)$ of $B$-dimension $binom(n, r + 1)$, yielding the first term $m[binom(2n, r + 1) - binom(n, r + 1)]$. Since $y in.not G$, contracting $Lambda^(r + 1) (G^perp)$ by $y$ maps surjectively onto $Lambda^r (chevron.l G, y chevron.r^perp)$, whose unfolded binary coordinates equal the pure MaxMinors row space $"MM"_(chevron.l G, y chevron.r)$. Verified on `36/36` toy matrices.
]

*Higher-Degree Sweep (`45,072` Matrices) and Exact Toy Break:* Across `45,072` Support-Minors matrices ($b = 1..3$, hybrid guesses $a = 0..5$, standard and rounded ciphertexts; `44,856` annihilated the true solution, `216` skipped for size, `0` failed), ideal systems at $a = 0$ exhibit a public kernel $kappa_b subset "Sym"^b times.o S_r$ plus $T$ public eigenline tangent vectors (at $r = 3$, $T = n max(0, 8 binom(n-1, 2) - m binom(n-2, 2))$). This yields a genuine toy-scale advantage: at $(r, n, m) = (3, 7, 13)$, $a = 0$, the generic $b = 1$ system has nullity `186` (unsolved; fill ratio $646 \/ 831 = 0.78$), whereas the ideal $b = 1$ system has nullity `302 = 301 + 1` ($kappa_1 = 301$ known public vectors plus the unique true solution; fill ratio $947 \/ 831 = 1.14 >= 1.0$), solving *one degree earlier* modulo $S_3$.

*Generic-Position Formula for $S'_j (a)$ — AND Explicit Counterexample to Universal Vanishing:* After $a$ hybrid column guesses defining a codimension-$a$ subspace $V' subset V$, let $S'_j (a) = S_j inter Lambda^j (V')$. Across `52/52` randomly sampled coordinate-guess cells ($n in {5, 7, 11, 13}$, $j = 3..7$, all $a$) and `16,230/16,230` sampled prime-$n$ matrices with $a >= r - 1$, $dim S'_j (a)$ matched the alternating formula
$ dim S'_j (a) = binom(2n - a, j) - 2^j binom(n, j) + sum_t (-1)^t binom(n, t) binom(n - 1 - t, j - 1 - t) binom(j + a - 1 - 2t, a - 1 - 2t), $
which vanishes for $a >= r - 1$. *Crucially, however, this formula is a generic-position empirical law—not a universal identity for arbitrary coordinate triples:*

#finding(name: "Counterexample to Universal Koszul Vanishing")[
  Take prime $n = 7$, field polynomial $P = X^7 + X + 1$, $r = 4$, and $a = r - 1 = 3$ linearly independent coordinate guesses in the $K^2$ basis. Here $dim S_4 = 441$. Guessing coordinates ${0, 1, 2}$ gives projection rank $441$ and $dim S'_4 (3) = 0$; yet guessing the equally independent triple ${0, 1, 5}$ gives projection rank $434$ and *$dim S'_4 (3) = 7 != 0$*.
]

Accordingly, we treat the closed form as an *unproved generic-position conjecture* supported by `52/52` sampled cells and `16,230` prime-$n$ sweeps (with rank laws measured only for $r <= 5$ and $b <= 9$, leaving higher-degree Macaulay syzygies and adversarial coordinate selection at $r = 8$ as explicit open problems). Under this modeled Koszul law (@fig:koszul), the fill ratio $(N_b + kappa_b) \/ (M_b - 1)$ at `(83,89)` and `(97,89)` over $a <= 6, b <= 9$ peaks at `0.7952` and `0.7942` (strictly $< 0.796 < 1.0$; even the trivial upper bound $kappa_b <= \#"monomials" dot dim S'$ peaks at `0.9547` and `0.9345` $< 1.0$).

#figure(
  image("figs/fig4_koszul_kernel.svg", width: 100%),
  caption: [Ideal-code Support-Minors Koszul kernel analysis and DFR calibration: (a) decay of $S'_r (a)$ as a percentage share of the MaxMinors kernel across hybrid guesses $a = 0..7$ (sampled generic-position vanishing at $a >= 7$; see @sec:rr.4 for the special-triple counterexample at $(7,4,3)$); (b) solving fill ratio $(N_b + kappa_b)/(M_b - 1)$ showing the toy `(3,7,13)` break (`1.14`) vs. sub-threshold margins (`< 0.796`, trivial cap `< 0.955`) at Category 5 `(83,89)` and `(97,89)`. Bottom bar summarizes `(97,89)` variable-time DFR calibration (`2^(-146.2)` modeled, `426,200` forced-defect ciphertexts).],
) <fig:koszul>

*Support-Rounding, MinRank 2.0, & Parameter Portfolio:* Across `14,952` paired standard vs. support-rounded Support-Minors matrices, `14,216` were rank-identical vs. `14,256/14,952` in an independent standard-ciphertext control; chart-linearized Macaulay systems matched on `283/290` pairs (control `287/290`), with one toy bidegree $(4, 3)$ at $(5, 7, 2)$ showing an `80`-rank drop without changing the solving degree. Screening 6 Category 5 sets across 4 MinRank 2.0 embeddings (`24` cases, @minrank2026) alongside AGHT @aght2018, GRS, MaxMinors @bbbgnrt2020, Support Minors @bardet2020sm, subsupport guessing @subsupport2025, and refined Ourivski--Johansson @ojrefined2026 under modeled classical $omega = 2$ bit-operation costs (note: dedicated quantum rank-decoding cost modeling remains future work, and margins of `+10` to `+11` bits on `(79,83)` and `(83,89)` are tight) gives @tab:rr_params.

#figure(
  booktabs(
    columns: (1.58in, 0.78in, 0.42in, 0.42in, 0.48in, 0.50in, 0.72in, 1fr),
    align: (left, center, right, right, right, right, right, left),
    text-size: 7.4pt,
    header: ([Profile], [$(n, m, r, d)$], [PK], [CT], [Wire], [$Delta$], [Attack ($log_2$)], [DFR / Decoder]),
    rows: (
      ([Cat 1 Ephemeral], [(67, 71, 7, 8)], [595], [536], [1,131], [$-27.9\%$], [180.6 (+37.6)], [Ephemeral]),
      ([Cat 3 Ephemeral], [(83, 79, 8, 8)], [820], [737], [1,557], [$-31.5\%$], [218.7 (+11.7)], [Ephemeral]),
      ([Cat 3 Static CT-1], [(97, 83, 8, 8)], [1,007], [910], [1,917], [$-15.6\%$], [229.6 (+22.6)], [CT $delta<=1$]),
      ([Cat 5 Min Ephemeral], [(79, 83, 8, 9)], [820], [741], [1,561], [$-50.2\%$], [282.4 (+10.4)], [Ephemeral]),
      ([*`RR-ILRPC-83-89`*], [(83, 89, 8, 9)], [924], [841], [*1,765*], [*-43.7%*], [*283.1 (+11.1)*], [CT-FO, DFR $approx 2^(-24.25)$]),
      ([`RR-ILRPC-97-89`], [(97, 89, 8, 9)], [1,080], [983], [2,063], [$-34.2\%$], [297.2 (+25.2)], [VT $delta<=4$, $2^(-146.2)$]),
      ([*`RR-ILRPC-103-89`*], [(103, 89, 8, 9)], [1,146], [1,043], [*2,189*], [*-30.2%*], [*297.3 (+25.3)*], [CT-FO, $P[delta>=2]=2^(-64.6)$]),
    ),
  ),
  caption: [`RR-ILRPC` parameter portfolio vs. ML-KEM-512 (`1,568` B), ML-KEM-768 (`2,272` B), and ML-KEM-1024 (`3,136` B). Modeled classical $omega = 2$ bit-operation costs (exact: `283.05` for `83-89`, `297.15` for `97-89`, `297.32` for `103-89`; note `297.27` in earlier drafts belonged to $n = 101$).],
) <tab:rr_params>

== Constant-Time VPCLMULQDQ Implementation, `dudect`, and Live TCP Handshakes

Our standalone C library (`librr_ilrpc.a`) compiles both `RR-ILRPC-83-89` (`1,765` B) and `RR-ILRPC-103-89` (`2,189` B) using VPCLMULQDQ polynomial arithmetic (earlier $n = 83, m = 89$ microbenchmarks on CPU 49 measured `3.49` µs ring product and `45.19` µs norm inversion), Itoh--Tsujii field inversion, branchless $FF_2$ and $FF_(2^(89))$ RREF, always-on constant-time $delta = 1$ repair, Plain-chart FO, and `OPENSSL_cleanse` zeroization.

On pinned AMD EPYC 9B45 CPU 39 (historical 5-run medians of 500 trials/run), full local CT-FO exchanges run in `237.3` µs (`73.5 / 10.8 / 152.9` µs) for `RR-ILRPC-83-89` and `281.7` µs (`109.7 / 13.5 / 158.2` µs) for `RR-ILRPC-103-89`. Over 200 live loopback TCP (`127.0.0.1`) + AES-256-GCM handshakes (including socket setup, 45-byte encrypted payload, 16-byte tag, and 2-byte ACK; `1,828` vs. `3,199` application bytes = `-42.86%`), our publication run measured `320.3` µs (`83-89`) and `325.8` µs (`103-89`) versus `251.1` µs for OpenSSL 3.5.9 `ML-KEM-1024` (`+69.2` µs / `+27.6%` for `83-89`; an independent unpinned `make test` run on the same host measured `275.1`, `320.7`, and `191.7` µs respectively).

*Side-Channel Audit Scope:* Default `make test` runs `2,000` fresh + `200` forced $delta = 1$ + `200` invalid checks per profile (extended validation ran `10,000 / 1,000 / 1,000`, and `make san` passes ASan+UBSan with zero errors). Running `dudect` @dudect2017 across four two-class comparisons (`100,000` total measurements per comparison $times$ 4 classes $times$ 2 profiles $= 800,000$ measurements on full `Decaps`, cycling a 64-input pool per class) gave maximum crop Welch $|t| <= 3.32$ (@fig:rr_bench). We note two audit caveats honestly: (i) $|t| = 3.32$ occurs on the forced-$delta = 1$ repair class of `103-89` (which uses a structurally fixed key fixture; larger $10^7$-sample campaigns harvesting natural $delta = 1$ events are warranted before production), and (ii) our `494,738`-instruction identical trace check was collected on an earlier $n = 83$ main-path binary prior to integrating repair and FO, not on both final binaries.

#figure(
  image("figs/fig5_rr_ilrpc_bench.svg", width: 100%),
  caption: [`RR-ILRPC` constant-time performance and `dudect` audit on AMD EPYC 9B45: (a) pinned CPU 39 component/exchange latencies and live loopback TCP+AES-256-GCM RTT vs. OpenSSL 3.5.9 `ML-KEM-1024` (native OpenSSL Decaps is `48.2` µs; see @fig:landscape); (b) `800,000`-measurement `dudect` max-crop Welch $|t|$-statistics across four adversarial classes.],
) <fig:rr_bench>
