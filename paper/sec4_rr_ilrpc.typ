#import "template.typ": *

= Breakthrough I: `RR-ILRPC` v2 and the Ideal-Code Support-Minors Koszul Kernel <sec:rr>

Whereas provable Category 5 lattices in our search plateaued at `2.1`--`2.45` KB and Hamming-metric codes scale as $Theta(lambda^2)$ (`BIKE` @bike `10,276` B, `HQC` @hqc `21,658` B), rank-metric ideal codes scale as $Theta(lambda^(4\/3))$. We introduce *`RR-ILRPC`* (*Support-Rounded Ideal-LRPC*), an original non-lattice, non-isogeny KEM, and ship it in two hardened v2 profiles (@tab:rr_v2): the static-key candidate *`RR-ILRPC-103-97`* (`1,249 + 1,146 = 2,395` B, $-23.6\%$ vs. `ML-KEM-1024`, `270.9` µs constant-time Decaps) and the ephemeral profile *`RR-ILRPC-97-89`* (`1,080 + 983 = 2,063` B, $-34.2\%$, `98.6` µs).

#remark(name: "Why v1 was retired")[
  Our v1 library shipped `RR-ILRPC-83-89` (`1,765` B) and `RR-ILRPC-103-89` (`2,189` B) with a depth-1 constant-time repair. Three findings retired both. (i) `83-89` had a *measured* DFR of $9 \/ 180","000","000 approx 2^(-24.25)$ and was ephemeral-only. (ii) `103-89` reached only a modeled $P[delta >= 2] = 2^(-64.6)$, which makes the Hofheinz--Hövelmanns--Kiltz $q dot delta$ term @hhk2017 vacuous beyond $2^(64.6)$ offline queries. (iii) Our post-program audit (Sprint 10A) found a structural choke point in the v1 wrapper. It derived a *32-byte intermediate* chart secret before the final 32-byte key. For a fixed ciphertext the final KDF is then a map $F_c : {0,1}^(256) -> {0,1}^(256)$. In the random-oracle model a uniform challenge key falls outside its image with probability $(1 - 2^(-256))^(2^(256)) approx e^(-1)$. Image membership therefore gives a constant-advantage IND distinguisher with at most $2^(256)$ KDF evaluations. At `1,146`-byte ciphertexts the KDF input is `16 + 32 + 1,146 = 1,194` B, which SHAKE256 absorbs in nine 136-byte blocks. Each evaluation fits in fewer than $2^(21)$ Boolean gates, so the attack costs fewer than $2^(277)$ gates (fewer than $2^(279)$ across the whole wire search), independent of rank decoding. *No choice of $(n, m, r, d)$ could restore the targeted $2^(297)$ end-to-end margin under that wrapper.* v2 removes the intermediate compression (@sec:rr.2), raises the repair depth to 3 and 2, and moves both profiles to $m in {97, 89}$.
]

== Algebraic Setting, Chart Supports, and Rounded Ideal-RSD

Let $n$ and $m$ be distinct primes, $FF = FF_(2^m)$, $K = FF_2 [X] \/ (P(X))$ for a fixed irreducible degree-$n$ polynomial $P in FF_2 [X]$, and $R = FF [X] \/ (P(X)) tilde.equiv K times.o_(FF_2) FF$. Let $r$ and $d$ denote the error and secret-key rank weights (for Category 5, $r = 8$ and $d = 9$, so $r d = 72$). In standard LRPC / ROLLO @lrpc2013 @rollo, a ciphertext $c = h dot e_2 + e_1 in R$ consumes all $n m$ bits because $e_1, e_2$ lie in an unconstrained $r$-dimensional subspace $E subset FF_(2^m)$.

#definition(name: "Chart Support and Canonical Chart Matrix")[
  Fix the standard $FF_2$-basis of $FF_(2^m) tilde.equiv FF_2^m$, partitioned into $r$ low bits and $m - r$ high bits. An $r$-dimensional $FF_2$-subspace $E subset FF_(2^m)$ is a *chart support* if its projection onto the low $r$ bits is bijective. Equivalently, $E$ is the graph $E_T = {(a, T a) : a in FF_2^r}$ of a unique binary *chart matrix* $T in FF_2^((m-r) times r)$, with canonical basis $g_k = e_k + sum_(i=0)^(m-r-1) T_(i,k) e_(r+i)$ ($0 <= k < r$).
]

There are exactly $2^(r(m-r))$ chart supports out of the Grassmannian $"Gr"(r, m)$, representing the exact fraction
$ frac(2^(r(m-r)), |"Gr"(r, m)|) = frac(product_(j=0)^(r-1) (1 - 2^(j - r)), product_(j=0)^(r-1) (1 - 2^(j - m))) approx product_(i=1)^r (1 - 2^(-i)) approx 0.2899 $
at $(m, r) = (97, 8)$, costing only $1.786$ bits of uniform support entropy. Given $w = h dot e_2 in R$, for each coordinate $j in {0, dots, n-1}$ let $a_j = "low"_r (w_j) in FF_2^r$ and choose $e_(1,j) = (a_j, T a_j) in E_T$. Then $c_j = w_j + e_(1,j)$ has identically zero low $r$ bits, so rounding is algebraically the quotient map with kernel $E_T$ applied to $h dot e_2$, shrinking ciphertexts by $n r$ bits:
$ |"PK"| = ceil(n m \/ 8) text(" B"), quad |"CT"| = ceil(n(m - r) \/ 8) text(" B"). $

*Hardness Assumption (Rounded Ideal-RSD & LRPC Indistinguishability).* Passive IND-CPA security rests on two assumptions: (i) public-key indistinguishability of $h = x^(-1) y in R$ (with $x, y in F^n$, $dim F = d$) from uniform in $R$ (structural key recovery requires finding the weight-$d$ ideal codeword $(x, y)$), and (ii) *Rounded Ideal-RSD*: given $(h, c)$ where $c = h dot e_2 + e_1$ has zero low $r$ bits and $e_1, e_2 in E_T^n$ for a uniform chart $T$, recovering $E_T$ is computationally hard. @sec:rr.4 tests whether support rounding or special coordinate choices reduce Support-Minors or Macaulay rank relative to standard Ideal-RSD.

#figure(
  placement: top,
  booktabs(
    columns: (1.02in, 0.78in, 0.36in, 0.36in, 0.40in, 0.46in, 0.42in, 0.40in, 0.62in, 1fr),
    align: (left, center, right, right, right, right, right, left, right, right),
    text-size: 7.2pt,
    header: ([Profile], [$(n, m, r, d)$], [PK], [CT], [Wire], [$Delta$], [$|t_b|$], [Repair], [Model DFR], [RD est. (bits)]),
    rows: (
      ([*`RR-ILRPC-103-97`*], [(103, 97, 8, 9)], [1,249], [1,146], [*2,395*], [$-23.6\%$], [712 b], [CT-3], [$<= 2^(-135.73)$], [312.47]),
      ([*`RR-ILRPC-97-89`*], [(97, 89, 8, 9)], [1,080], [983], [*2,063*], [$-34.2\%$], [648 b], [CT-2], [$<= 2^(-71.99)$], [297.15]),
    ),
  ),
  caption: [Shipped `RR-ILRPC` v2 profiles: `103-97` is the static-key candidate and `97-89` the ephemeral profile. $|t_b|$ is the chart-secret length $(m - r) r$. Model DFR is the exact two-event union bound at the shipped repair depth, rounded outward (exact $log_2$ values $-135.733$ and $-71.9989$), assuming full product rank and perfect repair to that depth (@sec:rr.3). RD est. is the minimum classical message-attack estimate over the portfolio of @tab:rr_classical (Generic SM+, $omega = 2$); it is a per-algorithm estimate, not a lower bound.],
) <tab:rr_v2>

*Moduli.* The field and ring moduli are $z^(97) + z^6 + 1$ and $X^(103) + X^9 + 1$ for `103-97`, and $z^(89) + z^(38) + 1$ and $X^(97) + X^6 + 1$ for `97-89`. All four are irreducible over $FF_2$, as confirmed by both `sympy` and an independent Rabin test. Since $gcd(103, 97) = gcd(97, 89) = 1$, each ring modulus stays irreducible over its coefficient field, so $R$ is a field extension of $FF$ in both profiles.

== v2 Direct-KDF Fujisaki--Okamoto Construction <sec:rr.2>

Because $T$ uniquely determines $E_T$, the full chart matrix serves directly as the FO plaintext in a zero-byte-overhead Fujisaki--Okamoto wrapper @fo1999 @hhk2017 (Algorithm 1). Write $t_b$ for its serialization ($712$ bits $= 89$ B at $m = 97$; $648$ bits $= 81$ B at $m = 89$). Every hash except the public-key digest $H_("pk") = "SHA3-256"("pk")$ is SHAKE256 over a profile label $ell$ (`"RR-ILRPC-103-97/v2/"` or `"RR-ILRPC-97-89/v2/"`), then a purpose tag, then fixed-length inputs. The shared key is derived *directly from the full chart secret $t_b$ and ciphertext*, with no 32-byte intermediate. The implicit-rejection secret $z$ is 512 bits.

#algorithm(
  "RR-ILRPC v2 Constant-Time KEM (Plain-Chart FO, Direct KDF)",
  inputs: [Parameters $(n, m, r, d, P)$, label $ell$; secret key $(F, x, h, H_("pk"), z)$ for `Decaps`, where $H_("pk") = "SHA3-256"("pk")$],
  outputs: [Key pair $("pk", "sk")$, ciphertext $c$ ($ceil(n(m-r)\/8)$ B), shared key $K in {0,1}^(256)$],
)[
  *`KeyGen()`*:
  1. Expand a 64-byte structure seed with $"SHAKE256"(ell || "keygen" || dots)$ into a $d$-dimensional subspace $F = chevron.l f_0, dots, f_(d-1) chevron.r subset FF_(2^m)$ and $x, y in F^n$ with $x$ invertible and $dim_(FF_2) chevron.l x, y chevron.r = d$.
  2. Compute $h = x^(-1) y in R$; pack $"pk" = "Pack"_(n,m)(h)$ and compute $H_("pk") = "SHA3-256"("pk")$.
  3. Sample $z <- {0,1}^(512)$ (a key-generation seed is 128 B in total) and return $("pk", "sk" = (F, x, h, H_("pk"), z))$.

  *`Encaps(pk)`*:
  1. Unpack $h$, returning $-1$ on a non-canonical encoding; sample a uniform chart matrix $T <- FF_2^((m-r) times r)$ and serialize it as $t_b$.
  2. Derive $"coins" = "SHAKE256"(ell || "coins" || H_("pk") || t_b)$ and sample $e_2 in E_T^n$.
  3. Compute $w = h dot e_2 in R$; for each $j in [0, n)$, set $e_(1,j) = "ChartEval"(T, "low"_r (w_j)) in E_T$ and $c_j = "high"_(m-r) (w_j + e_(1,j))$.
  4. Pack $c = "Pack"_(n, m-r)(c_0, dots, c_(n-1))$ and return $(c, K)$ with $K = "SHAKE256"(ell || "key" || H_("pk") || t_b || c)$.

  *`Decaps(sk, c)`*:
  1. Unpack $c$ with zero low $r$ bits; record bit $"ok"_"pad"$ checking that unused high padding bits are zero.
  2. Compute syndrome $s = x dot c = x dot e_1 + y dot e_2 in (E_T dot F)^n$, its $FF_2$-span $S$, and a padded basis $y_0, dots, y_(n_y - 1)$ of $S^perp$.
  3. Run the always-on, fixed-schedule *rank-one peeling repair* (CT-3 or CT-2, @sec:rr.3), then *Trace-Dual Closure* to recover $hat(E)$ and the candidate $hat(t)_b$.
  4. Re-encode $hat(c) = "EncapsDet"(h, H_("pk"), hat(t)_b)$; set $"ok" = "ok"_"pad" and "CTEq"(hat(c), c)$.
  5. Compute $K_"real" = "SHAKE256"(ell || "key" || H_("pk") || hat(t)_b || c)$ and $K_"rej" = "SHAKE256"(ell || "rej" || z || c)$; return $"CTSelect"("ok", K_"real", K_"rej")$.
]

The v2 key derivation removes the $2^(256)$-image argument of the v1 remark: the final KDF input now carries the full $712$- or $648$-bit chart secret. A 256-bit *output* alone does not support the same distinguisher. Removing the compression changes the KEM, however, and *a fresh static-key IND-CCA reduction for the v2 wrapper (in particular in the QROM) has not been written*; we claim none.

== Trace-Dual Closure, Rank-One Peeling Repair, and Honest DFR Accounting <sec:rr.3>

Let $S = chevron.l s_0, dots, s_(n-1) chevron.r_2 subset.eq E dot F$. We keep four events apart. (a) *Product rank loss*: $b = dim_(FF_2)(E dot F) < r d = 72$. (b) The *syndrome defect* $delta = b - dim S$, i.e. rank loss of the syndrome relative to the product. (c) *Closure surplus*: $(F dot S^perp)^perp supset.neq E$ at $delta = 0$. (d) *Repair failure*: the peeling stage does not return $E$ although $delta$ is within its depth. Let $tau(u, v) = "Tr"_(FF_(2^m)\/FF_2)(u v)$ be the nondegenerate trace pairing on $FF_(2^m)$. The C code instead uses the coefficient functional $lambda(u) = "coef"_(m-1)(u)$; the two differ (at $(1, 1)$, $"Tr"(1) = 1$ for odd $m$, while the top coefficient of $1$ is $0$). By nondegeneracy $lambda(u) = "Tr"(theta u)$ for a unique $theta != 0$, so $lambda$-orthogonal complements are $theta^(-1)$-scalings of $tau$-complements. The scale cancels in the double closure $(F dot S^perp)^perp$, and every statement below holds verbatim for $lambda$.

#proposition(name: "Trace-Dual Closure and Partial-Subspace Capture")[
  For *every* $FF_2$-subspace $S subset FF_(2^m)$ and $F = chevron.l f_0, dots, f_(d-1) chevron.r$, the LRPC intersection satisfies the exact dual identity
  $ inter.big_(i=0)^(d-1) f_i^(-1) S = (F dot S^perp)^perp. $
  1. *Zero-defect inclusion:* If $E dot F subset.eq S$ (i.e., $delta = 0$ in the syndrome setting $S subset.eq E dot F$), then $E subset.eq (F dot S^perp)^perp$ (with equality iff the closure surplus $dim (F dot S^perp)^perp - dim E$ is $0$; inclusion alone does not give equality).
  2. *Positive-defect capture:* For any subspace $T subset F$, $A_T = (T dot S^perp)^perp$ contains every $a in E$ with $a dot T subset S$, and every $a in E$ admits such a $T$ of dimension at least $d - delta$.
]
#proof[
  An element $a in FF_(2^m)$ lies in $inter.big_i f_i^(-1) S$ iff $tau(a f_i, u) = tau(a, f_i u) = 0$ for all $i$ and $u in S^perp$, i.e., iff $a in (F dot S^perp)^perp$. When $E dot F subset.eq S$, every $a in E$ satisfies $a f_i in S$, proving (1). Replacing $F$ by $T$ gives $a in A_T <=> a dot T subset S$; the linear map $v mapsto a dot v mod S$ from $F$ into $(E dot F) \/ S$ has kernel of dimension at least $d - delta$, proving (2).
]

Capture (2) is *not* a junk-free guarantee. Sprint 10A built explicit full-product fixtures in the actual coefficient field with independent product dimension 72 and closure exactly $E$, in which a four-plane $T$ nevertheless gives $dim A_T = 39$ at defect two (and $38$ at defect three). Both contain a field element outside $E$. The v1 claim that $A_T$ is junk-free "whenever $t(m - dim S) > m$" is therefore withdrawn as a deterministic statement. The v2 decoder does not rely on it.

*Geometric covering, and why we did not ship it.* All four-planes inside a fixed $(4 + k)$-space of $F$ meet every codimension-$<= k$ kernel in dimension at least four. This gives 651 planes for $k = 2$ and $11","811$ for $k = 3$. Sprint 10A implemented the complete $11","811$-plane schedule at $(103, 97)$. It decoded `30,000/30,000` planted ciphertexts (`10,000` at each of $delta = 1, 2, 3$), but every input pays $11","811$ private kernel solves with 56 padded columns. The full-decapsulation medians were `51.83`--`52.58` ms across the three strata. A shortened `1,085`-solve schedule ran in `4.85` ms but lacks a coverage proof. The exact minimum covering sizes remain open ($281 <= L_2 <= 346$, $5","325 <= L_3 <= 6","379$).

*The rank-one peeling decoder (`src/repair_peel.h`).* Let $y_0, dots, y_(n_y - 1)$ span $S^perp$, let $G = (F E)^perp$ (dimension $m - b$), and let $U = "Ann"(G)$ be the bad functionals. Then $n_y - (m - 72) = delta + (72 - b)$, which equals $delta = dim U$ only under full product rank $b = 72$. The decoder's residual counter uses the fixed offset $m - 72$, so it assumes full product rank. For a set $T$ of $t$ rows of the secret basis $F$, define $L_T (a) = (lambda(a f_l y_j))_(l, j)$. Every $a in E$ gives rows in $U$, so a rank-one $L_T (a) = w times.o u$ exposes a bad functional $u$. *That such hits exist is only partly proved.* For a fixed nonzero $u in U$, requiring all $t$ rows to lie on the line $chevron.l u chevron.r$ imposes up to $t(delta - 1)$ linear conditions on the eight unknowns of $a in E$. At $t = 7$, $delta = 2$ (and trivially at $delta = 1$), rank-nullity ($8 > 7$) guarantees a nonzero solution. That solution may still give the zero matrix rather than a rank-one one. At $t = 5$, $delta = 3$ there are up to ten conditions, so rank-nullity proves nothing. Coverage there, and the vote below, are heuristic. The ground-truth diagnostics confirm them empirically (`0/500,000` wrong peels), but a worst-case repair proof remains open. One *scan* runs three steps at fixed addresses:
1. It finds all linear dependencies among the $t dot Y$ products $f_l y_j$ by branch-free tagged AVX-512 elimination.
2. It transposes them.
3. For every nonzero $w in FF_2^t$ (eight per AVX-512 block), it extracts one kernel vector $u$, i.e. one candidate per $w$.

Each stage feeds every candidate into a *constant-time bounded 16-slot plurality vote*, held in two AVX-512 registers with identical work per candidate. The first 16 distinct nonzero candidates each claim a slot and later new values are dropped. A repeat increments its slot. The slot with the highest count wins, and ties go to the first seen. The stage peels the winner ($S^perp <- ker u$, pivot at the lowest set bit of $u$). The peel is masked by the residual counter $n_y - (m - 72) - "peels so far"$ and, in `103-97` stage 1, by the gate $n_y = 28$. After $delta$ correct peels, $E subset.eq (F dot G)^perp$, with equality exactly when the closure surplus is zero, and the decoder reads $E$ off this closure. Every loop bound, memory address, and branch is independent of secret data.

#figure(
  placement: auto,
  booktabs(
    columns: (0.62in, 2.45in, 1fr),
    align: (left, left, left),
    text-size: 7.4pt,
    header: ([Stage], [`RR-ILRPC-103-97` ($Y = 28$ dual slots)], [`RR-ILRPC-97-89` ($Y = 19$)]),
    rows: (
      ([1], [12 five-row subsets of $F$ (applied only when $n_y = 28$, i.e. $delta = 3$)], [—]),
      ([2], [$T_A = F_(0..6)$, $T_B = F_(2..8)$ ($t = 7$) plus 2 five-row subsets], [$T_A$, $T_B$, $F_({0,1,4..8})$, $F_({0..3,6..8})$ ($t = 7$)]),
      ([3], [$T_A$ ($t = 7$) on the updated products], [$T_A$ ($t = 7$) on the updated products]),
    ),
  ),
  caption: [Fixed peeling schedules. The `103-97` table holds 18 five-row subsets with pairwise overlap $<= 3$. The schedule uses 14 of them (indices 0--11 in stage 1 and 14--15 in stage 2), so no four-row kernel repeats across scans. Zero dual slots ($j >= n_y$) and peeled columns contribute unit dependencies that force $u_j = 0$; hits on inactive columns are additionally discarded by mask.],
) <tab:peel>

*Why a vote, and why this schedule.* Spurious rank-one hits are real at $t = 5$, $m = 97$. Four-row kernels times the 25-dimensional $G$ give 100 products, which need not span the 89-dimensional $E^perp$. A first CT-3 build that peeled the span of all hits failed in `16/3,000` $delta = 3$ trials, every failure from an isolated candidate outside $U$. True bad functionals recur across many $w$ and subsets, whereas spurious ones were observed as singletons, so a plurality vote separated them in every diagnostic trial. A narrower schedule failed in `5/100,000` $delta = 3$ trials. The diagnostics recorded 4 complete stage-2 misses (since $T_A$ and $T_B$ overlap in 5 rows, their misses correlate), 1 stage-1 miss and 1 stage-1 false vote. These are 6 events in 5 failed trials, so the categories are not disjoint: at least one trial showed two of them. The widened schedule of @tab:peel gave `0/300,000` failures at `270.9` µs, about *$190 times$ faster* than the 52 ms complete geometric covering. The peeling scans read the defect off linear dependencies directly, so their number is fixed and small, independent of the covering size. For `97-89`, CT-2 decapsulates in `98.5`--`100.1` µs versus `157.6`--`158.0` µs for a CT-1 build (7 alternating runs), and passes `110,000/110,000` planted $delta = 2$ trials. A CT-1 build rejected `1,000/1,000` separately planted $delta = 2$ trials (a different, smaller sample). CT-2 is therefore shipped.

*Exact DFR model.* Following Sprint 10B, we take an iid binary $B times n$ matrix with $B = r d$. The exact tail $P[delta > k]$ sums the rank counts $T_s$ for $s <= B - k - 1$, which obey $T_0 = 1$, $T_(s+1) = T_s (2^n - 2^s)(2^B - 2^s) \/ (2^s (2^(s+1) - 1))$, over the denominator $2^(n B)$. For the closure surplus (c) we use a separately labeled *surrogate*. With $V = m - r$ and $U = r d - r$, Möbius inversion over the binary subspace lattice gives the exact probability $p_S$ that $d$ independent uniform $U$-spaces (here 64-spaces) of $FF_2^V$ (dimension $m - 8$) intersect nontrivially:
$ p_S = sum_(i=1)^(U) (-1)^(i+1) 2^(i(i-1)\/2) frac(binom(U, i)_2^d, binom(V, i)_2^(d-1)). $
This models excess intersection after quotienting out $E$ in the full-product case. The actual scaled spaces $f_i^(-1) S$ share $F$ and $E$ and are not independent, so $p_S$ is a model quantity and not a derived probability. All values in @tab:dfr are exact rationals. The shipped *model* bound is the union $P[delta > "depth"] + p_S$, which needs no assumption on the joint law of those two events. It does not count product rank loss (a), which the iid model assumes away by taking $b = r d$, or repair failure (d). Neither of those events has a separate published bound.

#figure(
  placement: auto,
  booktabs(
    columns: (0.72in, 0.62in, 0.62in, 0.66in, 0.62in, 0.62in, 1fr),
    align: (left, right, right, right, right, right, right),
    text-size: 7.4pt,
    header: ([Profile], [$P(delta = 1)$], [$P(delta = 2)$], [$P(delta = 3)$], [$P(delta >= 4)$], [$p_S$], [Union at shipped depth]),
    rows: (
      ([`103-97`], [$2^(-31.00)$], [$2^(-64.58)$], [$2^(-100.39)$], [$2^(-138.30)$], [$2^(-136.00)$], [*$2^(-135.733)$* (depth 3)]),
      ([`97-89`], [$2^(-25.00)$], [$2^(-52.58)$], [$2^(-82.39)$], [$2^(-114.30)$], [$2^(-72.00)$], [*$2^(-71.999)$* (depth 2); CT-1 would be $2^(-52.585)$]),
    ),
  ),
  caption: [Exact modeled syndrome-defect probabilities and the closure-surplus surrogate $p_S$. These figures assume *full product rank and perfect repair up to the shipped depth*. The `97-89` union is $2^(-71.9989) approx 1.0007 dot 2^(-72)$, so the strict bound is $<= 2^(-71.99)$.],
) <tab:dfr>

*What is and is not established.* The modeled DFRs assume full product rank and successful repair for every defect up to its depth. That success is *measured, not proved*. We report two measurement-only 95% Clopper--Pearson bounds (one-sided, $1 - 0.05^(1\/N)$, zero failures), each holding separately and not simultaneously. (i) *Natural:* `0/1,000,000` unconditioned exchanges per profile bound the natural failure rate below $3.00 times 10^(-6)$ per profile. (ii) *Planted:* `0/110,000` trials per stratum (`10,000` campaign plus `100,000` diagnostic) bound each stratum's failure rate, under the planted sampling law, below $2.73 times 10^(-5)$. That law fixes a key, imposes $delta$ random linear constraints on the coins, samples a solution, and filters on syndrome rank. We have not established that it equals the natural law conditioned on $delta$. Nothing stronger follows from the measurements alone. As an *illustrative model-weighted contribution*, not a bound, multiplying the planted $delta = 1$ interval by the *modeled* factor $P(delta = 1) = 2^(-31)$ gives about $2^(-31) dot 2.73 times 10^(-5) approx 2^(-46)$ for `103-97`. That figure uses the iid-model factor $2^(-31)$, which is not measured, assumes the planted law matches the natural conditional law, and covers one stratum only. An overall bound would also need the other strata and events (a)--(d). The higher strata have no deterministic repair guarantee (see the peeling decoder above), and the vote's success there is heuristic. Natural defects ($P(delta = 1) = 2^(-31)$ at `103-97`) are unobservable at practical sample sizes, so planted trials use a programmable coin oracle compiled only into test binaries. Under the model, `103-97` clears $2^(-128)$ and removes the v1 HHK vacuity. We nonetheless call it a static-key *candidate*: a static-key IND-CCA argument in the QROM that accounts for adversarially searched failing ciphertexts remains open, and Sprint 10A approved none of its screened points for static-key deployment.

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

*From a generic law to a worst-case theorem.* After deleting a coordinate set $A$ ($|A| = a$), let $S'_j (A) = S_j inter Lambda^j (V')$ be the surviving public kernel. Round 5 matched a generic-position alternating formula for $dim S'_j (a)$ on `52/52` sampled cells and `16,230/16,230` prime-$n$ matrices. It also found an explicit counterexample to universal vanishing:

#finding(name: "Counterexample to Universal Koszul Vanishing")[
  Take prime $n = 7$, field polynomial $P = X^7 + X + 1$, $r = 4$, and $a = r - 1 = 3$ linearly independent coordinate guesses in the $K^2$ basis. Here $dim S_4 = 441$. Guessing coordinates ${0, 1, 2}$ gives projection rank $441$ and $dim S'_4 (3) = 0$; yet guessing the equally independent triple ${0, 1, 5}$ gives projection rank $434$ and *$dim S'_4 (3) = 7 != 0$*.
]

Since a sampled law cannot bound an adversary who *chooses* coordinates, Sprint 10A replaced it with exact worst-case certificates.

#theorem(name: "Exact Coordinate Shortening in Split Form")[
  After scalar extension to a splitting field write $V = plus.o.big_i chevron.l x_i, y_i chevron.r$. Then $S = (x_i and y_i : 0 <= i < n)$, because the coefficient functional $lambda = "coef"_0$ is a scaled trace. A deleted coordinate in either half imposes the check with *Moore-matrix* entries $H_(s i) = alpha_s^(2^i)$, where $lambda(alpha_s X^t) = [s = t]$. For a one-sided deletion set $A$ with $u = n - a$, let $H[J]$ be the restriction of the $a$ checks to split columns $J$. Then
  $ dim S'_j (A) = sum_(v=0)^j sum_(|J| = v) [binom(u, j - v) - binom(u - v + "rk" H[J], j - v)]. $
  For arbitrary mixed $A$, $S'_j (A)$ is exactly the direct sum over bidegrees $(p, v)$ of the kernels of the matrices with entries $det U_(I,D) det W_(J,G)$, where $I, J$ are disjoint, and $U, W$ are bases of the two check nullspaces. No general-position assumption is involved.
]
#proof[
  In the component with second-half monomial $y_J$, the quotient by $S$ is exterior projection away from $X_J = chevron.l x_i : i in J chevron.r$, whose kernel on the surviving first half has dimension $v - "rk" H[J]$. Summing over $J$ gives the formula. Expanding an exterior product in the split basis shows that exactly the disjoint pairs survive in the quotient, which gives the mixed characterization. Rank, kernels, and intersections commute with extension of scalars.
]

*The $(7, 4, 3)$ counterexample, explained.* For $P = X^7 + X + 1$ the checks for ${0, 1, 5}$ correspond to $1, X^6, X^2$. Among the three-column Moore minors, exactly the *seven cyclic translates of ${0, 1, 3}$* are singular, each of rank 2. Each contributes a one-dimensional term $(U inter X_J) and y_J$ in bidegree $(1, 3)$, and all other terms vanish. Frobenius permutes the seven lines, so the dimension is 7 before scalar extension as well. For ${0, 1, 2}$ the checks correspond to $1, X^6, X^5$ and no triple is singular, which gives 0.

*Certified maxima over both halves.* For $b, c$ checks in the two halves ($a = b + c <= n$), a dual change of basis $(gamma_i H_(s i), t H_(s i))$ with algebraically independent $gamma_i$ preserves the pair ideal for $t != 0$ and degenerates at $t = 0$ to a one-sided check matrix of rank $a$. Kernel dimension can only increase at specialization. On any $J$ the limiting rank is the matroid-union rank
$ R(J) = min_(Z subset.eq J) (|J without Z| + R_b (Z) + R_c (Z)). $
Lower estimates of $R$ give upper bounds through the one-sided formula. In *every* reported cell, these bounds meet an explicit one-sided witness. Sprint 10A thereby certified *`1,452` exact maxima*: every coordinate-set size and every exterior degree $2$ through $2n$, for the four fields $n = 5, 7, 11, 13$ in the repository basis (@tab:worst, @fig:koszul a). An independent $FF_2$ exterior-algebra implementation rechecked all `1,024` subsets at $n = 5$ in all nine positive degrees and all `364` triples for the $n = 7$, $j = 4$ counterexample.

#figure(
  placement: auto,
  booktabs(
    columns: (0.3in, 0.55in, 1fr),
    align: (right, right, left),
    text-size: 7.4pt,
    header: ([$n$], [$P$ (hex)], [Exact worst-case $dim S'_8 (A)$ for $a = 0, 1, dots, 8$]),
    rows: (
      ([5], [`0x25`], [45, 9, 1, 0, 0, 0, 0, 0, 0]),
      ([7], [`0x83`], [3003, 1287, 495, 165, 45, 9, 1, 0, 0]),
      ([11], [`0x805`], [277530, 161370, 84810, 37818, 13222, 3080, 374, *11*, 0]),
      ([13], [`0x201b`], [1232803, 752895, 413127, 190476, 67652, 15717, 1794, *13*, 0]),
    ),
  ),
  caption: [Certified worst cases at exterior degree $j = 8$ over all coordinate choices (one or both halves). At $a = n$ the limiting first half is zero, so the intersection vanishes for every $a >= n$; degrees 0 and 1 vanish identically.],
) <tab:worst>

#theorem(name: "Production Upper Bound for Every Coordinate Subset")[
  Let $n$ be prime. In the limiting check matrix, every window of $a$ consecutive columns is independent (Moore minors), and any two distinct columns have rank two when $a >= 2$ (the Frobenius difference fixes only $FF_2$ at prime $n$). For $a >= 1$, partition the $n$ indices into consecutive blocks $B$ of length $a$ plus one short block, and for a $v$-set $J$ put
  $ H_J = max(min(2, a, v), max_B |J inter B|). $
  For $a = 0$ there are no checks and no partition; put $H_J = 0$, which gives $D(n, 0, j) = binom(2n, j) - 2^j binom(n, j) = dim S_j$.
  Substituting $H_J$ for the rank in the one-sided formula gives a quantity $D(n, a, j)$ that upper-bounds $dim S'_j (A)$ for *every* coordinate subset $A$ of size $a$. Crediting every vector of the shortened public space at every monomial as kernel gives
  $ kappa_b (A) <= binom(n - a + b - 1, b) D(n, a, 8). $
]

The count of $v$-sets with block loads at most $h$ is the degree-$v$ coefficient of $product_B sum_(i=0)^h binom(|B|, i) z^i$, so $D$ is exactly computable. *Consequence:* integer comparison gives $N_b + overline(kappa)_b < M_b - 1$ in *all `2,520/2,520` cells*, covering all coordinate choices, all 28 admissible $(n, m)$, $0 <= a <= 8$, and $1 <= b <= 10$. Even this crude source-only bound peaks at a fill ratio of `0.992462`, so *no coordinate choice reaches the solving degree through this fill test anywhere in the grid*. A sharper differential bound degenerates the graph and counts the kernel of exterior multiplication by a sum of unit vectors, $binom(s - 1, p - 1)$ per weight slice; 54 small symbols are checked directly. It peaks at `0.909333` at $(n, m, a, b) = (89, 103, 8, 10)$. At $(103, 97)$ its maxima over $b = 1..10$ are `0.8201, 0.8256, 0.8320, 0.8383, 0.8456, 0.8529, 0.8614, 0.8700, 0.8800` for $a = 0..8$ (@fig:koszul b). These are upper bounds on the worst ratios; the exact maximizing production subsets were not identified. The fill test uses the $k = n - a$ variable convention, whereas Round 5's affine experiment carried one additional syndrome variable.

#figure(
  image("figs/fig4_koszul_kernel.svg", width: 100%),
  caption: [Proved worst cases for the ideal-code Support-Minors Koszul kernel: (a) exact maximum of $dim S'_8 (A)$ over every coordinate set of size $a$ for $n = 5, 7, 11, 13$ (symmetric-log scale; the last nonzero values are 11 and 13 at $a = 7$); (b) the proved differential fill upper bound at $(103, 97)$, maximized over $b = 1..10$, against the solving threshold 1.0, with the grid-wide maxima of the differential (`0.9093`) and source-only (`0.9925`) bounds. No cell of the `2,520`-cell production grid reaches 1.],
) <fig:koszul>

*Limit of the security inference.* The grid is not the whole attack surface. The generic Support-Minors cost minimum for `103-97` lies at $a = 24$, $b = 2$, outside the certified grid. A supplementary unpunctured scan admitted guesses up to 400 bits and strengthened the rank estimates with arithmetic progressions of arbitrary nonzero step and with normalized sets of sizes 3--5. It still leaves an *optimistic worst-case SM endpoint of `284.42` bits* at $(103, 97)$. That endpoint comes from deliberately generous kernel credit, and whether it is attainable is unknown. It lies below the generic `312.47` but above the $2^(272)$ classical AES-256 gate reference. Neither a structured global minimum of 312.47 bits nor a zero-bit structural advantage follows. The published generic syzygy count used in the cost formula (Bardet et al., Prop. 7) is itself conjectural.

== Classical and Quantum Security Estimates at $(103, 97, 8, 9)$

@tab:rr_params places the shipped points in the screened grid. The smallest point clearing both a $2^(-140)$ DFR screen and the generic 297-bit score is $(107, 101, 8, 9)$ at `2,595` B (depth 3). At depth 2 the smallest points are `2,953` B at $(127, 97)$ for $2^(-135)$ and `3,081` B at $(127, 101)$ for $2^(-140)$. No depth-0 or depth-1 point cleared the static screen within `3,136` B.

#figure(
  placement: auto,
  booktabs(
    columns: (0.95in, 0.62in, 0.62in, 0.62in, 0.62in, 1fr),
    align: (left, right, right, right, right, right),
    text-size: 7.4pt,
    header: ([$(n, m, r, d)$], [PK + CT], [$k = 1$], [$k = 2$], [$k = 3$], [Generic message / shortened-key bits]),
    rows: (
      ([*(97, 89, 8, 9)*], [*2,063*], [$-52.585$], [*$-71.999$*], [$-72.000$], [297.15 / 324.15]),
      ([(101, 97, 8, 9)], [2,349], [$-60.585$], [$-94.392$], [$-130.272$], [307.89 / 346.74]),
      ([*(103, 97, 8, 9)*], [*2,395*], [$-64.585$], [$-100.392$], [*$-135.733$*], [312.47 / 351.02]),
      ([(107, 97, 8, 9)], [2,489], [$-72.585$], [$-112.392$], [$-136.000$], [321.46 / 352.68]),
    ),
  ),
  caption: [Sprint 10A screening grid. Columns $k$ give $log_2$ of the two-event union bound at repair depth $k$; bold marks the shipped depth. At $(103, 97)$ the defect term alone at depth 3 is $2^(-138.299)$.],
) <tab:rr_params>

#figure(
  placement: auto,
  grid(
    columns: (1fr, 1fr),
    column-gutter: 0.18in,
    booktabs(
      columns: (1.45in, 0.5in, 1fr),
      align: (left, right, right),
      text-size: 7.2pt,
      header: ([Classical method], [Message], [Short. key]),
      rows: (
        ([AGHT @aght2018], [321.57], [352.57]),
        ([Guessing-enhanced GRS], [321.57], [352.57]),
        ([Refined OJ @ojrefined2026], [642.84], [723.84]),
        ([MaxMinors, punctured @bbbgnrt2020], [320.30], [356.03]),
        ([Hybrid subsupport MaxMinors @subsupport2025], [320.30], [356.03]),
        ([*Generic SM+*, punctured @bardet2020sm], [*312.47*], [*351.02*]),
      ),
    ),
    booktabs(
      columns: (1.25in, 0.42in, 0.48in, 1fr),
      align: (left, right, right, right),
      text-size: 7.2pt,
      header: ([Quantum (message)], [Serial], [$2^(40)$], [$2^(64)$]),
      rows: (
        ([AGHT / guessing GRS], [174.07], [281.57], [257.57]),
        ([Refined OJ], [331.34], [602.84], [578.84]),
        ([MaxMinors + subsupport], [204.30], [280.30], [256.30]),
        ([Generic SM hybrid, unpunct.], [211.94], [272.47], [248.47]),
        ([NIST KEM call (AES-256)], [—], [258], [234]),
        ([NIST 2022 call (AES-256)], [—], [245], [221]),
      ),
    ),
  ),
  caption: [Classical ($omega = 2$, binary-operation models) and quantum ($log_2$ gate) estimates at $(103, 97, 8, 9)$. Quantum columns use $G max(2^(g\/2), 2^g d_o \/ "MAXDEPTH")$ for a guess of success probability $2^(-g)$ with an oracle of $G$ gates and depth $d_o$, reoptimized per column. The depth columns set $G = w$, $d_o = 1$, an optimistic placeholder and *not* a reversible circuit. NIST references: $2^(298) \/ "MAXDEPTH"$ (original KEM call) and $2^(285) \/ "MAXDEPTH"$ (2022 call), with $2^(272)$ classical gates in both.],
) <tab:rr_classical>

*MinRank 2.0 and scope.* For MinRank 2.0 @minrank2026, the affine and normalized message shapes are $(97, 206, 9991, 8)$ and $(96, 205, 9991, 7)$, and the key shapes $(97, 195, 8827, 9)$ and $(96, 194, 8827, 8)$. The generic dimension-only screen, in both orientations, found *zero* finite-field-equation hits below 297 in all four; direct Algorithm 6 exponents are `514.57`, `514.55`, `484.32`, and `484.29`. Across the six selected profiles, 24 embedding rows were screened. For the shortened key the serial quantum AGHT estimate is `189.57`; at `97-89` the message AGHT serial estimate is `161.65`. The serial exponents and the arithmetic $272 \/ 2 = 136$ are unsuitable as depth-limited Category 5 gate thresholds. A per-algorithm estimate above an AES reference proves neither a reduction nor a lower bound for the KEM. Completeness over unspecified embeddings, specially structured keys, quantum algebraic algorithms beyond guessing-plus-linear-algebra, and the reversible cost of the actual structured oracle all remain unestablished.

*Support rounding.* Across `14,952` paired standard vs. support-rounded Support-Minors matrices, `14,216` were rank-identical vs. `14,256/14,952` in an independent standard-ciphertext control; chart-linearized Macaulay systems matched on `283/290` pairs (control `287/290`), with one toy bidegree $(4, 3)$ at $(5, 7, 2)$ showing an `80`-rank drop without changing the solving degree.

== Constant-Time Implementation, Verification, and Benchmarks (Sprint 10B)

The v2 C library (`librr_ilrpc.a`) links both profiles into one process through a dual-profile API (`rr103_97_*`, `rr97_89_*`). It uses VPCLMULQDQ polynomial arithmetic, branch-free AVX-512 elimination for the peeling scans, constant-time ciphertext comparison and selection, and `OPENSSL_cleanse` zeroization. All measurements below come from raw logs on an AMD EPYC 9B45 (Zen 5, 40 cores $times$ 2 SMT), Linux 6.12, GCC 14.2.0 (`-O3 -march=native`), clang 19.1.7 for sanitizer cross-checks, and OpenSSL 3.5.10.

#figure(
  placement: auto,
  booktabs(
    columns: (2.0in, 0.85in, 1fr),
    align: (left, right, left),
    text-size: 7.2pt,
    header: ([Check (per profile unless stated)], [Sample], [Outcome]),
    rows: (
      ([Planted defects, `103-97` $delta = 1, 2, 3$], [$3 times 110","000$], [`330,000/330,000` correct keys (`10k` campaign + `100k` diagnostic per stratum)]),
      ([Planted defects, `97-89` CT-2 $delta = 1, 2$], [$2 times 110","000$], [`220,000/220,000` correct keys; CT-1 build rejects `1,000/1,000` at $delta = 2$]),
      ([Ground-truth peel audit (diagnostic build)], [500,000], [*0* peeled vectors outside $U$; spurious candidates (e.g. `1,039` of `1,986,946` stage-1 at $delta = 3$) all outvoted]),
      ([Natural unconditioned exchanges], [2 $times$ 1,000,000], [`1,000,000/1,000,000` per profile, 0 rejected, 0 wrong keys]),
      ([Malformed ciphertexts (8 kinds $times$ 2,500)], [2 $times$ 20,000], [Every output equals an *independently computed* `SHAKE256(label || "rej" || z || ct)`, is deterministic, and is never accepted]),
      ([Non-canonical public keys], [2 $times$ 200], [`200/200` rejected by `encaps` ($-1$)]),
      ([ASan+UBSan: GCC 14 and clang 19 (use-after-return, leaks)], [per toolchain], [0 reports on `10k` roundtrips, `1k` per stratum, `2k` invalid, KATs; sanitized KATs byte-identical]),
      ([KATs (100 vectors each)], [`rr103_97.kat`], [SHA-256 `35c38188b00b12de0e3bd5b4f27d56a94a25b9a8fb01392a77c69d8709967e52`]),
      ([], [`rr97_89.kat`], [SHA-256 `b2d20d3fa15a14fa4a7c03ec64537f66f73f3053783b33e2b3d6fc6ea150d055`]),
      ([Static `objdump` scan], [release build], [0 `div`/`idiv`, 0 FP divide/sqrt, 0 `memcmp`/`strcmp`/`bcmp` calls]),
      ([Control-flow trace (GCC `trace-pc`; 10 classes $times$ 20 for `103-97`, 9 $times$ 20 for `97-89`)], [`103-97` Decaps], [one hash `29cc97b0d3410a5f` (`349,230` blocks); KeyGen `111,372`, Encaps `4,928` blocks]),
      ([], [`97-89` Decaps], [one hash `4775660c90d697dd` (`116,753` blocks); KeyGen `91,328`, Encaps `4,475` blocks]),
    ),
  ),
  caption: [Sprint 10B verification. Planted trials impose $delta$ independent syndrome functionals through a test-only coin oracle, verify $dim S = 72 - delta$ exactly, then run full `decaps` (repair, re-encryption, FO check) and compare all 32 key bytes. In total, `550,000` planted defects decoded correctly. The ground-truth peel observer ran on `500,000` of them (the diagnostic runs); the `50,000` campaign trials ran without it. Trace classes: valid, $delta = 1, 2, 3$, bit-flip, all-zero, all-`0xFF`, non-canonical, random, and wrong-key ciphertexts. `97-89` skips $delta = 3$ (beyond its depth), giving 9 classes and 180 traced invocations versus 200. KeyGen and Encaps are traced through the deterministic entry points (`keygen_derand`, `encaps_derand`) on fresh random seeds per sample. A deliberately inserted secret-dependent branch is detected (negative control).],
) <tab:rr_verif>

*`dudect` (@tab:dudect, @fig:rr_bench b).* Each of the 11 class pairs took $10^7$ measurements. The first $10^5$ calibrate the crop thresholds @dudect2017 and the remaining $9.9 times 10^6$ are counted. Each class drew from its own pool of `262,144` independently generated samples (fresh key, chart secret, and ciphertext), cycled modulo the pool size. The fixed-key class shares one key and the all-zero class one ciphertext, so each holds one component constant. Classes were interleaved in shuffled balanced blocks and timed with `rdtscp`+`lfence`. The baseline class is *natural valid*: unconditioned honest ciphertexts, with no $delta = 0$ test. Each job was pinned to its own physical core with its SMT sibling idle. Welch's $t$ was computed on the raw distribution and 100 percentile crops. All 11 pairs satisfy $|t| < 4.5$ even for the maximum over all 101 tests (overall $max |t| = 3.414$), with zero wrong outputs. *Build attribution.* All 11 archived $10^7$ runs used the *oracle-enabled test build*, which compiles `rr.c` directly with `RR_TEST_ORACLE`, so the branch-free coin oracle is armed for every measured decapsulation, including the ordinary pairs. They are test-build measurements, not measurements of the production library. The build now links the three non-forced pairs (valid vs. bit-flip, valid vs. all-zero, fixed vs. random key) directly against the production `librr_ilrpc.a` without `RR_TEST_ORACLE`. The forced-defect pairs remain separately labeled oracle-enabled test binaries. A sanity run of the production-linked binaries (`make -C rr-ilrpc dudect-sanity`: $2 times 10^5$ measurements, of which `100,000` are counted) confirms that they link and run cleanly (`100,000` counted timings per pair after `100,000` calibration, six production pairs across both profiles, all $max |t| < 4.5$ with the largest $3.496$, and 0 bad outputs). It is a smoke test only, and the $10^7$ runs have not been repeated on the production build. For comparison, v1 reached $|t| = 3.32$ on a 64-input pool at 800,000 measurements.

#figure(
  placement: auto,
  booktabs(
    columns: (0.55in, 1.55in, 0.38in, 0.55in, 0.85in, 0.95in, 1fr),
    align: (left, left, right, right, right, right, right),
    text-size: 7.2pt,
    header: ([Profile], [Pair], [Core], [$t$ raw], [$t$ crop 50%], [$t$ crop ≈90%], [max $|t|$ (101 tests)]),
    rows: (
      ([`103-97`], [valid vs. bit-flip invalid], [36], [1.359], [1.984], [1.231], [*2.652*]),
      ([], [valid vs. all-zero ct], [35], [$-0.016$], [$-1.624$], [$-0.493$], [*2.249*]),
      ([], [valid vs. forced $delta = 1$], [37], [$-1.340$], [0.070], [$-0.101$], [*1.526*]),
      ([], [valid vs. forced $delta = 2$], [38], [0.242], [$-1.332$], [$-2.567$], [*3.414*]),
      ([], [valid vs. forced $delta = 3$], [39], [$-0.525$], [$-0.209$], [0.140], [*2.146*]),
      ([], [fixed key vs. random keys], [34], [0.286], [$-0.058$], [$-0.982$], [*1.423*]),
      ([`97-89`], [valid vs. bit-flip invalid], [31], [0.021], [$-0.708$], [1.658], [*3.173*]),
      ([], [valid vs. all-zero ct], [30], [0.335], [0.072], [0.006], [*0.697*]),
      ([], [valid vs. forced $delta = 1$], [32], [1.459], [0.356], [0.074], [*1.532*]),
      ([], [valid vs. forced $delta = 2$], [33], [$-0.694$], [$-1.113$], [$-0.703$], [*1.205*]),
      ([], [fixed key vs. random keys], [29], [$-0.373$], [$-0.107$], [$-0.073$], [*0.814*]),
    ),
  ),
  caption: [Full-`Decaps` `dudect` at $10^7$ measurements per pair ($9.9 times 10^6$ counted after $10^5$ calibration) on `262,144` fresh inputs per class, all in the oracle-enabled test build. Criterion: $|t| < 4.5$. All 11 pass with 0 bad outputs.],
) <tab:dudect>

*Latency, live handshakes, and throughput (@tab:rr_bench).* Single-core latencies were measured on core 39 in 7 interleaved runs of 2,000 operations, each starting from wire bytes, and we report the median of the run medians with the min--max range. The live loopback TCP + AES-256-GCM benchmark carries KeyGen, PK, Encaps, CT, Decaps, and one GCM record each way plus an acknowledgment, over 7 runs $times$ 2,000 exchanges (server core 39, client core 37). Throughput uses threads pinned to CPUs $0..T - 1$, so the 64-thread point includes 24 SMT siblings. *On compute and loopback RTT, `ML-KEM-1024` remains faster on this machine; `RR-ILRPC`'s gain is wire size.*

#figure(
  placement: auto,
  stack(
    spacing: 0.9em,
    booktabs(
      columns: (1.35in, 1fr, 1fr, 1fr, 1fr),
      align: (left, right, right, right, right),
      text-size: 7.2pt,
      header: ([Scheme (µs)], [KeyGen], [Encaps], [Decaps], [Full exchange]),
      rows: (
        ([`RR-ILRPC-103-97`], [104.4 (104.3–104.5)], [13.7 (13.7–13.7)], [*270.9* (270.5–271.6)], [391.1 (390.8–391.5)]),
        ([`RR-ILRPC-97-89`], [82.9 (82.8–82.9)], [12.3 (12.3–12.3)], [*98.6* (98.5–98.6)], [193.9 (193.7–194.0)]),
        ([`ML-KEM-1024` (OpenSSL 3.5.10)], [51.9 (51.7–52.0)], [50.4 (50.3–50.5)], [45.3 (45.2–45.3)], [147.7 (147.4–147.9)]),
      ),
    ),
    booktabs(
      columns: (1.35in, 1.25in, 0.55in, 1fr, 1fr, 1fr, 1fr),
      align: (left, right, right, right, right, right, right),
      text-size: 7.2pt,
      header: ([Scheme], [TCP+GCM RTT µs], [Wire], [1 thr. /s], [8 thr. /s], [32 thr. /s], [64 thr. /s]),
      rows: (
        ([`RR-ILRPC-103-97`], [434.9 (434.2–441.0)], [2,581 B], [2,564], [19,595], [71,775], [95,831]),
        ([`RR-ILRPC-97-89`], [228.4 (228.1–229.3)], [2,249 B], [5,096], [40,203], [144,507], [195,065]),
        ([`ML-KEM-1024`], [189.2 (189.1–189.5)], [3,322 B], [6,705], [52,774], [174,823], [219,561]),
      ),
    ),
  ),
  caption: [Top: pinned single-core latency (median of 7 run medians, min–max in parentheses). Bottom: live loopback TCP + AES-256-GCM round-trip time with total bytes per exchange, and multi-core full-exchange throughput (exchanges per second, 10 s per point).],
) <tab:rr_bench>

#figure(
  image("figs/fig5_rr_ilrpc_bench.svg", width: 100%),
  caption: [`RR-ILRPC` v2 constant-time performance and `dudect` audit on AMD EPYC 9B45: (a) pinned core-39 component and exchange latencies (7-run medians) and live loopback TCP+AES-256-GCM RTT against OpenSSL 3.5.10 `ML-KEM-1024`; (b) maximum Welch $|t|$ over 101 tests for all 11 `dudect` pairs at $10^7$ measurements each (`97-89` has no $delta = 3$ class, since its repair depth is 2).],
) <fig:rr_bench>

*Side-channel scope.* The constant-time evidence (the static scan, identical control-flow traces, and `dudect`) covers *this CPU and compiler (Zen 5, GCC 14)*. It is empirical, not a formal proof, and does not extend to other microarchitectures. Matching traces on finitely many inputs do not prove that every input follows them. Only the static scan inspects the production objects. The trace binary is instrumented, and the archived `dudect` runs used the oracle-enabled test build. The production-linked `dudect` binaries have so far received only the `100,000`-counted sanity run. The implementation requires AVX-512 with VPCLMULQDQ. Under GCC ASan with use-after-return enabled, the fake stack misaligns 64-byte AVX-512 spills (`vmovdqa64` faults in `vote()`). This is a toolchain incompatibility, so the GCC run disables use-after-return and the clang run covers it. One development bug, a nonzero test applied to full 64-bit bitmaps that broke all repairs, was caught by the ground-truth diagnostics before any campaign ran; it is invisible to $delta = 0$ microbenchmarks, and all reported logs come from the fixed code.
