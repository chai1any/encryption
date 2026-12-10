"""Render the four monograph figures. Run with python3 paper/generate_plots.py.

Data sources: the RR-ILRPC and MIKE IFMA papers, the round-five hardening
report, the Cobalt-1033 native timing table, and the program's wire surveys.
Coordinates for page furniture are in printer's points from the top left.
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
NAVY, SKY = "#1a4d8f", "#6ba3d6"
GREEN, MINT = "#2d7a46", "#7cc293"
RED, OCHRE = "#b83a2d", "#b86b11"
SLATE, LIGHT = "#5a6577", "#b8c2cc"
INK = "#202936"
DASH = (0, (3.2, 2.5))
STYLE = {
    "font.family": "DejaVu Serif", "font.size": 7, "mathtext.fontset": "dejavuserif",
    "text.color": INK, "axes.labelcolor": INK, "axes.edgecolor": LIGHT,
    "axes.linewidth": 0.55, "axes.spines.top": False, "axes.spines.right": False,
    "xtick.color": SLATE, "ytick.color": SLATE, "xtick.labelsize": 6.8,
    "ytick.labelsize": 6.8, "xtick.major.size": 2.4, "ytick.major.size": 2.4,
    "xtick.major.width": 0.5, "ytick.major.width": 0.5, "axes.axisbelow": True,
    "grid.color": LIGHT, "grid.linewidth": 0.55, "grid.linestyle": ":",
    "grid.alpha": 0.85, "legend.framealpha": 1, "legend.facecolor": "white",
    "legend.edgecolor": LIGHT, "legend.fancybox": False, "legend.fontsize": 6.7,
    "svg.fonttype": "none", "svg.hashsalt": "cat5-monograph-figures",
    "figure.dpi": 220, "savefig.dpi": 220, "figure.facecolor": "white",
}

FAST, RIG = "FastMIKE-V", "RigorousMIKE-V"
RR83, RR103 = "RR-ILRPC-83-89", "RR-ILRPC-103-89"
COBALT, MLKEM = "Cobalt-1033", "ML-KEM-1024"
WIRE = {
    FAST: (160, 160, GREEN), RIG: (192, 192, GREEN),
    "4D Torus-Lollipop*": (320, 320, OCHRE), "POKÉ-V (PKE)": (540, 624, OCHRE),
    "PIKE-V (PKE)": (551, 808, OCHRE), RR83: (924, 841, NAVY),
    RR103: (1146, 1043, NAVY), COBALT: (1293, 1138, SLATE), MLKEM: (1568, 1568, LIGHT),
}
# KeyGen, Encaps, CT-FO Decaps, full exchange, live TCP+GCM RTT (µs).
RR = {RR83: (73.5, 10.8, 152.9, 237.3, 320.3), RR103: (109.7, 13.5, 158.2, 281.7, 325.8)}
MLKEM_DEC = 48.2
OPENSSL_RTT = 251.1
DUDECT = {RR83: (1.85, 1.27, 1.70, 1.75), RR103: (2.63, 1.19, 3.32, 2.89)}
# Reference C, upstream Broadwell, eight-way IFMA (ms).
MIKE = {
    (FAST, "DH Enc"): (33.28, 20.87, 9.05), (FAST, "DH Dec"): (29.08, 18.14, 6.36),
    (FAST, "FO Dec"): (62.45, 38.98, 15.38), (RIG, "DH Enc"): (74.64, 51.51, 21.76),
    (RIG, "DH Dec"): (65.14, 43.96, 14.20),
}
SHARES = ((22.0, 16.6, 11.0, 5.9, 2.4, 0.6, 0.1, 0.0),
          (19.2, 14.4, 9.5, 5.1, 2.0, 0.5, 0.1, 0.0))


def total(name):
    pk, ct, _ = WIRE[name]
    return pk + ct


def fraction(fig, x, y):
    w, h = fig.get_size_inches() * 72
    return x / w, 1 - y / h


def label(fig, x, y, string, size=7, **kw):
    return fig.text(*fraction(fig, x, y), string, fontsize=size, va="center", **kw)


def rule(fig, x1, x2, y):
    a, b = fraction(fig, x1, y), fraction(fig, x2, y)
    fig.add_artist(Line2D((a[0], b[0]), (a[1], b[1]), transform=fig.transFigure,
                          color=LIGHT, linewidth=0.55))


def page(height, title, panels, split=260):
    fig = plt.figure(figsize=(7, height))
    fig.set_label(title)
    label(fig, 8, 11, title, 10.5, weight="bold")
    rule(fig, 8, 496, 22)
    for x, letter, heading in zip((8, split), ("(a)", "(b)"), panels):
        label(fig, x, 33, letter, 8.7, color=SLATE)
        label(fig, x + 17, 33, heading, 8.7, weight="bold")
    return fig


def axes(fig, left, top, right, bottom, grid="y"):
    x, y = fraction(fig, left, bottom)
    r, t = fraction(fig, right, top)
    ax = fig.add_axes((x, y, r - x, t - y))
    ax.grid(axis=grid)
    return ax


def key(fig, x, y, handles, columns=None):
    leg = fig.legend(handles=handles, loc="upper left", bbox_to_anchor=fraction(fig, x, y),
                     ncol=columns or len(handles), borderaxespad=0, borderpad=0.42,
                     handlelength=1.4, handletextpad=0.5, columnspacing=1.15)
    leg.get_frame().set_linewidth(0.5)


def patch(name, color):
    return Patch(facecolor=color, label=name)


def landscape():
    fig = page(3.35, "NIST Category 5 Wire Size vs. Latency Landscape",
               ("Public key and ciphertext", "Measured decapsulation frontier"), 264)
    ax = axes(fig, 93, 57, 185, 196, grid="x")
    names = sorted(WIRE, key=total)
    ax.set(xlim=(0, 3200), ylim=(len(names) - 0.5, -0.5), yticks=[],
           xticks=[0, 1500, 3000], xticklabels=["0", "1,500", "3,000"])
    ax.spines["left"].set_visible(False)
    ax.tick_params(axis="x", pad=2)
    for x, color in [(500, OCHRE), (1500, RED)]:
        ax.axvline(x, color=color, ls=DASH, lw=0.85)
    label(fig, 8, 47, "Scheme / PK + CT (B)", 6.8, color=SLATE)
    label(fig, 93, 47, "Stacked bytes", 6.8, color=SLATE)
    label(fig, 210, 47, "Total B", 6.8, ha="right", color=SLATE)
    label(fig, 254, 47, "Change", 6.8, ha="right", color=SLATE)
    for i, name in enumerate(names):
        pk, ct, base = WIRE[name]
        y = 57 + (i + 0.5) * 139 / len(names)
        secondary = {GREEN: MINT, NAVY: SKY, SLATE: LIGHT}.get(base, base)
        ax.barh(i, pk, 0.55, color=base, zorder=3)
        ax.barh(i, ct, 0.55, left=pk, color=secondary,
                alpha=0.48 if secondary == base else 1, zorder=3)
        label(fig, 8, y - 3.6, name + (" (prior)" if name == COBALT else ""), 6.9)
        label(fig, 8, y + 3.9, f"{pk:,} + {ct:,}", 6.1, color=SLATE)
        label(fig, 210, y, f"{total(name):,}", 7.1, ha="right")
        change = 100 * (1 - total(name) / total(MLKEM))
        label(fig, 254, y, f"−{change:.1f}%" if change else "baseline",
              6.9, ha="right", color=SLATE)
    rule(fig, 8, 254, 212)
    label(fig, 8, 220, "500 B   Moonshot target", 6.7, color=OCHRE)
    label(fig, 123, 220, "1,500 B   Ethernet MTU", 6.7, color=RED)
    label(fig, 8, 232, "*4D wire estimate overlaps prior art.", 6.7, color=SLATE)

    ax = axes(fig, 291, 53, 492, 183)
    ax.set(xscale="log", yscale="log", xlim=(245, 3900), ylim=(32, 85000))
    ax.xaxis.set_minor_locator(NullLocator())
    ax.yaxis.set_minor_locator(NullLocator())
    ax.set_xticks([320, 1000, 2000, 3136], ["320", "1,000", "2,000", "3,136"])
    ax.set_yticks([50, 100, 1000, 10000], ["50", "100", "1,000", "10,000"])
    ax.set_xlabel("Total wire size (B, log scale)", labelpad=3)
    label(fig, 270, 46, "Single-core EPYC 9B45 · latency (µs, log scale)", 6.8, color=SLATE)
    ax.axvline(total(MLKEM), color=LIGHT, lw=0.8, ls=DASH)
    # Rings identify the nondominated measured CT-FO / DH / native points.
    for name, value in [(FAST, MIKE[FAST, "DH Dec"][2] * 1000),
                        (RR83, RR[RR83][2]), (COBALT, 79.1), (MLKEM, MLKEM_DEC)]:
        ax.scatter(total(name), value, s=66, facecolors="white", edgecolors=SLATE,
                   lw=0.65, zorder=3)
    for name, marker, value, caption, offset in [
        (RR83, "D", RR[RR83][2], "83-89   152.9", (-58, 5)),
        (RR103, "D", RR[RR103][2], "103-89   158.2", (-44, 17)),
        (COBALT, "s", 79.1, "Cobalt-1033   79.1", (-76, 2)),
        (MLKEM, "s", MLKEM_DEC, "ML-KEM-1024   48.2", (-84, -4)),
    ]:
        c = SLATE if name == MLKEM else WIRE[name][2]
        ax.plot(total(name), value, marker=marker, color=c, ms=3.9, zorder=4)
        ax.annotate(caption, (total(name), value), offset, textcoords="offset points",
                    va="center", fontsize=6.6, color=c,
                    arrowprops=dict(arrowstyle="-", lw=0.5, color=SLATE))
    # Before/after arrows keep every backend at its actual wire coordinate.
    for name, backends in [(FAST, (0, 1)), (RIG, (1,))]:
        x = total(name)
        times = np.array(MIKE[name, "DH Dec"]) * 1000
        for i in backends:
            ax.annotate("", (x, times[2]), (x, times[i]),
                        arrowprops=dict(arrowstyle="-|>", color=GREEN, lw=0.8,
                                        shrinkA=1.8, shrinkB=3,
                                        connectionstyle=f"arc3,rad={0.45 if i == 0 else 0}"))
            ax.plot(x, times[i], "^", color=SLATE, mfc="white", ms=4, zorder=4)
        ax.plot(x, times[2], "^", color=GREEN, ms=4.5, zorder=4)
    for name, i, backend, ytext in [
        (RIG, 1, "Rigorous · Broadwell", 55000), (FAST, 0, "Fast · Ref C", 30700),
        (FAST, 1, "Fast · Broadwell", 16500), (RIG, 2, "Rigorous · IFMA DH", 9050),
        (FAST, 2, "Fast · IFMA DH", 4850),
    ]:
        latency = round(MIKE[name, "DH Dec"][i] * 1000)
        ax.annotate(f"{backend}   {latency:,}", (total(name), latency), (500, ytext),
                    va="center", fontsize=6.4, color=GREEN if i == 2 else SLATE,
                    arrowprops=dict(arrowstyle="-", color=LIGHT, lw=0.5, shrinkA=1.5, shrinkB=3))
    handles = [Line2D([], [], ls="none", marker=s, color=c, markersize=4, label=t)
               for s, c, t in [("s", SLATE, "Lattice"), ("D", NAVY, "Rank-metric"),
                               ("^", GREEN, "Isogeny")]]
    key(fig, 272, 210, handles)
    label(fig, 272, 232, "Rings mark Pareto points. RR-ILRPC uses CT-FO.", 6.6, color=SLATE)
    return fig


def koszul():
    fig = page(3.1, "Ideal-Code Support-Minors Koszul Kernel & DFR Calibration",
               ("Share of the MaxMinors kernel", "Fill ratio against the solving threshold"))
    ax = axes(fig, 50, 61, 241, 148)
    ax.set(xlim=(-0.25, 7.5), ylim=(-1.2, 24), xticks=range(8), yticks=[0, 5, 10, 15, 20])
    label(fig, 8, 48, "Kernel share (%)", color=SLATE)
    ax.axvspan(7, 7.5, color=LIGHT, alpha=0.28)
    ax.axvline(7, lw=0.85, ls=DASH, color=SLATE)
    for values, c, m, ls in zip(SHARES, (NAVY, SKY), ("o", "s"), ("-", "--")):
        ax.plot(range(8), values, marker=m, color=c, ls=ls, lw=1.25, ms=3.8,
                markerfacecolor="white" if m == "s" else c)
    ax.text(1.75, 21.4, r"Generic $S'_r(a) = 0$ for $a \geq r - 1 = 7$", fontsize=6.8)
    ax.text(1.75, 17.2, "16,230 sampled prime-n (see §4.4)", fontsize=6.4, color=SLATE)
    ax.set_xlabel("Hybrid guesses, a", labelpad=3)
    for row, (name, values) in enumerate(zip(("(83,89)", "(97,89)"), SHARES)):
        y = 182 + 12 * row
        label(fig, 9, y, name, 6.9)
        for j, v in enumerate(values):
            label(fig, 50 + 191 * (j + 0.25) / 7.75, y, f"{v:.1f}", 6.7, ha="center")
        fig.add_artist(Line2D([0.084], [fraction(fig, 0, y)[1]], transform=fig.transFigure,
                              marker=("o", "s")[row], mec=(NAVY, SKY)[row],
                              mfc=(NAVY, "white")[row], ms=3.8, ls="none"))
    ax = axes(fig, 284, 64, 495, 160)
    ax.set(xlim=(-0.5, 2.5), ylim=(0, 1.30), yticks=[0, 0.4, 0.8, 1.2])
    ax.set_xticks(range(3), ["Toy (3,7,13)\na = 0, b = 1", "(83,89)\na ≤ 6 max.", "(97,89)\na ≤ 6 max."])
    label(fig, 260, 48, r"Solving fill ratio   $(N_b + \kappa_b)/(M_b - 1)$", 7, color=SLATE)
    ax.axhline(1, ls=DASH, color=RED, lw=0.85)
    ax.text(2.47, 1.05, "Solving threshold 1.0", color=RED, ha="right", fontsize=6.8)
    groups = [(0.78, 1.14), (0.772, 0.795, 0.955), (0.775, 0.794, 0.935)]
    for i, vals in enumerate(groups):
        for j, value in enumerate(vals):
            c = (SKY, NAVY, LIGHT)[j]
            x = i + (j - (len(vals) - 1) / 2) * 0.29
            ax.bar(x, value, 0.24, color=RED if value > 1 else c)
            ax.text(x, value - 0.065, f"{value:.{2 if i == 0 else 3}f}", va="top",
                    ha="center", rotation=90, fontsize=7,
                    color="white" if j == 1 else INK)
    key(fig, 265, 183, [patch("Generic", SKY), patch("Ideal + Koszul¹", NAVY),
                         patch("Trivial bound", LIGHT)])
    label(fig, 260, 204, "¹Toy solves one degree early. Cat 5 includes the allowance.", 6.6)
    rule(fig, 8, 496, 211)
    label(fig, 8, 218, "DFR calibration at (97,89)   ·   Modeled failure rate $2^{-146.2}$   ·   426,200 forced-defect ciphertexts recovered.", 6.8)
    return fig


def rr_benchmark():
    fig = page(3.1, "RR-ILRPC Constant-Time Performance & 800k-Sample dudect Audit",
               ("Pinned EPYC 9B45 timings", "Full Decaps timing audit"))
    key(fig, 8, 46, [patch("RR-ILRPC-83-89", NAVY), patch("RR-ILRPC-103-89", SKY),
                     patch("ML-KEM-1024", SLATE)])
    ax = axes(fig, 61, 73, 242, 181, grid="x")
    ax.set(xlim=(0, 395), ylim=(4.65, -0.55), yticks=range(5),
           yticklabels=["KeyGen", "Encaps", "CT-FO Decaps", "Exchange", "TCP+GCM"])
    ax.set_xticks([0, 100, 200, 300])
    ax.tick_params(axis="y", length=0)
    ax.set_xlabel("Latency (µs)", labelpad=3)
    for row in range(5):
        series = [(RR[RR83][row], NAVY), (RR[RR103][row], SKY)]
        if row == 4:
            series.append((OPENSSL_RTT, SLATE))
        for j, (value, c) in enumerate(series):
            y = row + (j - (len(series) - 1) / 2) * 0.32
            ax.barh(y, value, 0.25, color=c)
            ax.annotate(f"{value:.1f}", (value, y), (3, 0), textcoords="offset points",
                        va="center", fontsize=6.5)
    label(fig, 8, 210, "ML-KEM-1024 uses OpenSSL 3.5.9.", 6.9, color=SLATE)
    label(fig, 8, 219, "TCP+GCM measures live loopback RTT with AES-256-GCM.", 6.7)
    label(fig, 260, 53, "800,000 measurements · absolute Welch |t|", 7, color=SLATE)
    ax = axes(fig, 278, 69, 496, 175)
    ax.set(xlim=(-0.5, 3.5), ylim=(0, 5.25), yticks=[0, 1, 2, 3, 4, 5])
    ax.set_xticks(range(4), ["Valid vs.\nbit-flip\ninvalid", "Valid vs.\nall-zero\nCT",
                             "Normal vs.\nforced δ = 1\nrepair", "Fixed vs.\nrandom\nsecret"])
    ax.axhline(4.5, color=RED, ls=DASH, lw=0.9)
    ax.text(3.45, 4.65, "Standard rejection threshold |t| = 4.5", ha="right", fontsize=6.9, color=RED)
    for j, (name, c) in enumerate([(RR83, NAVY), (RR103, SKY)]):
        for i, v in enumerate(DUDECT[name]):
            x = i + (j - 0.5) * 0.34
            ax.bar(x, v, 0.28, color=c)
            ax.text(x, v + 0.09, f"{v:.2f}", ha="center", fontsize=6.8)
    return fig


def mike_benchmark():
    fig = page(3.15, "MIKE-V AVX-512 IFMA Pinned-Core Latency & Machine-Checked Limb Headroom",
               ("Pinned Zen-5 EPYC 9B45 latency", "Machine-checked limb bounds"), 277)
    key(fig, 8, 45, [patch("Reference C", LIGHT), patch("Upstream Broadwell", SLATE),
                     patch("8-way IFMA", GREEN)])
    ax = axes(fig, 38, 77, 264, 151)
    ax.set(xlim=(-0.5, 4.5), ylim=(0, 80), yticks=[0, 20, 40, 60, 80])
    label(fig, 8, 68, "ms", color=SLATE)
    ax.set_xticks(range(5), [op for _, op in MIKE])
    ax.axvline(2.5, color=LIGHT, lw=0.6)
    for i, values in enumerate(MIKE.values()):
        for j, v in enumerate(values):
            x = i + (j - 1) * 0.235
            ax.bar(x, v, 0.21, color=(LIGHT, SLATE, GREEN)[j])
    ax.axhline(10, color=GREEN, lw=0.9, ls=DASH)
    ax.annotate("10 ms", (-0.5, 10), (-4, 0), textcoords="offset points", ha="right",
                va="center", color=GREEN, fontsize=6.5)
    label(fig, 106, 69, "Fast-V (320 B)", ha="center", size=7.2)
    label(fig, 216, 69, "Rigorous-V (384 B)", ha="center", size=7.2)
    # Exact cell values share their columns with the operation labels above.
    for j, (backend, c) in enumerate([("Ref C", SLATE), ("Broadwell", SLATE), ("IFMA", GREEN)]):
        y = 173 + 10 * j
        label(fig, 8, y, backend, 6.5, color=c)
        for i, vals in enumerate(MIKE.values()):
            label(fig, 38 + (i + 0.5) * 226 / 5, y, f"{vals[j]:.2f}", 6.7, ha="center")
    rule(fig, 8, 264, 201)
    label(fig, 8, 210, "DH Dec vs. Broadwell   ·   Fast 2.85×   ·   Rigorous 3.10×", 7, color=GREEN)
    label(fig, 8, 220, "Hot 4D chain   ·   4.42× faster than Broadwell", 7, color=GREEN)

    label(fig, 277, 52, "audit/bounds.py   ·   74/74 checks passed", 7.3, color=GREEN)
    ax = axes(fig, 280, 62, 495, 151, grid="x")
    ax.set(xlim=(0, 68), ylim=(-0.7, 2.72), yticks=[], xticks=[0, 16, 32, 48, 64])
    ax.spines["left"].set_visible(False)
    ax.set_xlabel("Bit width", labelpad=2)
    for y, (name, used, cap) in zip([2, 1, 0], [
        ("mul / square accumulator", 57, 64), ("Fast-V TOP limb (N = 13)", 13, 52),
        ("Rigorous-V TOP limb (N = 15)", 36, 52),
    ]):
        ax.text(0, y + 0.33, name, va="bottom", fontsize=6.9)
        ax.text(cap, y + 0.33, f"{cap}-bit ceiling", ha="right", va="bottom", fontsize=6.4, color=SLATE)
        ax.barh(y, used, 0.46, color=GREEN)
        ax.barh(y, cap-used, 0.46, left=used, color=MINT)
        ax.text(used / 2, y, f"{used}", color="white", ha="center", va="center", fontsize=7.1)
        ax.text((used + cap) / 2, y, f"{cap-used}", ha="center", va="center", fontsize=7.1)
    key(fig, 277, 175, [patch("Peak width", GREEN), patch("Spare bits", MINT)])
    rule(fig, 277, 496, 197)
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


if __name__ == "__main__":
    main()
