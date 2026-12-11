#import "template.typ": *

= Breakthrough II: Sub-10 ms 8-Way AVX-512 IFMA 4D-Theta Engine for `MIKE-V` <sec:mike>

Our nine-round search (@sec:impossibility) leaves *MIKE* @mike2026 (`ePrint 2026/2377`, authored by Basso, Dartois, Duparc, Eriksen, Kunzweiler, Meyer, Pope, Reijnders, Robert, Rueger, and Schaeffler, built on Robert's rank-2 Hermitian module action @robert2024module) as the sole published Category 5 key-exchange paradigm below `500` B—sending `160 + 160 = 320` B (`FastMIKE-V`, $-89.8\%$ vs. `ML-KEM-1024`) or `192 + 192 = 384` B (`RigorousMIKE-V`, $-87.8\%$). We strictly credit MIKE upstream (`commit 6057473e`) and contribute a drop-in *8-way AVX-512 IFMA 4D-theta arithmetic engine* with a mechanized limb-bound audit that pushes each `FastMIKE-V` DHKEM operation below `10` ms.

== Cryptanalytic Status: `2026/3096` Steinitz Sanity Check and `2026/1486` Threat Model

Fifty-three days after MIKE's ePrint approval, Eriksen, Invernizzi, Sferlazza, Tasbihgou, and Vercauteren @steinitz2026 (`ePrint 2026/3096`) showed that twisting a rank-2 module action by complex conjugation exposes the *Steinitz class* of a general rank-2 Hermitian module to Kuperberg's algorithm @kuperberg2005. Because MIKE specifies its secret modules as $M_I = rho_0 (I)$ over a prime-discriminant order, every secret module is *free by construction* (trivial Steinitz class), so the fixed Steinitz class leaks zero secret bits in MIKE's specified key distribution; as a sanity check, `4,800/4,800` random secret ideals across 12 toy primes (`12 x 400`) verified free.

*Consistent Threat-Model Caveat (`ePrint 2026/1486`).* To apply one uniform cryptanalytic yardstick across the monograph: if Wesolowski's heuristic $p^(1\/3 + o(1))$ time-and-memory supersingular solver @wesolowski2026 is charged asymptotically with free memory (as we charged against our own Round 7A candidates), `FastMIKE-V`'s $637$-bit prime and `RigorousMIKE-V`'s $764$-bit prime yield nominal $637 \/ 3 approx 212$ and $764 \/ 3 approx 255$ bits before superpolynomial $o(1)$ and memory overhead. Both MIKE-V sets are therefore labeled Category 5 *under the pre-`2026/1486` cost model*; determining the concrete crossover under realistic memory bounds remains an open community problem.

== 8-Way Radix-$2^(52)$ AVX-512 IFMA Architecture and Sparse Montgomery REDC

Multi-limb radix-$2^(52)$ AVX-512 IFMA arithmetic (`vpmadd52luq` / `vpmadd52huq`, executing 8 independent $52 times 52 -> 104$-bit fused multiply-accumulates per instruction) and sparse Montgomery reduction for primes $c dot 2^e - 1$ are well-established techniques in cryptographic engineering @gueronkrasnov2016 @cheng2022ifma. What makes four-dimensional theta isogenies a particularly natural fit is that every 4D theta point carries *16 base-field coordinates* in $FF_p$ (or $16$ in $FF_(p^2)$)—packing cleanly into *two 8-lane `__m512i` limb stacks* (`lo` for lanes `0..7`, `hi` for lanes `8..15`, @fig:ifma_arch a). Each stack holds one vector per radix-$2^(52)$ limb, so a point occupies $2 N$ vectors: `26` for `Fast-V` and `30` for `Rigorous-V`.

Both MIKE-V primes have the sparse radix-$B$ ($B = 2^(52)$) form $p = "TOP" dot B^(N-1) - 1$:
- *`FastMIKE-V`* ($p = 317 dot 2^(628) - 1$, $637$ bits): $N = 13$ limbs, $R_(52) = 2^(676)$, $"TOP" = 317 dot 2^4 = "0x13d0"$ (`13` bits).
- *`RigorousMIKE-V`* ($p = 41 dot 2^(758) - 1$, $764$ bits): $N = 15$ limbs, $R_(52) = 2^(780)$, $"TOP" = 41 dot 2^(30) = "0xa40000000"$ (`36` bits).

Since $p equiv -1 mod B$, we have $-p^(-1) equiv 1 mod B$ and all $N - 1$ low limbs of $p$ equal $B - 1$. In Algorithm 2, each REDC step $i in {0, dots, N-1}$ takes quotient digit $q_i = t_i mod B$ directly and adds $q_i dot p = q_i dot "TOP" dot B^(N-1) - q_i$, canceling $t_i$ while updating *only* `t[i+N-1]` and `t[i+N]`. This cuts REDC from $2 N^2$ (`338` / `450`) to $2 N$ (`26` / `30`) `vpmadd52` instructions (`13x`--`15x` fewer reduction ops; full multiplication drops `1.86x` from `676 -> 364` `vpmadd52` ops for Fast-V and `900 -> 480` for Rigorous-V, while symmetric squaring drops further to `208` / `270` ops; @fig:ifma_arch b).

#figure(
  image("figs/fig6_ifma_architecture.svg", width: 100%),
  caption: [8-way AVX-512 IFMA 4D-theta architecture: (a) two-vector packing of 16 base-field 4D theta coordinates across $N$ radix-$2^(52)$ `__m512i` limbs staying vectorized through the hot chain (`dbl_iter`, $+32p$-biased Hadamard, squaring/mul, and isogeny steps; scalar codomain steps convert at chain boundaries); (b) sparse Montgomery REDC footprint (`26` vs. `338` `vpmadd52` reduction ops for Fast-V, `1.86x` full-multiply reduction).],
) <fig:ifma_arch>

#algorithm(
  "8-Way Sparse Montgomery REDC in Radix B = 2^52",
  inputs: [Double-width product $T = sum_(k=0)^(2N-1) t_k B^k < (64 p)^2 < p R_(52)$ with limb upper bounds guaranteeing $0 <= t_k < 2^(64)$ throughout carry propagation; prime $p = "TOP" dot B^(N-1) - 1$],
  outputs: [8-lane reduced value $r equiv T R_(52)^(-1) mod p$ with $0 <= r < p(1 + 4096 p \/ R_(52)) < 2 p$ and every limb $< B$],
)[
  1. Broadcast mask $M = 2^(52) - 1$ and `"TOP"` into `__m512i` registers.
  2. *For* $i = 0$ *to* $N - 1$:
     - Set $q_i = t[i] and M$ and propagate carry $c = t[i] >> 52$ into $t[i + 1]$.
     - Accumulate $q_i dot "TOP"$ into the two high limb vectors while implicitly canceling the low $N - 1$ limbs ($B - 1$):
       $ t[i + N - 1] <- "vpmadd52luq"(t[i + N - 1], q_i, "TOP"), quad t[i + N] <- "vpmadd52huq"(t[i + N], q_i, "TOP"). $
  3. Final carry propagation across $t[N .. 2N-1]$ outputs $r[k] = t[N + k] and M$ ($0 <= k < N$).
]

*Correctness and Output Bound Derivation.* After $N$ steps, $r = (T + Q p) \/ R_(52)$ where $0 <= Q < R_(52)$. Because Hadamard inputs satisfy $a, b < 2 p$, adding a fixed positive bias $+32 p$ keeps every Hadamard output inside $[0, 64 p) subset [0, B^N)$, so every product satisfies $T < (64 p)^2 = 4096 p^2$. Hence
$ r = frac(T + Q p, R_(52)) < p (1 + frac(4096 p, R_(52))), $
which evaluates to $< p(1 + 4.62 times 10^(-9)) < 2 p$ for `Fast-V` ($R_(52) = 2^(676)$, `39` spare top-limb bits) and $< p(1 + 4.01 times 10^(-2)) < 2 p$ for `Rigorous-V` ($R_(52) = 2^(780)$, `16` spare top-limb bits; values rounded conservatively up). One conditional subtraction in `unpack` canonically reduces $[0, 2p)$ to $[0, p)$.

*DHKEM vs. FO Wire Formats.* Wrapping MIKE's NIKE in an RFC 9180-style Hashed-DH KEM @rfc9180 retains `320` B / `384` B wire sizes and eliminates FO re-encryption from `Decaps` (we note again that an explicit IND-CCA proof for that wrapper over MIKE's GapCDH NIKE remains open). Our benchmarked experimental FO wrapper (`src/fo.h`) sends the ephemeral public key plus a 32-byte masked message, called the tag below: $160 + (160 + 32) = 352$ B for `Fast-V` and `416` B for `Rigorous-V`. It measures successful openings of a variable-time prototype. The DHKEM timers in this section include the DH KDF on both sides and, for `Encaps`, ephemeral key generation; we call them *DHKEM operations*, not bare DH.

== Mechanized Interval-Bound Audit and Scoped Constant-Time Verification

Because `vpmadd52` silently discards bits `52..63` of its multiplicands, we authored a `661`-line Python interval-arithmetic model (`audit/bounds.py`, mirroring `src/ifma.c` by hand and pinned to its SHA-256 by check C0; note this is a *mechanized interval-bound audit* of the C arithmetic logic, not a compiler-verified CBMC/Frama-C binary proof) checking four invariants across both primes: (O1) unsigned accumulators in $[0, 2^(64))$ (both `mul` and `square` peak at `57` bits, `7`-bit headroom), (O2) signed Hadamard/combine/unpack lanes in $[-2^(63), 2^(63))$, (O3) all `vpmadd52` multiplicands $< 2^(52)$, and (O4) non-negative logical shifts and $< 2p$ REDC closure. Combining universal interval arguments and concrete edge checks, *`79/79` checks pass*. Their scope is the hand-mirrored model of the arithmetic kernels. Gather/scatter indices, object layout, the theta-to-Weil mapping, aliasing, the chain scheduler, scalar precomputation and the imported HIIP solver are outside it and rest on the separate C-level evidence below. Check C2g is a hand partial-product count; C2h compares the propagated full-product and reduction peaks against $2^(64)$. C3h requires both codomain sequences to end in `Hd` before conversion, which C3i then covers. C6g checks the real-component `combine` with a `NULL` third operand against the integer reference.

Four independent empirical audits reinforce the arithmetic model:
1. *Extreme Stress Harness (`audit/stress.c`):* Zero failures across `611,710` Fast-V Release, `612,902` Rigorous-V Release, `211,710` Fast-V ASan+UBSan, and `212,902` Rigorous-V ASan+UBSan checks, `1,649,224` in total (`0`, `1`, $p - 1$, $p$, $2p - 1$, sign-adversarial Hadamard layouts, alias comparisons, and 18 sampled chain lengths from `1` through `100`).
2. *Bit-Exact Cross-Backend Exchanges:* `ref == broadwell == ifma` byte-for-byte on `64/64` Fast-V + `64/64` Rigorous-V exchanges (plus `152,760` chain checkpoints in our Round 5 run and `611,040` checkpoints in the Round 6 audit logs).
3. *Scoped Static `objdump` Audit:* Full call closures rooted at `vec_fp2_mul` and the 4D Weil chain contain `0` `div`/`idiv` instructions and `0` indirect branches.
4. *Scoped Dynamic PC-Trace Audit (`audit/ct/pctrace`):* On the *Fast-V 4D Weil chain* across distinct secret keys, traces matched identically at `52,967,611` instructions (`PC-hash = 16a2e21a25826408`) and `53,114` gather/scatter ops (`index-hash = 1267f5dbd7d6e0ee`). PC and index agreement held; complete memory-address hashes did *not* agree across processes (stack/pointer layouts differ). `audit/ct/summarize_pctrace.py` reports the three separately, gates only on PC and index agreement, and fails on a missing, empty or incomplete trace set. By contrast, archived *full-exchange* traces varied (`86,343,394` vs. `86,257,935` instructions across distinct inputs) outside our vectorized Weil chain; full-exchange trace uniformity remains an upstream/wrapper task.

== Measured Pinned-Core Zen 5 Benchmarks

@tab:mike_bench and @fig:mike_bench report medians of five interleaved runs (five measured trials after one warmup per run, rotating backend order) on pinned logical CPU 12 of an AMD EPYC 9B45 (Zen 5, KVM, GCC 14.2, `-O3 -DNDEBUG -flto=auto`, `CLOCK_MONOTONIC_RAW`). On a separate 20-exchange instrumented profile, the hot `Fast-V` 4D Weil chain dropped *$4.42 times$* (`17.69 -> 4.00` ms; `Rigorous-V` Broadwell chain mean `42.75` ms), pushing both `FastMIKE-V` DHKEM operations under `10` ms each: `9.05` ms DHKEM Encaps (run medians `8.95`--`9.08` ms; slowest single call `9.53` ms) and `6.36` ms DHKEM Decaps (run medians `6.33`--`6.38` ms; slowest single call `6.68` ms; `25/25` timed calls $< 10$ ms; a sequential DHKEM Enc+Dec exchange takes `15.42` ms, and full KeyGen+Enc+Dec `18.07` ms, so a whole exchange is *not* under `10` ms). `RigorousMIKE-V` (`384` B) achieves a *$3.10 times$* DHKEM Decaps speedup over Broadwell (`43.96 -> 14.20` ms; sequential DHKEM `35.99` ms).

#figure(
  booktabs(
    columns: (1.72in, 1.15in, 1fr, 1fr, 1fr, 1fr),
    align: (left, left, right, right, right, right),
    text-size: 7.6pt,
    header: ([Parameter Set (DHKEM / FO Wire)], [Backend], [KeyGen], [DHKEM Encaps], [DHKEM Decaps], [FO Decaps]),
    rows: (
      ([`FastMIKE-V` (`320` / `352` B)], [Reference C], [4.16 ms], [33.28 ms], [29.08 ms], [62.45 ms]),
      ([`FastMIKE-V` (`320` / `352` B)], [Upstream Broadwell], [2.67 ms], [20.87 ms], [18.14 ms], [38.98 ms]),
      ([*`FastMIKE-V` (`320` / `352` B)*], [*8-Way AVX-512 IFMA*], [*2.66 ms*], [*9.05 ms*], [*6.36 ms*], [*15.38 ms*]),
      ([`RigorousMIKE-V` (`384` / `416` B)], [Reference C], [9.48 ms], [74.64 ms], [65.14 ms], [139.57 ms]),
      ([`RigorousMIKE-V` (`384` / `416` B)], [Upstream Broadwell], [7.51 ms], [51.51 ms], [43.96 ms], [95.44 ms]),
      ([*`RigorousMIKE-V` (`384` / `416` B)*], [*8-Way AVX-512 IFMA*], [*7.54 ms*], [*21.76 ms*], [*14.20 ms*], [*35.88 ms*]),
    ),
  ),
  caption: [Pinned single-core AMD EPYC 9B45 timings (5-run medians) against upstream commit `6057473e`. DHKEM columns time `320` / `384` B DHKEM operations, including the DH KDF and (for Encaps) ephemeral key generation; FO Decaps measures successful openings of the experimental `352` / `416` B wrapper (`src/fo.h`).],
) <tab:mike_bench>

#figure(
  image("figs/fig7_mike_ifma_bench.svg", width: 100%),
  caption: [`MIKE-V` AVX-512 IFMA evaluation: (a) pinned Zen-5 per-operation latency showing `FastMIKE-V` crossing `10` ms on both DHKEM Encaps (`9.05` ms) and DHKEM Decaps (`6.36` ms) and `RigorousMIKE-V` gaining $3.10 times$ on Decaps over Broadwell; (b) bit-width safety headroom from the `79/79` mechanized interval-bound audit of the hand-mirrored model (`audit/bounds.py`).],
) <fig:mike_bench>
