"""Render the four monograph plots. Run with python3 paper/generate_plots.py.

Data sources: the RR-ILRPC v2 verification and benchmark summary, the
Sprint 10A shortening / fill certificates, the MIKE IFMA paper, the
Cobalt-1033 native timing table, and the program's wire surveys.
Coordinates for page furniture are in printer's points from the top left.

Visual system (shared with generate_diagrams.py): near-black ink, two warm
greys, hairline rules, a warm paper tint, and one accent, signal red.
"""
from pathlib import Path

import matplotlib as mpl
mpl.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
from matplotlib.patches import Patch
from matplotlib.ticker import NullLocator
import numpy as np


OUT = Path(__file__).resolve().parent / "figs"
INK, INK2, MUTE = "#141414", "#4a4843", "#78746c"
RULE, RULE2, PAPER = "#d8d3c8", "#b8b2a6", "#f6f3ec"
RED, RED_M, RED_T = "#cc1414", "#e88c8c", "#f9ecec"
DASH = (0, (3.0, 2.4))
DOT = (0, (0.8, 1.8))
STYLE = {
    "font.family": "DejaVu Serif", "font.size": 7, "mathtext.fontset": "dejavuserif",
    "text.color": INK, "axes.labelcolor": INK2, "axes.edgecolor": RULE2,
    "axes.linewidth": 0.65, "axes.spines.top": False, "axes.spines.right": False,
    "xtick.color": INK2, "ytick.color": INK2, "xtick.labelsize": 6.8,
    "ytick.labelsize": 6.8, "xtick.major.size": 2.2, "ytick.major.size": 2.2,
    "xtick.major.width": 0.5, "ytick.major.width": 0.5, "axes.axisbelow": True,
    "grid.color": RULE, "grid.linewidth": 0.5, "grid.linestyle": "-",
    "grid.alpha": 1.0, "legend.framealpha": 1, "legend.facecolor": "white",
    "legend.edgecolor": RULE2, "legend.fancybox": False, "legend.fontsize": 6.7,
    "patch.linewidth": 0, "hatch.linewidth": 0.5,
    "svg.fonttype": "none", "svg.hashsalt": "cat5-monograph-figures",
    "figure.dpi": 220, "savefig.dpi": 220, "figure.facecolor": "white",
}

FAST, RIG = "FastMIKE-V", "RigorousMIKE-V"
RR97, RR103 = "RR-ILRPC-97-89", "RR-ILRPC-103-97"
COBALT, MLKEM = "Cobalt-1033", "ML-KEM-1024"
OURS = {FAST, RIG, RR97, RR103}
# PK, CT (bytes).
WIRE = {
    FAST: (160, 160), RIG: (192, 192), "4D Torus-Lollipop*": (320, 320),
    "POKÉ-V (PKE)": (540, 624), "PIKE-V (PKE)": (551, 808), RR97: (1080, 983),
    RR103: (1249, 1146), COBALT: (1293, 1138), MLKEM: (1568, 1568),
}
# KeyGen, Encaps, Decaps, full exchange, live TCP+GCM RTT (µs); v2 summary §8.
BENCH = {RR103: (104.4, 13.7, 270.9, 391.1, 434.9),
         RR97: (82.9, 12.3, 98.6, 193.9, 228.4),
         MLKEM: (51.9, 50.4, 45.3, 147.7, 189.2)}
COBALT_DEC = 79.1
# dudect max |t| over 101 tests, 10M measurements per pair (v2 summary §7).
PAIRS = ("bit-flip\ninvalid", "all-zero\nCT", "forced\nδ = 1", "forced\nδ = 2",
         "forced\nδ = 3", "fixed vs.\nrandom key")
DUDECT = {RR103: (2.652, 2.249, 1.526, 3.414, 2.146, 1.423),
          RR97: (3.173, 0.697, 1.532, 1.205, None, 0.814)}
# Reference C, upstream Broadwell, eight-way IFMA (ms).
MIKE = {
    (FAST, "DH Enc"): (33.28, 20.87, 9.05), (FAST, "DH Dec"): (29.08, 18.14, 6.36),
    (FAST, "FO Dec"): (62.45, 38.98, 15.38), (RIG, "DH Enc"): (74.64, 51.51, 21.76),
    (RIG, "DH Dec"): (65.14, 43.96, 14.20),
}
# Sprint 10A: exact worst-case dim S'_8(A) over all coordinate sets, a = 0..8.
WORST = {5: (45, 9, 1, 0, 0, 0, 0, 0, 0),
         7: (3003, 1287, 495, 165, 45, 9, 1, 0, 0),
         11: (277530, 161370, 84810, 37818, 13222, 3080, 374, 11, 0),
         13: (1232803, 752895, 413127, 190476, 67652, 15717, 1794, 13, 0)}
# Sprint 10A: proved differential fill upper bound at (103,97), max over b = 1..10.
FILL_103_97 = (0.8201, 0.8256, 0.8320, 0.8383, 0.8456, 0.8529, 0.8614, 0.8700, 0.8800)
FILL_SOURCE_MAX = 0.992462     # source-space-only bound, max over all 2,520 cells
FILL_DIFF_MAX = 0.909333       # differential bound, max over all 2,520 cells, (89,103,8,10)


def total(name):
    pk, ct = WIRE[name]
    return pk + ct


def fraction(fig, x, y):
    w, h = fig.get_size_inches() * 72
    return x / w, 1 - y / h


def label(fig, x, y, string, size=7, **kw):
    kw.setdefault("color", INK)
    return fig.text(*fraction(fig, x, y), string, fontsize=size, va="center", **kw)


def rule(fig, x1, x2, y, color=RULE2, lw=0.65):
    a, b = fraction(fig, x1, y), fraction(fig, x2, y)
    fig.add_artist(Line2D((a[0], b[0]), (a[1], b[1]), transform=fig.transFigure,
                          color=color, linewidth=lw))


def page(height, title, panels, split=260):
    fig = plt.figure(figsize=(7, height))
    fig.set_label(title)
    label(fig, 8, 11, title, 10.5, weight="bold")
    rule(fig, 8, 496, 22, INK, 0.8)
    for x, letter, heading in zip((8, split), ("(a)", "(b)"), panels):
        label(fig, x, 33, letter, 8.7, color=RED, weight="bold")
        label(fig, x + 17, 33, heading, 8.7, weight="bold")
    return fig


def axes(fig, left, top, right, bottom, grid="y"):
    x, y = fraction(fig, left, bottom)
    r, t = fraction(fig, right, top)
    ax = fig.add_axes((x, y, r - x, t - y))
    if grid:
        ax.grid(axis=grid)
    return ax


def key(fig, x, y, handles, columns=None):
    leg = fig.legend(handles=handles, loc="upper left", bbox_to_anchor=fraction(fig, x, y),
                     ncol=columns or len(handles), borderaxespad=0, borderpad=0.42,
                     handlelength=1.4, handletextpad=0.5, columnspacing=1.15,
                     frameon=False)
    return leg


def patch(name, color, edge=None):
    return Patch(facecolor=color, edgecolor=edge or color, linewidth=0.5 if edge else 0,
                 label=name)


def landscape():
    fig = page(3.35, "NIST Category 5 Wire Size vs. Latency Landscape",
               ("Public key and ciphertext", "Measured decapsulation frontier"), 264)
    ax = axes(fig, 93, 57, 185, 196, grid="x")
    names = sorted(WIRE, key=total)
    ax.set(xlim=(0, 3200), ylim=(len(names) - 0.5, -0.5), yticks=[],
           xticks=[0, 1500, 3000], xticklabels=["0", "1,500", "3,000"])
    ax.spines["left"].set_visible(False)
    ax.tick_params(axis="x", pad=2)
    ax.axvline(500, color=MUTE, ls=DOT, lw=0.8)
    ax.axvline(1500, color=INK2, ls=DASH, lw=0.65)
    label(fig, 8, 47, "Scheme / PK + CT (B)", 6.8, color=MUTE)
    label(fig, 93, 47, "PK + CT bytes", 6.8, color=MUTE)
    label(fig, 210, 47, "Total B", 6.8, ha="right", color=MUTE)
    label(fig, 254, 47, "Change", 6.8, ha="right", color=MUTE)
    for i, name in enumerate(names):
        pk, ct = WIRE[name]
        y = 57 + (i + 0.5) * 139 / len(names)
        ours = name in OURS
        c1, c2 = (RED, RED_M) if ours else (INK2, RULE2)
        ax.barh(i, pk, 0.52, color=c1, zorder=3)
        ax.barh(i, ct, 0.52, left=pk, color=c2, zorder=3)
        weight = "bold" if name in (RR97, RR103) else "normal"
        label(fig, 8, y - 3.6, name + (" (prior)" if name == COBALT else ""), 6.9,
              weight=weight)
        label(fig, 8, y + 3.9, f"{pk:,} + {ct:,}", 6.1, color=MUTE)
        label(fig, 210, y, f"{total(name):,}", 7.1, ha="right", weight=weight)
        change = 100 * (1 - total(name) / total(MLKEM))
        label(fig, 254, y, f"−{change:.1f}%" if change else "baseline",
              6.9, ha="right", color=RED if name in (RR97, RR103) else INK2)
    rule(fig, 8, 254, 212, RULE)
    label(fig, 8, 220, "500 B moonshot target (dotted)", 6.7, color=MUTE)
    label(fig, 123, 220, "1,500 B Ethernet MTU (dashed)", 6.7, color=INK2)
    label(fig, 8, 232, "Red: this work.  *4D wire estimate overlaps prior art.", 6.7,
          color=MUTE)

    ax = axes(fig, 291, 53, 492, 183, grid="both")
    ax.set(xscale="log", yscale="log", xlim=(245, 3900), ylim=(28, 85000))
    ax.xaxis.set_minor_locator(NullLocator())
    ax.yaxis.set_minor_locator(NullLocator())
    ax.set_xticks([320, 1000, 2000, 3136], ["320", "1,000", "2,000", "3,136"])
    ax.set_yticks([50, 100, 1000, 10000], ["50", "100", "1,000", "10,000"])
    ax.set_xlabel("Total wire size (B, log scale)", labelpad=3)
    label(fig, 270, 46, "Single-core EPYC 9B45 · decaps latency (µs, log scale)", 6.8,
          color=MUTE)
    ax.axvline(total(MLKEM), color=RULE2, lw=0.65, ls=DASH)
    mlkem_dec = BENCH[MLKEM][2]
    # Rings identify the nondominated measured points in (wire, latency).
    for name, value in [(FAST, MIKE[FAST, "DH Dec"][2] * 1000), (RR97, BENCH[RR97][2]),
                        (COBALT, COBALT_DEC), (MLKEM, mlkem_dec)]:
        ax.scatter(total(name), value, s=62, facecolors="none", edgecolors=INK2,
                   lw=0.6, zorder=3)
    for name, marker, value, caption, offset in [
        (RR97, "D", BENCH[RR97][2], "97-89 · CT-2   98.6", (-78, 9)),
        (RR103, "D", BENCH[RR103][2], "103-97 · CT-3   270.9", (-92, 8)),
        (COBALT, "s", COBALT_DEC, "Cobalt-1033   79.1", (-80, -1)),
        (MLKEM, "s", mlkem_dec, "ML-KEM-1024   45.3", (-84, -6)),
    ]:
        c = RED if name in OURS else INK
        ax.plot(total(name), value, marker=marker, color=c, ms=3.8, zorder=4, lw=0)
        ax.annotate(caption, (total(name), value), offset, textcoords="offset points",
                    va="center", fontsize=6.6, color=c,
                    arrowprops=dict(arrowstyle="-", lw=0.45, color=RULE2))
    # Before/after arrows keep every backend at its actual wire coordinate.
    for name, backends in [(FAST, (0, 1)), (RIG, (1,))]:
        x = total(name)
        times = np.array(MIKE[name, "DH Dec"]) * 1000
        for i in backends:
            ax.annotate("", (x, times[2]), (x, times[i]),
                        arrowprops=dict(arrowstyle="-|>", color=RED, lw=0.7,
                                        shrinkA=1.8, shrinkB=3,
                                        connectionstyle=f"arc3,rad={0.45 if i == 0 else 0}"))
            ax.plot(x, times[i], "^", color=INK2, mfc="white", mew=0.6, ms=4, zorder=4)
        ax.plot(x, times[2], "^", color=RED, ms=4.4, zorder=4)
    for name, i, backend, ytext in [
        (RIG, 1, "Rigorous · Broadwell", 55000), (FAST, 0, "Fast · Ref C", 30700),
        (FAST, 1, "Fast · Broadwell", 16500), (RIG, 2, "Rigorous · IFMA DH", 9050),
        (FAST, 2, "Fast · IFMA DH", 4850),
    ]:
        latency = round(MIKE[name, "DH Dec"][i] * 1000)
        ax.annotate(f"{backend}   {latency:,}", (total(name), latency), (500, ytext),
                    va="center", fontsize=6.4, color=RED if i == 2 else INK2,
                    arrowprops=dict(arrowstyle="-", color=RULE2, lw=0.45, shrinkA=1.5,
                                    shrinkB=3))
    handles = [Line2D([], [], ls="none", marker=s, color=INK2, markersize=4, label=t)
               for s, t in [("s", "Lattice"), ("D", "Rank-metric"), ("^", "Isogeny")]]
    key(fig, 272, 208, handles)
    label(fig, 272, 232, "Rings: Pareto points.  Red: this work (CT-FO / IFMA DH).", 6.6,
          color=MUTE)
    return fig


def koszul():
    fig = page(3.3, "Ideal-Code Support-Minors Koszul Kernel: Proved Worst Cases",
               ("Exact worst-case dim S′₈(A)", "Proved fill upper bound at (103, 97)"), 262)
    ax = axes(fig, 46, 58, 238, 160)
    ax.set_yscale("symlog", linthresh=1, linscale=0.45)
    ax.set(xlim=(-0.35, 8.35), ylim=(0, 4e6), xticks=range(9))
    ax.set_yticks([0, 1, 10, 100, 1e3, 1e4, 1e5, 1e6],
                  ["0", "1", "10", "10²", "10³", "10⁴", "10⁵", "10⁶"])
    ax.yaxis.set_minor_locator(NullLocator())
    ax.set_xlabel("Deleted coordinates, a   (exterior degree j = 8)", labelpad=3)
    label(fig, 8, 48, "dim, maximum over every coordinate set A with |A| = a", 6.8, color=MUTE)
    styles = {5: (RULE2, "o", "white"), 7: (MUTE, "s", "white"),
              11: (INK2, "^", INK2), 13: (INK, "D", INK)}
    handles = []
    for n, vals in WORST.items():
        c, m, fc = styles[n]
        ax.plot(range(9), vals, color=c, lw=0.85, marker=m, ms=3.2, mfc=fc, mec=c,
                mew=0.6, zorder=3)
        handles.append(Line2D([], [], color=c, lw=0.85, marker=m, ms=3.2, mfc=fc, mec=c,
                              mew=0.6, label=f"n = {n}"))
    ax.legend(handles=handles, loc="upper right", frameon=False, ncol=2, fontsize=6.4,
              handlelength=1.8, columnspacing=1.0, borderaxespad=0.2)
    ax.scatter(7, 12, s=70, facecolors="none", edgecolors=RED, lw=0.8, zorder=5)
    ax.annotate("11 and 13 at a = 7", (7, 12), (2.3, 2.2), textcoords="data",
                fontsize=6.6, color=RED, ha="left", va="center",
                arrowprops=dict(arrowstyle="-", lw=0.45, color=RED, shrinkB=4))
    label(fig, 8, 188, "1,452 exact maxima (n = 5, 7, 11, 13; every coordinate-set size, "
          "degrees 2…2n),", 6.6, color=INK2)
    label(fig, 8, 198, "certified by matroid-union rank bounds that meet an explicit witness "
          "in every cell.", 6.6, color=INK2)

    ax = axes(fig, 290, 62, 494, 160)
    ax.set(xlim=(-0.6, 8.6), ylim=(0.70, 1.05), xticks=range(9),
           yticks=[0.70, 0.80, 0.90, 1.00])
    ax.set_xlabel("Deleted coordinates, a   (max over b = 1…10)", labelpad=3)
    label(fig, 262, 48, "Fill ratio  (N + κ) / (M − 1)  of the degree-b Macaulay system", 6.8,
          color=MUTE)
    ax.axhline(1.0, color=RED, lw=0.85, ls=DASH)
    ax.text(8.55, 1.012, "solving threshold 1.0", color=RED, ha="right", fontsize=6.6)
    ax.axhline(FILL_SOURCE_MAX, color=INK2, lw=0.6, ls=DOT)
    ax.text(-0.5, FILL_SOURCE_MAX - 0.013, f"source-only bound, grid max {FILL_SOURCE_MAX:.4f}",
            color=INK2, fontsize=6.2, va="top")
    ax.axhline(FILL_DIFF_MAX, color=MUTE, lw=0.6, ls=DOT)
    ax.text(-0.5, FILL_DIFF_MAX - 0.010, f"differential bound, grid max {FILL_DIFF_MAX:.4f}",
            color=MUTE, fontsize=6.2, va="top")
    ax.plot(range(9), FILL_103_97, color=INK2, lw=0.7, zorder=3)
    ax.plot(range(9), FILL_103_97, ls="none", marker="o", ms=3.6, color=INK, zorder=4)
    for a, v in enumerate(FILL_103_97):
        ax.text(a, v - 0.012, f"{v:.4f}"[1:], ha="center", va="top", fontsize=5.9, color=INK)
    rule(fig, 8, 496, 210, RULE)
    label(fig, 8, 219, "Production grid: 0 / 2,520 cells reach 1, for every coordinate choice, "
          "28 admissible (n, m), 0 ≤ a ≤ 8, 1 ≤ b ≤ 10.", 6.6)
    label(fig, 8, 230, "Small-field witness (n, r, a) = (7, 4, 3): {0,1,5} has exactly 7 singular "
          "Moore minors, so dim S′₄(3) = 7; {0,1,2} has none.", 6.6, color=INK2)
    return fig


def rr_benchmark():
    fig = page(3.2, "RR-ILRPC v2 Constant-Time Performance & 10M-Sample dudect Audit",
               ("Pinned EPYC 9B45 timings (7-run medians)", "Full Decaps timing audit"))
    key(fig, 8, 44, [patch("103-97 · CT-3", RED), patch("97-89 · CT-2", RED_M),
                     patch("ML-KEM-1024", INK2)])
    ax = axes(fig, 61, 66, 242, 184, grid="x")
    ax.set(xlim=(0, 500), ylim=(4.62, -0.62), yticks=range(5),
           yticklabels=["KeyGen", "Encaps", "Decaps", "Exchange", "TCP+GCM"])
    ax.set_xticks([0, 100, 200, 300, 400])
    ax.tick_params(axis="y", length=0)
    ax.set_xlabel("Latency (µs)", labelpad=3)
    for row in range(5):
        for j, (name, c) in enumerate([(RR103, RED), (RR97, RED_M), (MLKEM, INK2)]):
            value = BENCH[name][row]
            y = row + (j - 1) * 0.29
            ax.barh(y, value, 0.25, color=c, zorder=3)
            ax.annotate(f"{value:.1f}", (value, y), (2.5, 0), textcoords="offset points",
                        va="center", fontsize=6.1, color=INK)
    label(fig, 8, 210, "ML-KEM-1024 is OpenSSL 3.5.10 on the same pinned core.", 6.7,
          color=INK2)
    label(fig, 8, 220, "TCP+GCM: live loopback RTT with AES-256-GCM.", 6.7, color=INK2)

    label(fig, 262, 47, "10,000,000 measurements per pair · max |t| over 101 tests", 6.8,
          color=MUTE)
    ax = axes(fig, 276, 62, 496, 184)
    ax.set(xlim=(-0.55, 5.55), ylim=(0, 5.0), yticks=[0, 1, 2, 3, 4, 5])
    ax.set_xticks(range(6), PAIRS, fontsize=6.1)
    ax.tick_params(axis="x", length=0)
    ax.axhline(4.5, color=INK, ls=DASH, lw=0.75)
    ax.text(5.5, 4.6, "rejection threshold |t| = 4.5", ha="right", fontsize=6.6, color=INK)
    for j, (name, c) in enumerate([(RR103, RED), (RR97, RED_M)]):
        for i, v in enumerate(DUDECT[name]):
            x = i + (j - 0.5) * 0.40
            if v is None:
                ax.text(x, 0.08, "n/a", ha="center", va="bottom", fontsize=5.6,
                        color=MUTE, rotation=90)
                continue
            ax.bar(x, v, 0.34, color=c, zorder=3)
            ax.text(x, v + 0.08, f"{v:.2f}", ha="center", va="bottom", fontsize=5.5)
    label(fig, 262, 210, "Valid ciphertexts vs. each class (last: key classes).", 6.7,
          color=INK2)
    label(fig, 262, 220, "262,144 fresh inputs per class · 0 wrong outputs.", 6.7,
          color=INK2)
    return fig


def mike_benchmark():
    fig = page(3.15, "MIKE-V AVX-512 IFMA Pinned-Core Latency & Machine-Checked Limb Headroom",
               ("Pinned Zen-5 EPYC 9B45 latency", "Machine-checked limb bounds"), 277)
    key(fig, 8, 45, [patch("Reference C", "white", RULE2), patch("Upstream Broadwell", RULE2),
                     patch("8-way IFMA", RED)])
    ax = axes(fig, 38, 77, 264, 151)
    ax.set(xlim=(-0.5, 4.5), ylim=(0, 80), yticks=[0, 20, 40, 60, 80])
    label(fig, 8, 68, "ms", color=MUTE)
    ax.set_xticks(range(5), [op for _, op in MIKE])
    ax.tick_params(axis="x", length=0)
    ax.axvline(2.5, color=RULE2, lw=0.6)
    for i, values in enumerate(MIKE.values()):
        for j, v in enumerate(values):
            x = i + (j - 1) * 0.235
            if j == 0:
                ax.bar(x, v, 0.21, color="white", edgecolor=INK2, linewidth=0.55, zorder=3)
            else:
                ax.bar(x, v, 0.21, color=(None, RULE2, RED)[j], zorder=3)
    ax.axhline(10, color=INK, lw=0.7, ls=DASH)
    ax.annotate("10 ms", (-0.5, 10), (-4, 0), textcoords="offset points", ha="right",
                va="center", color=INK, fontsize=6.5)
    label(fig, 106, 69, "Fast-V (320 B)", ha="center", size=7.2)
    label(fig, 216, 69, "Rigorous-V (384 B)", ha="center", size=7.2)
    # Exact cell values share their columns with the operation labels above.
    for j, (backend, c) in enumerate([("Ref C", INK2), ("Broadwell", INK2), ("IFMA", RED)]):
        y = 173 + 10 * j
        label(fig, 8, y, backend, 6.5, color=c)
        for i, vals in enumerate(MIKE.values()):
            label(fig, 38 + (i + 0.5) * 226 / 5, y, f"{vals[j]:.2f}", 6.7, ha="center",
                  color=RED if j == 2 else INK)
    rule(fig, 8, 264, 201, RULE)
    label(fig, 8, 210, "DH Dec vs. Broadwell   ·   Fast 2.85×   ·   Rigorous 3.10×", 7)
    label(fig, 8, 220, "Hot 4D chain   ·   4.42× faster than Broadwell", 7, color=RED)

    label(fig, 277, 52, "audit/bounds.py   ·   74/74 checks passed", 7.3, color=RED)
    ax = axes(fig, 280, 62, 495, 151, grid="x")
    ax.set(xlim=(0, 68), ylim=(-0.7, 2.72), yticks=[], xticks=[0, 16, 32, 48, 64])
    ax.spines["left"].set_visible(False)
    ax.set_xlabel("Bit width", labelpad=2)
    for y, (name, used, cap) in zip([2, 1, 0], [
        ("mul / square accumulator", 57, 64), ("Fast-V TOP limb (N = 13)", 13, 52),
        ("Rigorous-V TOP limb (N = 15)", 36, 52),
    ]):
        ax.text(0, y + 0.33, name, va="bottom", fontsize=6.9)
        ax.text(cap, y + 0.33, f"{cap}-bit ceiling", ha="right", va="bottom", fontsize=6.4,
                color=MUTE)
        ax.barh(y, used, 0.46, color=INK2, zorder=3)
        ax.barh(y, cap - used, 0.46, left=used, color=PAPER, edgecolor=RULE2,
                linewidth=0.5, zorder=3)
        ax.plot([cap, cap], [y - 0.3, y + 0.3], color=RED, lw=0.9, zorder=4)
        ax.text(used / 2, y, f"{used}", color="white", ha="center", va="center", fontsize=7.1,
                zorder=5)
        ax.text((used + cap) / 2, y, f"{cap - used}", ha="center", va="center", fontsize=7.1,
                zorder=5)
    key(fig, 277, 175, [patch("Peak width", INK2), patch("Spare bits", PAPER, RULE2),
                        Line2D([], [], color=RED, lw=0.9, label="Ceiling")])
    rule(fig, 277, 496, 197, RULE)
    label(fig, 277, 207, "Post-REDC bounds (rounded)   ·   ceiling 2p", 7.15, weight="bold")
    label(fig, 277, 219, "Fast-V ≈ 1.000000005 p   ·   Rigorous-V ≈ 1.040 p", 7.0)
    return fig


def main():
    OUT.mkdir(exist_ok=True)
    with mpl.rc_context(STYLE):
        for stem, build in [
            ("fig1_cat5_landscape", landscape), ("fig4_koszul_kernel", koszul),
            ("fig5_rr_ilrpc_bench", rr_benchmark), ("fig7_mike_ifma_bench", mike_benchmark),
        ]:
            fig = build()
            fig.savefig(OUT / f"{stem}.svg", metadata={"Date": None, "Title": fig.get_label()})
            fig.savefig(OUT / f"{stem}.png", dpi=220, metadata={"Title": fig.get_label()})
            plt.close(fig)
            print(f"{stem}: written")


if __name__ == "__main__":
    main()
