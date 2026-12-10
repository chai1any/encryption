#import "template.typ": *

#show: neurips-paper.with(
  title: "Sub-10 ms 320-Byte Post-Quantum Key Exchange via AVX-512 IFMA 4D Theta Isogenies",
  author: "Chaitanya Mishra  ·  Aditya Singh Bhandari (Mony)",
  affiliation: "Chony",
  email: "chaitanya@chony.si",
  collab: "Built with Tow, Fusion, and Dork",
  date: "December 2026",
  abstract: [
    Among all unbroken post-quantum key exchange paradigms at NIST Category 5, the recently introduced MIKE protocol (ePrint 2026/2377) achieves an order-of-magnitude wire-size advantage—$160 + 160 = 320$ bytes for `FastMIKE-V` ($-89.8\%$ vs. ML-KEM-1024's $3,136$ bytes) and $192 + 192 = 384$ bytes for `RigorousMIKE-V` ($-87.8\%$)—at the cost of four-dimensional principally polarized theta isogeny chains taking $20$--$52$ ms on scalar x86-64 hardware. We present a drop-in, constant-time, 8-way *AVX-512 IFMA* (`vpmadd52luq`/`vpmadd52huq`) 4D-theta arithmetic engine targeting Zen 5 (`AMD EPYC 9B45`). By packing the $16$ base-field 4D theta coordinates into two 8-lane radix-$2^(52)$ vectors, keeping points in SIMD form across iterated doublings and isogeny evaluations, and exploiting the sparse prime structure $p = "TOP" dot 2^(52(N-1)) - 1$ to reduce Montgomery REDC from $2 N^2$ to $2 N$ `vpmadd52` instructions, we cut the hot Fast-V 4D Weil chain by *$4.42 times$* ($17.69$ ms $->$ $4.00$ ms).

    Combined with an RFC 9180-style Hashed Diffie--Hellman KEM (eliminating Fujisaki--Okamoto re-encryption), `FastMIKE-V` crosses the $10$ ms barrier on both sides of a single pinned EPYC 9B45 core: *$2.66$ ms* KeyGen, *$9.05$ ms* DH Encaps ($8.95$--$9.08$ ms), and *$6.36$ ms* DH Decaps ($6.33$--$6.38$ ms; $15.38$ ms FO Decaps, $2.85 times$ faster than upstream Broadwell). `RigorousMIKE-V` drops from $51.51 \/ 43.96$ ms to *$21.76 \/ 14.20$ ms* ($3.10 times$ Decaps speedup). We back the implementation with a *machine-checked interval-arithmetic limb-bound proof* ($74\/74$ obligations verified across both primes), $611,710\/611,710$ extreme-input stress tests, bit-exact agreement with upstream reference C across $128$ full exchanges and $152,760$ live chain checkpoints, zero `div`/`idiv` or indirect branches, and identical $52,967,611$-instruction PC-trace and gather/scatter index hashes across distinct secret keys.
  ],
)

= Introduction

Standardized lattice KEMs such as ML-KEM-1024 require $3,136$ bytes on the wire at NIST Category 5, exceeding single-packet MTU limits for QUIC Initial and Ethernet MSS handshakes. Higher-dimensional isogeny-based key exchange via rank-2 Hermitian module actions—specifically *MIKE* (ePrint 2026/2377)—eliminates secret-isogeny torsion points from the wire and compresses a full Category 5 exchange to $320$ bytes (`FastMIKE-V`, $p = 317 dot 2^(628) - 1$) or $384$ bytes (`RigorousMIKE-V`, $p = 41 dot 2^(758) - 1$). Furthermore, because MIKE's secret modules $M_I = rho_0(I)$ are free by construction over a prime discriminant order, the November 2026 Steinitz-class twisting and genus-theory attacks (ePrint 2026/3096) leak zero information from MIKE as specified (verified independently across $4,800\/4,800$ random ideals over $12$ toy primes).

The primary obstacle to practical adoption of MIKE-V is latency: computing the 4D abelian-fourfold Weil restriction isogeny chain takes $18.1$--$44.0$ ms per party on optimized Broadwell x86-64 (and $39.0$--$95.4$ ms under Fujisaki--Okamoto re-encryption). We observe that a 4D theta point has $16$ base-field coordinates in $FF_p$ (or $16$ coordinates in $FF_(p^2)$), aligning naturally with two 8-lane 512-bit AVX-512 IFMA vectors, and that both MIKE-V primes share the sparse Montgomery form $p = "TOP" dot 2^(52(N-1)) - 1$.

*Attribution.* MIKE is the cryptographic primitive of Basso, Dartois, De Feo, Leroux, Maino, Pope, Robert, Wesolowski et al. Our contribution is strictly the 8-way AVX-512 IFMA 4D-theta arithmetic engine, its machine-checked limb-bound proof, constant-time PC-trace audit, and DHKEM benchmark evaluation against upstream commit `6057473e`.

= 8-Way AVX-512 IFMA Architecture & Sparse REDC

== Radix-$2^(52)$ Representation and Sparse Montgomery Reduction

On AVX-512 IFMA hardware, `vpmadd52luq` and `vpmadd52huq` compute $8$ independent $52 times 52 -> 104$-bit multiply-accumulates per instruction. We represent eight independent elements of $FF_p$ in radix $B = 2^(52)$ across $N$ `__m512i` limb vectors:
- *Fast-V* ($p = 317 dot 2^(628) - 1$, $637$ bits): $N = 13$, $R_(52) = 2^(676)$, $"TOP" = 317 dot 2^4 = "0x13d0"$ ($13$ bits).
- *Rigorous-V* ($p = 41 dot 2^(758) - 1$, $764$ bits): $N = 15$, $R_(52) = 2^(780)$, $"TOP" = 41 dot 2^(30) = "0xa40000000"$ ($36$ bits).

In both cases, $p = "TOP" dot B^(N-1) - 1$, so $-p^(-1) equiv 1 mod B$ and the low $N - 1$ limbs of $p$ are all $B - 1$. At each REDC step $i = 0, dots, N - 1$, the Montgomery quotient digit is simply $q_i = t_i mod B$ (zero multiplication), and adding $q_i dot p = q_i dot "TOP" dot B^(N-1) - q_i$ cancels $t_i$ while touching only two high accumulator lanes (`t[i+N-1]` and `t[i+N]`). Sparse REDC therefore requires only *$2 N$ `vpmadd52` instructions* ($26$ for Fast-V, $30$ for Rigorous-V) instead of $2 N^2$ ($338$ and $450$) for generic Montgomery reduction. Dedicated squaring exploits symmetry to cut multiplication from $364 -> 208$ `vpmadd52` ops (Fast-V) and $480 -> 270$ (Rigorous-V).

== Persistent SIMD 4D-Theta Chains and DHKEM

Keeping the $16$ base-field theta coordinates of each 4D point in two 8-lane `Field` vectors across iterated doublings (`dbl_iter`), Hadamard transforms (`hadamard`), dual evaluations (`eval`), and codomain extraction eliminates repeated `sat64` $arrow.l.r$ radix-$2^(52)$ repacking inside the 4D chain. For the Hadamard transform on inputs $< 2p$, we add a fixed positive bias $+32p$ so every lane remains in $[0, 64p) subset [0, B^N)$ with zero signed overflow and zero dropped top carry. Wrapping MIKE's NIKE in an RFC 9180-style DHKEM (using upstream's prehashed invariant and labeled HKDF-SHA512) removes FO re-encryption from Decaps, halving 4D isogeny work while retaining $320$ B / $384$ B wire totals (note: an explicit IND-CCA proof for that exact wrapper composition remains open beyond MIKE's proved active GapCDH NIKE security).

= Machine-Checked Limb-Bound Proof & Constant-Time Audit

Because `vpmadd52` silently discards bits $52..63$ of its multiplicands, an unverified redundant-limb IFMA implementation risks silent arithmetic corruption on rare inputs. We constructed an automated interval-arithmetic abstract interpreter (`audit/bounds.py`, $614$ lines) mirroring `ifma.c` statement-by-statement and proving four invariants across every operation for both primes: (O1) unsigned accumulators in $[0, 2^(64))$, (O2) signed Hadamard/combine/unpack lanes in $[-2^(63), 2^(63))$, (O3) all `vpmadd52` multiplicands $< 2^(52)$, and (O4) non-negative logical right shifts.

*Verification Results (`74/74` claims hold):*
- *Worst-case accumulators:* Both `mul` and `square` peak at $57$ bits ($< 2^(64)$ with $7$ bits headroom).
- *Closure under 4D chain:* For any inputs $< 64p$ (the Hadamard output bound), REDC output satisfies $< p(1 + 4.61 times 10^(-9)) < 2p$ (Fast-V) and $< p(1 + 4.00 times 10^(-2)) < 2p$ (Rigorous-V), with top limb $< 2^(52)$ ($39$ and $16$ spare bits respectively). One conditional subtraction in `unpack` canonically reduces to $[0, p)$.
- *Adversarial Stress Suite:* `audit/stress.c` verified *$611,710\/611,710$* extreme and random cases (`0`, `1`, $p-1$, $p$, $2p-1$, sign-adversarial Hadamard layouts, aliased outputs, chain lengths $1..100$) with $0$ failures under both Release and ASan+UBSan builds.
- *Bit-Exact Exchange Agreement:* `ref == broadwell == ifma` byte-for-byte on *$64\/64$ Fast-V + $64\/64$ Rigorous-V* full exchanges (each exercising $2$ keygens, $1$ DH round trip, and $1$ FO round trip) plus *$152,760$ live chain checkpoints* ($24,000$ iterated doublings, $116,740$ evaluations, $12,020$ codomains with projective scales).
- *Static & Dynamic Constant-Time Audit:* Disassembly of the full compiled call closure confirms *$0$ `div`/`idiv`* and *$0$ indirect jumps/calls*. Dynamic PC tracing (`audit/ct/pctrace`) across distinct secret keys recorded *exact identical* instruction counts (`52,967,611`), identical PC-hashes (`16a2e21a25826408`), and identical gather/scatter index hashes (`1267f5dbd7d6e0ee` across `53,114` vector memory ops).

= Measured Pinned-Core Benchmarks

Table 1 reports medians of five interleaved run medians on logical CPU 12 of an AMD EPYC 9B45 (Zen 5, KVM, GCC 14.2, `-O3 -DNDEBUG -flto=auto`, `CLOCK_MONOTONIC_RAW`), rotating backend order across runs.

#figure(
  table(
    columns: (auto, auto, auto, auto, auto, auto),
    inset: 5pt,
    align: (left, left, right, right, right, right),
    [*Parameter Set (Wire)*], [*Backend*], [*KeyGen*], [*DH Encaps*], [*DH Decaps*], [*FO Decaps*],
    [Fast-V ($320$ B, $-89.8\%$)], [Reference C], [4.16 ms], [33.28 ms], [29.08 ms], [62.45 ms],
    [Fast-V ($320$ B, $-89.8\%$)], [Upstream Broadwell], [2.67 ms], [20.87 ms], [18.14 ms], [38.98 ms],
    [*Fast-V ($320$ B, $-89.8\%$)*], [*AVX-512 IFMA*], [*2.66 ms*], [*9.05 ms*], [*6.36 ms*], [*15.38 ms*],
    [Rigorous-V ($384$ B, $-87.8\%$)], [Reference C], [9.48 ms], [74.64 ms], [65.14 ms], [139.57 ms],
    [Rigorous-V ($384$ B, $-87.8\%$)], [Upstream Broadwell], [7.51 ms], [51.51 ms], [43.96 ms], [95.44 ms],
    [*Rigorous-V ($384$ B, $-87.8\%$)*], [*AVX-512 IFMA*], [*7.54 ms*], [*21.76 ms*], [*14.20 ms*], [*35.88 ms*],
  ),
  caption: [Pinned single-core EPYC 9B45 timings (5-run medians). Fast-V IFMA ranges: `8.95`--`9.08` ms Encaps, `6.33`--`6.38` ms Decaps (`25/25` timed calls $< 10$ ms). Hot 4D Weil chain cut `17.69` ms $->$ `4.00` ms (`4.42x`).],
)

= Conclusion

By exploiting the natural 8-lane geometry of 4D theta points and sparse Montgomery reduction over $p = "TOP" dot 2^(52(N-1)) - 1$ with AVX-512 IFMA, we bring `FastMIKE-V` ($320$ bytes, $-89.8\%$ vs. ML-KEM-1024) under $10$ ms on both sides (`9.05` ms Encaps, `6.36` ms Decaps) with a machine-checked limb-bound proof and verified constant-time PC traces. The remaining latency sits outside the 4D Weil chain (scalar KeyGen, gluing, and 1D/2D precomputation), pointing directly toward further vectorization to push Rigorous-V ($384$ B) below $10$ ms as well.
