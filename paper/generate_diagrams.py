#!/usr/bin/env python3
"""Vector figures for the Category 5 monograph.

    fig2_nine_round_map     nine-round falsification & discovery trajectory
    fig3_three_way_vice     the three-way vice governing sub-500 B KEMs
    fig6_ifma_architecture  8-way AVX-512 IFMA packing & sparse Montgomery REDC

Every figure is laid out on a 7.0 in wide canvas whose data units are
PostScript points (1 unit = 1 pt, y pointing down), so font sizes, strokes and
geometry share one coordinate system.  Text is set by a small rich-text
engine (bold / mono / super- and subscripts / colour, greedy word wrap) that
measures unhinted advances, which keeps the SVG (real text, svg.fonttype =
"none") and the 220 dpi PNG identical.  Only upright and bold DejaVu Serif
plus DejaVu Sans Mono are used, so no synthetic italics are ever needed.

Each figure is built twice: a dry pass that only measures (to obtain the
canvas height) and a drawing pass.  A QA pass then reports any text that
leaves the canvas, collides with other text, or straddles a box border.

Run:  python3 generate_diagrams.py
"""

import math
import os
from collections import namedtuple
from contextlib import contextmanager

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import rcParams
from matplotlib.font_manager import FontProperties
from matplotlib.lines import Line2D
from matplotlib.patches import Circle, FancyArrowPatch, FancyBboxPatch, Polygon
from matplotlib.path import Path
from matplotlib.textpath import text_to_path

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "figs")

rcParams.update({
    "font.family": "DejaVu Serif",
    "svg.fonttype": "none",
    "svg.hashsalt": "cat5-monograph",
    "text.hinting": "no_hinting",
    "path.simplify": False,
})

# ----------------------------------------------------------------- palette
# One ink family on white, hairline rules, a warm paper tint, one accent.
INK, INK2, MUTE = "#141414", "#4a4843", "#78746c"
BORDER, RULE2, PAPER = "#d8d3c8", "#b8b2a6", "#f6f3ec"
RED, RED_T, RED_M = "#cc1414", "#f9ecec", "#e88c8c"
WHITE = "#ffffff"
HAIR, LINE = 0.65, 0.9           # the only two stroke weights for outlines
COLORS = {"r": RED, "k": INK, "s": INK2, "m": MUTE, "w": WHITE}

SERIF, MONO = "DejaVu Serif", "DejaVu Sans Mono"
SCRIPT = 0.70            # super/subscript scale
SUP_DY, SUB_DY = -0.40, 0.17
CAP = 0.36               # baseline offset (in em) that centres cap height

W_PT = 504.0             # 7.0 in
NBSP = chr(0xA0)

# ------------------------------------------------------------ rich text
Sty = namedtuple("Sty", "bold mono script color")
_PROPS, _WIDTHS = {}, {}


def _prop(size, sty):
    key = (round(size, 3), sty.bold, sty.mono)
    if key not in _PROPS:
        _PROPS[key] = FontProperties(
            family=MONO if sty.mono else SERIF,
            weight="bold" if sty.bold else "normal", size=size)
    return _PROPS[key]


def _eff(size, sty):
    return size * SCRIPT if sty.script else size


def _tw(text, size, sty):
    """Unhinted advance width of `text` in points."""
    key = (text, round(_eff(size, sty), 3), sty.bold, sty.mono)
    if key not in _WIDTHS:
        _WIDTHS[key] = text_to_path.get_text_width_height_descent(
            text, _prop(_eff(size, sty), sty), False)[0]
    return _WIDTHS[key]


def parse(markup, base):
    """Markup: **bold**  `mono`  ^{sup}  _{sub}  [[c:coloured]]  (~ = nbsp)."""
    out, buf, st = [], [], base
    i, n = 0, len(markup)

    def flush():
        if buf:
            out.append(("".join(buf), st))
            buf.clear()

    while i < n:
        ch = markup[i]
        two = markup[i:i + 2]
        if ch == "`":
            flush(); st = st._replace(mono=not st.mono); i += 1
        elif two in ("^{", "_{"):
            flush(); st = st._replace(script=1 if ch == "^" else -1); i += 2
        elif ch == "}" and st.script:
            flush(); st = st._replace(script=0); i += 1
        elif st.mono:
            buf.append(ch); i += 1
        elif two == "**":
            flush(); st = st._replace(bold=not st.bold); i += 2
        elif two == "[[":
            j = markup.index(":", i)
            flush(); st = st._replace(color=COLORS[markup[i + 2:j]]); i = j + 1
        elif two == "]]":
            flush(); st = st._replace(color=base.color); i += 2
        elif ch == "~":
            buf.append(NBSP); i += 1
        else:
            buf.append(ch); i += 1
    flush()
    return out


def layout(markup, size, width=None, bold=False, mono=False):
    """Greedy word wrap -> list of lines, each ([(text, sty, w)], line_width)."""
    base = Sty(bold, mono, 0, None)
    lines = []
    for chunk in markup.split("\n"):
        words, cur = [], None
        for text, sty in parse(chunk, base):
            for k, part in enumerate(text.split(" ")):
                if k > 0:
                    if cur and cur["frags"]:
                        words.append(cur)
                    cur = {"frags": [], "sp": sty}
                if cur is None:
                    cur = {"frags": [], "sp": None}
                if part:
                    cur["frags"].append((part, sty))
        if cur and cur["frags"]:
            words.append(cur)
        for wd in words:
            wd["w"] = sum(_tw(t, size, s) for t, s in wd["frags"])
        rows, row, roww = [], [], 0.0
        for wd in words:
            spw = _tw(" ", size, wd["sp"]) if (row and wd["sp"]) else 0.0
            if row and width is not None and roww + spw + wd["w"] > width + 1e-6:
                rows.append(row); row, roww, spw = [], 0.0, 0.0
            row.append(wd); roww += spw + wd["w"]
        rows.append(row)
        for row in rows:
            frags = []
            for k, wd in enumerate(row):
                seq = ([(" ", wd["sp"])] if (k > 0 and wd["sp"]) else []) + wd["frags"]
                for t, s in seq:
                    if frags and frags[-1][1] == s:
                        frags[-1] = (frags[-1][0] + t, s)
                    else:
                        frags.append((t, s))
            frags = [(t, s, _tw(t, size, s)) for t, s in frags]
            for k in range(len(frags) - 1):          # stack x_{a}^{b} vertically
                (t1, s1, w1), (t2, s2, w2) = frags[k], frags[k + 1]
                if s1.script and s2.script == -s1.script:
                    frags[k], frags[k + 1] = (t1, s1, 0.0), (t2, s2, max(w1, w2))
            lines.append((frags, sum(w for _, _, w in frags)))
    return lines


def text_width(markup, size, bold=False, mono=False):
    return max(w for _, w in layout(markup, size, None, bold, mono))


# ---------------------------------------------------------------- canvas
class Fig:
    def __init__(self, name, W, H=None):
        self.name, self.W, self.H = name, W, H
        self.dry = 0 if H is not None else 1
        self.boxes = []
        self.misfits = []
        if H is not None:
            self.fig = plt.figure(figsize=(W / 72.0, H / 72.0))
            self.ax = self.fig.add_axes([0, 0, 1, 1])
            self.ax.set_xlim(0, W)
            self.ax.set_ylim(H, 0)
            self.ax.axis("off")

    @contextmanager
    def measuring(self):
        self.dry += 1
        try:
            yield
        finally:
            self.dry -= 1

    # ---- shapes
    def rect(self, x, y, w, h, fc="none", ec="none", lw=HAIR, r=0.0, z=2,
             ls="-", qa=True):
        if self.dry:
            return
        r = min(r, 1.5)                       # house style: square corners
        style = f"round,pad=0,rounding_size={r}" if r > 0 else "square,pad=0"
        self.ax.add_patch(FancyBboxPatch(
            (x, y), w, h, boxstyle=style, fc=fc, ec=ec, lw=lw, ls=ls,
            zorder=z, joinstyle="round" if r > 0 else "miter"))
        if qa and w > 30 and h > 10:
            self.boxes.append((x, y, x + w, y + h))

    def circle(self, cx, cy, r, fc="none", ec="none", lw=HAIR, z=3, ls="-"):
        if self.dry:
            return
        self.ax.add_patch(Circle((cx, cy), r, fc=fc, ec=ec, lw=lw, ls=ls, zorder=z))

    def poly(self, pts, fc="none", ec="none", lw=HAIR, z=2, ls="-"):
        if self.dry:
            return
        self.ax.add_patch(Polygon(pts, closed=True, fc=fc, ec=ec, lw=lw, ls=ls,
                                  zorder=z, joinstyle="miter"))

    def line(self, pts, color=INK2, lw=HAIR, z=3, ls="-", cap="butt"):
        if self.dry:
            return
        xs, ys = zip(*pts)
        self.ax.add_line(Line2D(xs, ys, color=color, lw=lw, ls=ls, zorder=z,
                                solid_capstyle=cap, dash_capstyle=cap,
                                solid_joinstyle="round"))

    def arrow(self, pts, color=INK2, lw=HAIR, head=(5.0, 2.4), z=3):
        """Polyline arrow (FancyArrowPatch along an explicit path)."""
        if self.dry:
            return
        path = Path(pts, [Path.MOVETO] + [Path.LINETO] * (len(pts) - 1))
        self.ax.add_patch(FancyArrowPatch(
            path=path, arrowstyle=f"-|>,head_length={head[0]},head_width={head[1]}",
            mutation_scale=1.0, lw=lw, ec=color, fc=color, zorder=z,
            joinstyle="round", capstyle="butt"))

    def jaw(self, p0, p1, color, z=3, tail=6.0, hw=15.0, hl=11.0):
        """Solid block arrow (the 'vice jaws')."""
        if self.dry:
            return
        self.ax.add_patch(FancyArrowPatch(
            p0, p1, arrowstyle=f"simple,head_length={hl},head_width={hw},tail_width={tail}",
            mutation_scale=1.0, lw=0, ec="none", fc=color, zorder=z,
            shrinkA=0, shrinkB=0))

    def check(self, cx, cy, color=RED, s=1.0, lw=1.5, z=7):
        self.line([(cx - 3.2 * s, cy + 0.2 * s), (cx - 1.0 * s, cy + 2.5 * s),
                   (cx + 3.4 * s, cy - 2.8 * s)], color=color, lw=lw, z=z, cap="round")

    def cross(self, cx, cy, color=INK2, s=2.3, lw=1.25, z=7):
        self.line([(cx - s, cy - s), (cx + s, cy + s)], color=color, lw=lw, z=z, cap="round")
        self.line([(cx - s, cy + s), (cx + s, cy - s)], color=color, lw=lw, z=z, cap="round")

    # ---- text
    def _draw_line(self, frags, lw_total, x, y, size, color, ha, z):
        if ha == "center":
            x -= lw_total / 2.0
        elif ha == "right":
            x -= lw_total
        for t, s, w in frags:
            # SVG collapses spaces at the edges of a text run, so runs are
            # emitted without them and positioned by their measured advance.
            core = t.strip(" ")
            if not self.dry and core.strip(NBSP):
                pad = _tw(t[:len(t) - len(t.lstrip(" "))], size, s) if t[0] == " " else 0.0
                dy = size * (SUP_DY if s.script > 0 else SUB_DY if s.script < 0 else 0.0)
                self.ax.text(x + pad, y + dy, core, fontproperties=_prop(_eff(size, s), s),
                             color=s.color or color, ha="left", va="baseline", zorder=z)
            x += w

    def text(self, x, y, markup, size=8.5, color=INK, ha="left", bold=False,
             mono=False, z=6):
        """Single line, y = baseline.  Returns the advance width."""
        frags, w = layout(markup, size, None, bold, mono)[0]
        self._draw_line(frags, w, x, y, size, color, ha, z)
        return w

    def label(self, cx, cy, markup, size=8.5, color=INK, ha="center", bold=False,
              mono=False, z=6, fit=None):
        """Single line vertically centred (cap height) on cy."""
        w = self.text(cx, cy + CAP * size, markup, size, color, ha, bold, mono, z)
        if fit is not None and w > fit and not self.dry:
            self.misfits.append(f"label wider than its slot ({w:.0f} > {fit:.0f}): {markup!r}")
        return w

    def para(self, x, y, w, markup, size=8.5, lead=None, color=INK, ha="left",
             bold=False, mono=False, z=6):
        """Wrapped paragraph, y = top of first line box.  Returns bottom y."""
        lead = lead or round(size * 1.37, 2)
        ax = x if ha == "left" else x + w / 2.0 if ha == "center" else x + w
        for frags, lw_total in layout(markup, size, w, bold, mono):
            self._draw_line(frags, lw_total, ax, y + lead / 2.0 + CAP * size,
                            size, color, ha, z)
            y += lead
        return y

    # ---- output + QA
    def save(self):
        os.makedirs(OUT, exist_ok=True)
        issues = self.qa()
        base = os.path.join(OUT, self.name)
        self.fig.savefig(base + ".svg", format="svg",
                         metadata={"Date": None, "Creator": "matplotlib",
                                   "Title": self.name})
        self.fig.savefig(base + ".png", dpi=220)
        plt.close(self.fig)
        print(f"{self.name}: {self.W / 72:.2f} x {self.H / 72:.2f} in, "
              f"{len(self.ax.texts)} text runs, QA issues: {len(issues)}")
        for msg in issues:
            print("   !", msg)
        return issues

    def qa(self):
        self.fig.canvas.draw()
        rend = self.fig.canvas.get_renderer()
        k = 72.0 / self.fig.dpi
        tbs = []
        for t in self.ax.texts:
            bb = t.get_window_extent(rend)
            tbs.append((bb.x0 * k, self.H - bb.y1 * k, bb.x1 * k,
                        self.H - bb.y0 * k, t.get_text()))
        issues = list(self.misfits)
        for x0, y0, x1, y1, s in tbs:
            if x0 < 1.5 or y0 < 0.5 or x1 > self.W - 1.5 or y1 > self.H - 0.5:
                issues.append(f"off-canvas: {s!r}")
        sx, sy = 0.5, 1.6
        shr = [(a + sx, b + sy, c - sx, d - sy, s) for a, b, c, d, s in tbs]
        for i in range(len(shr)):
            a = shr[i]
            for j in range(i + 1, len(shr)):
                b = shr[j]
                if a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]:
                    issues.append(f"text overlap: {a[4]!r} / {b[4]!r}")
            for bx0, by0, bx1, by1 in self.boxes:
                hit = a[0] < bx1 and bx0 < a[2] and a[1] < by1 and by0 < a[3]
                inside = a[0] >= bx0 + 1 and a[2] <= bx1 - 1 and a[1] >= by0 and a[3] <= by1
                if hit and not inside:
                    issues.append(f"text crosses box border: {a[4]!r}")
        return issues


def render(name, build):
    """Dry pass (measure the height), then the drawing pass."""
    H = build(Fig(name, W_PT))
    f = Fig(name, W_PT, math.ceil(H))
    build(f)
    return f.save()


def dotlist(items):
    """Items joined by middle dots; spaces inside an item never break."""
    return " · ".join(it.replace(" ", "~") for it in items)


# =====================================================================
# Figure 2 -- nine-round iterative falsification & discovery trajectory
# =====================================================================
def build_fig2(f):
    W, M = f.W, 5.0
    X0, X1 = M, W - M
    cw = (X1 - X0) / 9.0

    def xr(r):
        return X0 + (r - 0.5) * cw

    # ---- round rail: one hairline, nine square tick labels ------------
    yr = 13.0
    f.arrow([(X0 + 1, yr), (X1 + 1, yr)], color=RULE2, lw=HAIR, head=(5.0, 2.2), z=2)
    for r in range(1, 10):
        bw = text_width(f"R{r}", 8.6, bold=True) + 9
        f.rect(xr(r) - bw / 2, yr - 7, bw, 14, fc=WHITE, ec=INK, lw=HAIR, z=4, qa=False)
        f.label(xr(r), yr, f"R{r}", size=8.6, color=INK, bold=True)

    # ---- Gantt lanes: who ran when ------------------------------------
    bh = 14.0
    lanes = [29.0, 46.5, 64.0]
    g0, g1 = 24.5, lanes[-1] + bh + 3.5
    for k in range(10):
        f.line([(X0 + k * cw, g0), (X0 + k * cw, g1)], color=BORDER, lw=0.5,
               ls=(0, (1.0, 2.4)), z=1)

    def bar(a, b, lane, shipped, text):
        bx0, bx1 = X0 + (a - 1) * cw + 2.5, X0 + b * cw - 2.5
        y = lanes[lane]
        if shipped:
            f.rect(bx0, y, bx1 - bx0, bh, fc=WHITE, ec=INK, lw=LINE, z=3, qa=False)
            f.line([(bx0 + 1.2, y + 0.45), (bx0 + 1.2, y + bh - 0.45)], color=RED, lw=2.4, z=4)
        else:
            f.rect(bx0, y, bx1 - bx0, bh, fc=PAPER, ec=RULE2, lw=HAIR, z=3, qa=False)
        f.label((bx0 + bx1) / 2, y + bh / 2, text, color=INK if shipped else INK2,
                bold=shipped, fit=bx1 - bx0 - 10)

    bar(1, 3, 0, False, "Lattice & local-structure floor")
    bar(7, 9, 0, False, "Sub-500 B trapdoor search")
    bar(3, 6, 1, True, "Track A · rank metric")
    bar(5, 6, 2, True, "Track B · isogeny")
    xs = X0 + 6 * cw + 7
    for lane, name in ((1, "RR-ILRPC v2"), (2, "MIKE-V IFMA")):
        yl = lanes[lane] + bh / 2
        f.arrow([(xs, yl), (xs + 15, yl)], color=RED, lw=LINE, head=(4.4, 2.2))
        f.label(xs + 21, yl, f"shipped `{name}`", color=RED, ha="left", bold=True)

    # ---- 3 x 2 card grid ----------------------------------------------
    G = 20.0                                   # gutter
    cwid = (X1 - X0 - 2 * G) / 3.0
    colx = [X0, X0 + cwid + G, X0 + 2 * (cwid + G)]
    cxs = [x + cwid / 2 for x in colx]
    P = 9.0                                    # card padding
    tw_ = cwid - 2 * P                         # text width inside a card
    LEAD = 11.6
    HDR = P + 7.25                             # badge centre below a card top
    PLATE = 60.0                               # shipped plate height

    def card(x, y, h, shipped):
        if shipped:
            f.rect(x, y, cwid, h, fc=WHITE, ec=INK, lw=LINE, z=1)
            f.line([(x + 1.6, y + 0.45), (x + 1.6, y + h - 0.45)], color=RED, lw=3.2, z=2)
        else:
            f.rect(x, y, cwid, h, fc=PAPER, ec=RULE2, lw=HAIR, z=1)

    def header(x, y, badge, status, title, shipped):
        bw = text_width(badge, 8.5, bold=True) + 11
        f.rect(x + P, y + P, bw, 14.5, fc=WHITE, ec=INK, lw=HAIR, z=4, qa=False)
        f.label(x + P + bw / 2, y + HDR, badge, color=INK, bold=True)
        f.label(x + cwid - P, y + HDR, status, size=7.6, color=RED if shipped else MUTE,
                ha="right", bold=True)
        return f.para(x + P, y + P + 14.5 + 5.0, tw_, title, size=9.6, bold=True,
                      lead=12.8)

    def bullets(x, y, items, gap=3.2):
        for kind, s in items:
            my = y + LEAD / 2
            if kind == "x":
                f.cross(x + 3.2, my, color=INK2, s=2.1, lw=0.9)
            elif kind == "a":
                f.circle(x + 3.2, my, 2.3, fc=WHITE, ec=INK2, lw=HAIR, z=7)
            else:
                f.circle(x + 3.2, my, 1.4, fc=MUTE, z=7)
            y = f.para(x + 11.0, y, tw_ - 11.0, s.replace(" / ", "~/ "), lead=LEAD) + gap
        return y - gap

    def plate_note(x, y, text):
        f.rect(x + P, y, tw_, 21.0, fc=WHITE, ec=RULE2, lw=HAIR, z=3)
        f.label(x + cwid / 2, y + 10.5, text, size=8.8, color=INK, fit=tw_ - 8)
        return y + 21.0

    def plate_ship(x, y, name, metrics):
        f.line([(x + P, y), (x + P + tw_, y)], color=INK, lw=LINE, z=3)
        f.line([(x + P, y + PLATE), (x + P + tw_, y + PLATE)], color=INK, lw=LINE, z=3)
        wl = text_width("SHIPPED", 8.0, bold=True)
        f.check(x + cwid / 2 - wl / 2 - 4.0, y + 10.5, color=RED, s=0.9, lw=1.1)
        f.label(x + cwid / 2 + 5.0, y + 10.5, "SHIPPED", size=8.0, color=RED, bold=True)
        f.label(x + cwid / 2, y + 23.5, name, size=10.0, color=INK, bold=True, mono=True,
                fit=tw_ - 4)
        for k, m in enumerate(metrics):
            f.label(x + cwid / 2, y + 37.0 + 11.6 * k, m, color=INK, fit=tw_ - 4)
        return y + PLATE

    # ---- row 1, column 1 : rounds 1-3 ---------------------------------
    def c13(x, y, h=None):
        y1 = header(x, y, "R1–3", "FALSIFIED", "Lattice & Local-Structure Floor", False) + 5
        y1 = bullets(x + P, y1, [("x", "Sub-1.9~KB BCH / NTRU"),
                                 ("d", "carry witness 2^{−49.2}")]) + 6.5
        y1 = plate_note(x, y1, "[[m:**TESTED**]]  **≈ 2.1–2.45 KB**")
        y2 = bullets(x + P, y1 + 10.0, [("x", "13 planted CSPs (0.4–17 ms)"),
                                        ("x", "4 non-abelian group words"),
                                        ("d", "all broken by public solvers")]) + 6.5
        if h is not None:                      # spread the slack evenly
            slack = (y + h - P - 21.0) - y2
            y2 += slack
        yb = plate_note(x, y2, "**Monotone Seed** (heur.)") + P
        card(x, y, yb - y, False)
        return yb

    # ---- row 1, columns 2-3 : the two shipped tracks -----------------
    def track_card(badge, title, steps, name, metrics):
        def draw(x, y, h=None):
            y1 = header(x, y, badge, "BREAKTHROUGH", title, True) + 6
            ys = []
            for s in steps:
                ys.append(y1 + LEAD / 2)
                y1 = f.para(x + P + 13, y1, tw_ - 13, s, lead=LEAD) + 4.4
            y1 += 6.0
            if h is not None:
                y1 = max(y1, y + h - P - PLATE)
            sx = x + P + 4.2
            f.line([(sx, ys[0]), (sx, ys[-1])], color=INK2, lw=HAIR, z=3)
            for yy in ys:
                f.circle(sx, yy, 2.4, fc=WHITE, ec=INK, lw=HAIR, z=5)
            f.circle(sx, ys[-1], 2.4, fc=RED, ec=RED, lw=HAIR, z=6)
            yb = plate_ship(x, y1, name, metrics) + P
            card(x, y, yb - y, True)
            return yb
        return draw

    cA = track_card(
        "R3–6", "Track A — Rank-Metric Breakthrough",
        ["Ideal-LRPC", "Support Rounding", "Dual Closure",
         "Koszul worst-case bounds", "v2: direct KDF, CT-3 / CT-2 rank-one peeling"],
        "RR-ILRPC v2", ["2,063 / 2,395~B", "98.6 / 270.9~µs decaps"])
    cB = track_card(
        "R5–6", "Track B — Isogeny Engineering",
        ["MIKE-V freeness check:\n`2026/3096` leaks 0 bits",
         "8-way AVX-512 IFMA", "Sparse REDC", "74/74 interval audit"],
        "MIKE-V IFMA", ["320~B", "9.05 / 6.36~ms (op)"])

    # ---- row 2 : rounds 7-9 ------------------------------------------
    def obstructed(badge, status, title, items):
        def draw(x, y, h=None):
            y1 = header(x, y, badge, status, title, False) + 5
            yb = bullets(x + P, y1, items) + P + 0.5
            if h is not None:
                yb = max(yb, y + h)
            card(x, y, yb - y, False)
            return yb
        return draw

    c7 = obstructed("R7", "OBSTRUCTED", "Non-Commuting Trapdoors", [
        ("x", "Bare-curve EndRing: obstructed"),
        ("x", "Genus-2: larger (683–748~B)"),
        ("a", "4D torus-lollipop: 640~B, overlaps prior art"),
        ("x", "Drinfeld / Ore / Cremona / towers: broken (34-pair Cremona bound)"),
    ])
    c8 = obstructed("R8", "BROKEN", "Exotic Geometry, Char-p & Topology", [
        ("a", "Genus-3 / **F**_{p} collapses to 192~B = MIKE (Eilenberg–Watts)"),
        ("x", "Formal groups, Dieudonné, wild char-p: broken"),
        ("x", "18 topology / Mod(Σ_{g}) / automata / rewriting profiles: "
              "broken (16~public, 2~lossy)"),
    ])
    c9 = obstructed("R9", "ALL BROKEN", "The Unknown Route", [
        ("x", "Supersingular K3 / Prym"),
        ("x", "Full-size p-adic Mumford / Schottky curves"),
        ("x", "Cluster / Yang–Baxter / QRT"),
        ("x", "High-treewidth crossing circuit (K_{128}, deg 255)"),
        ("x", "2D tensor rectangle"),
        ("x", "Diffraction grating"),
        ("d", "all fall to algebraic, analytic or local-partition attacks"),
    ])

    def nat(fn):
        with f.measuring():
            return fn(0.0, 0.0)

    H1 = max(nat(c13), nat(cA), nat(cB))
    H2 = max(nat(c7), nat(c8), nat(c9))
    CH = 9.0                                   # routing channel offset
    y1 = g1 + 2 * CH                           # top of row 1
    y2 = y1 + H1 + 2 * CH + 3                  # top of row 2
    for fn, x in ((c13, colx[0]), (cA, colx[1]), (cB, colx[2])):
        fn(x, y1, H1)
    for fn, x in ((c7, colx[0]), (c8, colx[1]), (c9, colx[2])):
        fn(x, y2, H2)

    # ---- routing: each obstruction drives the next phase --------------
    aw = dict(color=INK2, lw=HAIR, head=(4.6, 2.2))
    gx = [colx[0] + cwid + G / 2 - 2, colx[1] + cwid + G / 2 - 2]
    yh = y1 + HDR
    # fork: rounds 1-3 -> Track A and Track B
    f.arrow([(colx[0] + cwid + 1, yh), (colx[1] - 1, yh)], **aw)
    f.arrow([(gx[0], yh), (gx[0], y1 - CH), (gx[1], y1 - CH), (gx[1], yh),
             (colx[2] - 1, yh)], **aw)
    # merge: both tracks -> round 7
    yb1 = y1 + H1
    f.line([(cxs[1], yb1 + 1), (cxs[1], yb1 + CH)], color=INK2, lw=HAIR)
    f.arrow([(cxs[2], yb1 + 1), (cxs[2], yb1 + CH), (cxs[0], yb1 + CH),
             (cxs[0], y2 - 1)], **aw)
    f.circle(cxs[1], yb1 + CH, 1.5, fc=INK2, z=4)
    # rounds 7 -> 8 -> 9
    yh2 = y2 + HDR
    for k in (0, 1):
        f.arrow([(colx[k] + cwid + 1.5, yh2), (colx[k + 1] - 1.5, yh2)], **aw)

    # ---- the vice: a ruled banner -------------------------------------
    vy = y2 + H2 + 2 * CH
    f.arrow([(cxs[2], y2 + H2 + 1.5), (cxs[2], vy - 1.5)], **aw)
    vh = 31.0
    f.line([(X0, vy), (X1, vy)], color=INK, lw=LINE)
    f.line([(X0, vy + vh), (X1, vy + vh)], color=INK, lw=LINE)
    title = "Round 9 crystallizes the Three-Way Vice"
    twid = text_width(title, 10.4, bold=True)
    nums = ("I", "II", "III")
    tot = twid + 14 + 3 * 19 + 2 * 5
    x = W / 2 - tot / 2
    f.label(x, vy + vh / 2, title, size=10.4, color=INK, ha="left", bold=True)
    x += twid + 14 + 9.5
    for n in nums:
        f.circle(x, vy + vh / 2, 9.0, fc=WHITE, ec=INK, lw=HAIR, z=4)
        f.label(x, vy + vh / 2, n, size=8.5, color=INK, bold=True)
        x += 24
    return vy + vh + M


# =====================================================================
# Figure 3 -- the three-way vice
# =====================================================================
def build_fig3(f):
    W, M = f.W, 5.0
    P = 10.0

    def numeral(cx, cy, num, r=10.0, size=9.6):
        f.circle(cx, cy, r, fc=WHITE, ec=INK, lw=LINE, z=5)
        f.label(cx, cy, num, size=size, color=INK, bold=True)

    def callout(x, y, w, num, title, mech, body, h=None):
        """Square hairline card: numeral + title + mechanism line, rule, body."""
        tx = x + P + 25
        y1 = f.para(tx, y + 7.5, w - P - 25 - P, title, size=10.2, color=INK,
                    bold=True, lead=13.2)
        y1 = f.para(tx, y1 + 0.5, w - P - 25 - P, mech, size=8.8, color=INK2, lead=12.0)
        numeral(x + P + 9.5, y + 7.5 + 13.2 / 2 + 6.0, num)
        y1 += 6.0
        f.line([(x + P, y1), (x + w - P, y1)], color=BORDER, lw=HAIR)
        yb = body(x + P, y1 + 6.5, w - 2 * P) + 8.5
        if h is not None:
            yb = max(yb, y + h)
        f.rect(x, y, w, yb - y, fc=WHITE, ec=RULE2, lw=HAIR, z=1)
        return yb

    # ---- vertex I callout (top, centred) ------------------------------
    wI = 366.0
    xI = (W - wI) / 2

    def body_I(x, y, w):
        return f.para(x, y, w, dotlist([
            "Yang–Baxter", "QRT", "Somos", "Markov", "Tate curves",
            "CSIDH / CORAL", "ordinary K3", "class groups"]), color=INK2, lead=11.8)

    yI = callout(xI, M, wI, "I", "Fast-Forwardable Dynamics",
                 "→ **algebraic groups**: Shor (poly) / Kuperberg (subexp)", body_I)

    # ---- triangle -------------------------------------------------------
    S = 250.0
    Ht = S * math.sqrt(3) / 2
    y0 = yI + 31.0
    A = (W / 2, y0)
    B = (W / 2 - S / 2, y0 + Ht)
    C = (W / 2 + S / 2, y0 + Ht)
    Gc = (W / 2, y0 + 2 * Ht / 3)
    rho = 0.37

    def lerp(p, q, t):
        return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)

    f.poly([A, B, C], fc=WHITE, ec="none", z=1)
    for V, (U1, U2) in ((A, (B, C)), (B, (A, C)), (C, (A, B))):
        p1, p2 = lerp(V, U1, rho), lerp(V, U2, rho)
        f.poly([V, p1, p2], fc=PAPER, ec="none", z=1)
        f.line([p1, p2], color=MUTE, lw=HAIR, ls=(0, (2.2, 2.2)), z=2)
    f.poly([A, B, C], fc="none", ec=INK, lw=LINE, z=3)

    # island: the single accent ring
    Ri = 31.0
    f.circle(Gc[0], Gc[1], Ri, fc=WHITE, ec=RED, lw=LINE, z=4)
    f.label(Gc[0], Gc[1] - 6.2, "≤ 500~B", size=10.0, color=RED, bold=True)
    f.label(Gc[0], Gc[1] + 7.0, "Cat 5 island", size=8.5, color=INK2)

    # pressure arrows + vertex numerals
    dG = 2 * Ht / 3
    for V, num in ((A, "I"), (B, "II"), (C, "III")):
        ux, uy = (Gc[0] - V[0]) / dG, (Gc[1] - V[1]) / dG
        s0, s1 = 16.0, dG - Ri - 4.0
        f.arrow([(V[0] + ux * s0, V[1] + uy * s0), (V[0] + ux * s1, V[1] + uy * s1)],
                color=INK2, lw=LINE, head=(6.0, 2.6), z=3)
        numeral(V[0], V[1], num, r=11.0, size=9.8)
    f.line([(A[0], yI), (A[0], A[1] - 11.5)], color=RULE2, lw=HAIR)

    # ---- island residents (flank callouts, radial leaders) -----------
    wF, hF = 146.0, None
    fy = y0 + 4.0

    def flank(x, title, ec, ls, body, marker, h=None):
        y1 = f.para(x + P + 14, fy + 8.0, wF - 2 * P - 14, title, size=9.6,
                    color=INK, bold=True, lead=12.6)
        marker(x + P + 4.5, fy + 8.0 + 6.3)
        yb = f.para(x + P, y1 + 4.0, wF - 2 * P, body, color=INK2, lead=11.7) + 8.5
        if h is not None:
            yb = max(yb, fy + h)
        f.rect(x, fy, wF, yb - fy, fc=WHITE, ec=ec, lw=HAIR, z=1, ls=ls)
        return yb

    def mk_solid(cx, cy):
        f.circle(cx, cy, 3.4, fc=INK, z=6)

    def mk_open(cx, cy):
        f.circle(cx, cy, 3.2, fc=WHITE, ec=MUTE, lw=HAIR, z=6, ls=(0, (1.6, 1.3)))

    mike = ("MIKE family\n320–384~B", INK, "-",
            "Torsion-free rank-2 Hermitian module action, pinned by Eilenberg–Watts.",
            mk_solid)
    crack = ("Theoretical\nopen crack", MUTE, (0, (3.2, 2.2)),
             "Succinct post-quantum iO or a global 256-bit hidden partition: "
             "no known sub-MB construction.", mk_open)
    with f.measuring():
        hF = max(flank(M, *mike), flank(W - M - wF, *crack)) - fy
    flank(M, *mike, h=hF)
    flank(W - M - wF, *crack, h=hF)

    c30, s30 = math.cos(math.radians(30)), 0.5
    for sgn, col, mk, xe in ((-1, INK, mk_solid, M + wF), (1, MUTE, mk_open, W - M - wF)):
        px, py = Gc[0] + sgn * Ri * c30, Gc[1] - Ri * s30
        s = abs(xe - Gc[0]) / c30
        ex, ey = xe, Gc[1] - s * s30
        f.line([(px, py), (ex, ey)], color=col, lw=HAIR, z=4,
               ls="-" if sgn < 0 else (0, (3.0, 2.0)))
        mk(px, py)
        f.circle(ex, ey, 1.5, fc=col, z=6)

    # ---- vertices II and III (bottom callouts) ------------------------
    wB = (W - 2 * M - 14.0) / 2
    yb0 = B[1] + 30.0

    def body_II(x, y, w):
        return f.para(x, y, w, dotlist([
            "Ore / Drinfeld / Anderson motives", "formal groups (h ≥ 3)",
            "Dieudonné modules", "p-adic Mumford / Schottky", "K3 periods",
            "Cremona maps", "crossing-alphabet partitions", "2D tensor pencils",
            "diffraction interpolation", "1D / 2D automata & DP",
            "Knuth–Bendix / Dehn rewriting"]), color=INK2, lead=11.8)

    def body_III(x, y, w):
        rows = [("Lattices", "≥ 2.1 KB"), ("`RR-ILRPC`", "2.06–2.40 KB"),
                ("Hamming codes", "≥ 10 KB"),
                ("Torsion-hinted isogenies", "640–2,193 B"),
                ("Genus-2/3 over **F**_{p}", "Eilenberg–Watts")]
        pitch = 14.6
        y += 2.0
        for name, val in rows:
            base = y + pitch / 2 + CAP * 8.5
            wn = f.text(x, base, name, color=INK2)
            wv = f.text(x + w, base, val, ha="right", bold=True, color=INK)
            f.line([(x + wn + 5, base - 2.2), (x + w - wv - 5, base - 2.2)],
                   color=RULE2, lw=0.6, ls=(0, (0.9, 2.3)), z=2)
            y += pitch
        return y

    argsII = (M, yb0, wB, "II", "Compact Local / Analytic Presentations",
              "→ **local rigidity** strips the trapdoor", body_II)
    argsIII = (W - M - wB, yb0, wB, "III",
               "Global Noise or Global Non-Commutative Arithmetic",
               "→ **dimension floor** or **Eilenberg–Watts**", body_III)
    with f.measuring():
        hB = max(callout(*argsII), callout(*argsIII)) - yb0
    callout(*argsII, h=hB)
    yend = callout(*argsIII, h=hB)
    f.line([(B[0], B[1] + 11.5), (B[0], yb0)], color=RULE2, lw=HAIR)
    f.line([(C[0], C[1] + 11.5), (C[0], yb0)], color=RULE2, lw=HAIR)
    return yend + M


# =====================================================================
# Figure 6 -- 8-way AVX-512 IFMA packing & sparse Montgomery REDC
# =====================================================================
def build_fig6(f):
    W, M = f.W, 5.0

    def panel_title(y, tag, title):
        w = f.text(M + 1, y, tag, size=10.2, color=RED, bold=True)
        f.text(M + 1 + w + 6, y, title, size=10.2, color=INK, bold=True)

    def vdots(cx, cy, col=MUTE):
        for d in (-4.2, 0.0, 4.2):
            f.circle(cx, cy + d, 0.85, fc=col)

    # ------------------------------------------------------ panel (a)
    panel_title(15.0, "(a)", "16-coordinate 4D theta point → two 8-lane `__m512i` stacks")

    lw_ = 25.0                                   # lane width
    xlo, xhi = 23.0, W - 23.0 - 8 * lw_          # left edges of the two stacks
    bx0, bx1 = xlo - 10, xhi + 8 * lw_ + 10      # container edges
    xc = W / 2
    hl = 3                                       # highlighted lane (coordinate x_3)

    # theta point: one object, sixteen coordinates
    ty, th = 25.0, 46.0
    f.rect(bx0, ty, bx1 - bx0, th, fc=WHITE, ec=RULE2, lw=HAIR, z=1)
    f.label(xlo, ty + 11.5, "4D theta point  (x_{0}, …, x_{15}) ∈ F_{p}^{16}",
            size=9.0, ha="left", bold=True)
    f.label(xhi + 8 * lw_, ty + 11.5, "16 coordinates, each < 2^{52N}", color=MUTE,
            ha="right")
    cy0, ch = ty + 20.5, 18.5
    for j in range(16):
        x = (xlo if j < 8 else xhi) + (j % 8) * lw_
        f.rect(x + 1, cy0, lw_ - 2, ch, fc=WHITE if j < 8 else PAPER, ec=INK, lw=HAIR,
               z=3, qa=False)
        f.label(x + lw_ / 2, cy0 + ch / 2 - 0.6, f"x_{{{j}}}", size=8.8, color=INK)
    f.line([(xc, cy0 - 1), (xc, cy0 + ch + 1)], color=MUTE, lw=HAIR, ls=(0, (2.2, 2.0)))

    # split: lanes 0-7 -> lo, lanes 8-15 -> hi
    ry = ty + th + 23.0
    for x0, name, rng in ((xlo, "lo", "0–7"), (xhi, "hi", "8–15")):
        xa = x0 + 4 * lw_
        f.arrow([(xa, ty + th + 2.5), (xa, ry - 2.5)], color=INK2, lw=LINE, head=(5.0, 2.4))
        side = 1 if name == "lo" else -1
        f.label(xa + side * 9, ty + th + 11.5, f"**Vector `{name}`**  ·  lanes {rng}",
                size=8.8, color=INK, ha="left" if side > 0 else "right")

    # register file: N limb vectors per stack
    rh, rg = 14.0, 3.5
    rows_y, y = [], ry + 10.0
    for lab in ("limb 0", "limb 1", None, "limb N−1"):
        if lab is None:
            for cx in (xlo + 4 * lw_, xc, xhi + 4 * lw_):
                vdots(cx, y + 6.2)
            y += 12.4 + rg
            continue
        rows_y.append(y)
        for x0, fc in ((xlo, WHITE), (xhi, PAPER)):
            f.rect(x0, y, 8 * lw_, rh, fc=fc, ec=INK2, lw=HAIR, z=2, qa=False)
            for j in range(1, 8):
                f.line([(x0 + j * lw_, y + 0.5), (x0 + j * lw_, y + rh - 0.5)], color=RULE2,
                       lw=0.5, z=3)
        f.rect(xlo + hl * lw_, y, lw_, rh, fc=RED_T, ec=RED, lw=LINE, z=4, qa=False)
        f.label(xc, y + rh / 2, lab, mono=True, color=INK2)
        y += rh + rg
    ytab = y - rg
    # highlighted coordinate: x_3 is one column of N limbs
    xh = xlo + hl * lw_
    f.rect(xh + 1, cy0, lw_ - 2, ch, fc="none", ec=RED, lw=LINE, z=5, qa=False)
    f.line([(xh + lw_ / 2, cy0 + ch + 1.5), (xh + lw_ / 2, rows_y[0] - 0.5)], color=RED,
           lw=HAIR, ls=(0, (1.6, 1.8)), z=2)
    cap_y = ytab + 7.5
    f.line([(xh + lw_ / 2, ytab + 0.8), (xh + lw_ / 2, cap_y + 1.0)], color=RED, lw=HAIR)
    f.para(xlo, cap_y + 1.5, 8 * lw_,
           "[[r:**column j**]] = coordinate x_{j} in radix 2^{52}:\n"
           "x_{j} = Σ_{k<N} limb_{k}[j] · 2^{52k}", lead=11.9)
    f.para(xhi, cap_y + 1.5, 8 * lw_,
           "**row k** = one `__m512i`: 8 × 52-bit limbs\n"
           "**N = 13** Fast-V   ·   **N = 15** Rigorous-V", lead=11.9)
    ycont = cap_y + 1.5 + 2 * 11.9 + 7.0
    f.rect(bx0, ry, bx1 - bx0, ycont - ry, fc=WHITE, ec=RULE2, lw=HAIR, z=1)

    # pipeline: everything stays in zmm registers
    py = ycont + 17.0
    f.arrow([(xc, ycont + 2.0), (xc, py - 2.0)], color=INK2, lw=LINE, head=(5.0, 2.4))
    ph = 44.0
    f.rect(bx0, py, bx1 - bx0, ph, fc=PAPER, ec=RULE2, lw=HAIR, z=1)
    f.para(bx0 + 11, py + ph / 2 - 11.8, 90, "**2N registers**\nstay in `zmm`",
           color=INK, lead=11.8)
    chips = [("`dbl_iter`", None), ("`hadamard`", "+32p bias"), ("`square / mul`", None),
             ("`isog_step`", None)]
    cws = [max(text_width(a, 8.5), text_width(b, 8.5, bold=True) if b else 0) + 15
           for a, b in chips]
    note_w = text_width("zero `sat64`", 8.5, bold=True)
    x = bx0 + 96.0
    ag = ((bx1 - 12 - note_w) - x - sum(cws)) / len(chips)
    cyc = py + ph / 2
    for (a, b), cwd in zip(chips, cws):
        f.rect(x, cyc - 14.5, cwd, 29, fc=WHITE, ec=INK, lw=HAIR, z=3)
        if b:
            f.label(x + cwd / 2, cyc - 5.9, a)
            f.label(x + cwd / 2, cyc + 6.1, b, color=INK2, bold=True)
        else:
            f.label(x + cwd / 2, cyc, a)
        f.arrow([(x + cwd + 2.5, cyc), (x + cwd + ag - 2.5, cyc)], color=INK2, lw=HAIR,
                head=(4.4, 2.2))
        x += cwd + ag
    f.para(x, cyc - 11.8, note_w + 4, "**no `sat64`**\n**in chain**", color=RED,
           lead=11.8)
    ya = py + ph

    # ------------------------------------------------------ panel (b)
    yb = ya + 27.0
    panel_title(yb, "(b)", "Sparse Montgomery REDC for p = TOP · B^{N−1} − 1,  B = 2^{52}")

    Nn = 13
    cs = 8.0
    gw, gh = 2 * Nn * cs, Nn * cs
    gxl, gxr = M + 33.0, W - M - 3.0 - gw

    # limbs of p (why the reduction is sparse)
    sy = yb + 14.0
    cwp, chp = 35.0, 18.0
    sx = gxl
    f.label(sx - 6, sy + chp / 2, "p =", size=9.4, ha="right", bold=True)
    cells = ["B−1", "B−1", "B−1", None, "B−1", "TOP−1"]
    for k, c in enumerate(cells):
        x = sx + k * cwp
        if c is None:
            for d in (-5, 0, 5):
                f.circle(x + cwp / 2 + d, sy + chp / 2, 0.85, fc=MUTE)
            continue
        top = c.startswith("TOP")
        wcell = cwp - 2 + (5 if top else 0)
        f.rect(x + 1, sy, wcell, chp, fc=PAPER if top else WHITE, ec=INK if top else RULE2,
               lw=LINE if top else HAIR, z=3, qa=False)
        f.label(x + 1 + wcell / 2, sy + chp / 2, c, color=INK if top else INK2,
                bold=top, mono=True)
    by = sy + chp + 4.0                           # bracket under the low limbs
    f.line([(sx + 1, by), (sx + 1, by + 3.5), (sx + 5 * cwp - 1, by + 3.5),
            (sx + 5 * cwp - 1, by)], color=MUTE, lw=HAIR)
    f.label(sx + 2.5 * cwp, by + 12.0, "N−1 low limbs, all B−1", color=MUTE)
    f.label(sx + 5 * cwp + 1 + (cwp + 3) / 2, by + 12.0, "limb N−1", color=MUTE)
    tx = gxr
    f.para(tx, sy - 3.4, W - M - tx, "p ≡ −1 (mod B)  ⟹  −p^{−1} ≡ 1 (mod B)\n"
           "⟹  **q_{i} = t_{i} mod B**:  free quotient digit", lead=12.4)

    # the two reduction footprints
    gy = by + 12.0 + 12.0 + 46.0

    def grid(gx, title, count, formula, col, touched, free):
        f.label(gx, gy - 40.5, title, size=10.0, color=col, ha="left", bold=True)
        f.label(gx + gw, gy - 40.5, count, size=10.0, color=col, ha="right", bold=True)
        f.label(gx, gy - 26.0, formula, ha="left", fit=gw + 2)
        f.label(gx, gy - 8.0, "t[0]", ha="left", mono=True, color=MUTE)
        f.label(gx + gw, gy - 8.0, "t[2N−1]", ha="right", mono=True, color=MUTE)
        f.label(gx + gw / 2, gy - 8.0, "product limbs", color=MUTE)
        f.label(gx - 6, gy + cs / 2, "q_{0}", ha="right")
        f.label(gx - 6, gy + gh - cs / 2, "q_{N−1}", ha="right")
        vdots(gx - 12, gy + gh / 2)
        f.rect(gx, gy, gw, gh, fc=WHITE, ec="none", z=1, qa=False)
        for i in range(Nn):
            for j in range(2 * Nn):
                x, y = gx + j * cs, gy + i * cs
                if j in touched(i):
                    f.rect(x + 0.7, y + 0.7, cs - 1.4, cs - 1.4, fc=col, z=3, qa=False)
                elif j in free(i):
                    f.circle(x + cs / 2, y + cs / 2, 2.1, fc=WHITE, ec=col, lw=HAIR, z=3)
        for k in range(2 * Nn + 1):
            f.line([(gx + k * cs, gy), (gx + k * cs, gy + gh)], color=BORDER, lw=0.4, z=2)
        for k in range(Nn + 1):
            f.line([(gx, gy + k * cs), (gx + gw, gy + k * cs)], color=BORDER, lw=0.4, z=2)
        f.rect(gx, gy, gw, gh, fc="none", ec=INK2, lw=HAIR, z=4, qa=False)

    grid(gxl, "Generic REDC", "2N^{2} = 338 `vpmadd52`",
         "q_{i} = t_{i} · (−p^{−1}) mod B;   t += q_{i} · p · B^{i}",
         INK2, lambda i: range(i, i + Nn + 1), lambda i: ())
    grid(gxr, "Sparse REDC", "2N = 26 `vpmadd52`",
         "q_{i} = t_{i} mod B;   t += q_{i} · TOP · B^{i+N−1} − q_{i} · B^{i}",
         RED, lambda i: (i + Nn - 1, i + Nn), lambda i: (i,))

    cy_ = gy + gh + 6.0
    f.para(gxl, cy_, gw, "Every q_{i} multiplies all N limbs of p:\n"
           "N lo + N hi products per digit.", color=INK2, lead=11.8)
    f.para(gxr, cy_, gw, "Only q_{i} · TOP:  lo → `t[i+N−1]`,  hi → `t[i+N]`.", color=INK2,
           lead=11.8)
    f.circle(gxr + 3.2, cy_ + 11.8 * 1.5, 2.1, fc=WHITE, ec=RED, lw=HAIR, z=6)
    f.label(gxr + 11, cy_ + 11.8 * 1.5, "`t[i]` cancels at zero cost (low limbs = B−1).",
            ha="left", color=INK2, fit=gw - 9)
    yrib = cy_ + 2 * 11.8 + 10.0
    f.line([(M, yrib), (W - M, yrib)], color=INK, lw=LINE)
    f.line([(M, yrib + 29.0), (W - M, yrib + 29.0)], color=INK, lw=LINE)
    f.label(W / 2, yrib + 14.5,
            "[[r:**13× fewer REDC ops**]] (1.86× full mul, N = 13)  ·  "
            "hot 4D chain [[r:**17.69 → 4.00 ms**]]",
            size=9.3, color=INK)
    return yrib + 29.0 + M


def main():
    bad = 0
    for name, build in (("fig2_nine_round_map", build_fig2),
                        ("fig3_three_way_vice", build_fig3),
                        ("fig6_ifma_architecture", build_fig6)):
        bad += len(render(name, build))
    print("QA clean." if bad == 0 else f"QA: {bad} issue(s) to fix.")


if __name__ == "__main__":
    main()
