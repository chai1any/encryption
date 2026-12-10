#!/usr/bin/env python3
"""Build the bespoke visual assets of the encryption.red website.

    python3 paper/build_site_assets.py [figs] [fonts] [icons] [og]

With no argument every step runs.  Outputs land in ../site/:

    figs/fig*.svg          monograph figures with text converted to outlines,
                           so they render identically without DejaVu installed
    fonts/*.woff2          subset Newsreader (SIL OFL 1.1) + its licence
    favicon.svg, favicon.png (64 px), apple-touch-icon.png (180 px)
    og.png                 1200 x 630 Open Graph card (og.typ, 2x supersampled)

Requires matplotlib, fontTools (+brotli), Pillow and the typst CLI.
"""
import io
import os
import shutil
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
SITE = REPO / "site"
WORK = Path(os.environ.get("ENCRED_WORK", Path(tempfile.gettempdir()) / "encred-assets"))
FONT_SRC = Path(os.environ.get("NEWSREADER_SRC", WORK / "newsreader-src"))
FONT_URL = "https://raw.githubusercontent.com/google/fonts/main/ofl/newsreader/"
ROMAN, ITALIC = "Newsreader[opsz,wght].ttf", "Newsreader-Italic[opsz,wght].ttf"

RED, BLACK = "#FF1A1A", "#0d0d0d"


# ------------------------------------------------------------------ figures
def figs():
    """Re-run both figure generators with outlined text into site/figs."""
    sys.path.insert(0, str(HERE))
    import generate_diagrams
    import generate_plots
    from matplotlib import rcParams

    out = WORK / "figs"
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    generate_diagrams.OUT = str(out)
    rcParams["svg.fonttype"] = "path"
    generate_diagrams.main()
    generate_plots.OUT = out
    generate_plots.STYLE["svg.fonttype"] = "path"
    generate_plots.main()

    dest = SITE / "figs"
    dest.mkdir(exist_ok=True)
    for svg in sorted(out.glob("fig*.svg")):
        text = svg.read_text(encoding="utf-8")
        assert "<text" not in text, f"{svg.name}: live text survived"
        (dest / svg.name).write_text(text, encoding="utf-8")
        print(f"figs/{svg.name}: {len(text) / 1024:.0f} kB, outlined")


# -------------------------------------------------------------------- fonts
def font_sources():
    FONT_SRC.mkdir(parents=True, exist_ok=True)
    for name in (ROMAN, ITALIC, "OFL.txt"):
        path = FONT_SRC / name
        if not path.exists():
            urllib.request.urlretrieve(FONT_URL + urllib.parse.quote(name), path)
    return FONT_SRC


UNICODES = (list(range(0x20, 0x7F)) + list(range(0xA0, 0x100)) + [
    0x2009, 0x200A, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2020,
    0x2021, 0x2022, 0x2026, 0x202F, 0x2032, 0x2033, 0x2039, 0x203A, 0x2044,
    0x2212, 0x221E, 0x2248, 0x2260, 0x2264, 0x2265])
FEATURES = ["kern", "liga", "tnum", "pnum", "sups", "case", "locl", "ccmp",
            "mark", "mkmk", "rvrn", "ordn"]
# output stem -> (source, wght, opsz, family for the static TTF used by Typst)
FACES = {
    "newsreader-text": (ROMAN, (400, 700), 16, None),
    "newsreader-text-italic": (ITALIC, 400, 16, None),
    "newsreader-display": (ROMAN, 300, 72, None),
    "newsreader-display-italic": (ITALIC, 300, 72, None),
}
TYPST_FACES = {
    "NewsreaderDisplay-Light": (ROMAN, 300, 72, "Newsreader Display", "Light"),
    "NewsreaderDisplay-LightItalic": (ITALIC, 300, 72, "Newsreader Display", "Light Italic"),
    "NewsreaderText-Regular": (ROMAN, 400, 16, "Newsreader Text", "Regular"),
}


def instance(src, wght, opsz):
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer

    font = instancer.instantiateVariableFont(TTFont(src), {"wght": wght, "opsz": opsz})
    buf = io.BytesIO()
    font.save(buf)
    buf.seek(0)
    return TTFont(buf)


def fonts():
    from fontTools import subset

    src = font_sources()
    dest = SITE / "fonts"
    dest.mkdir(exist_ok=True)
    for stem, (name, wght, opsz, _) in FACES.items():
        font = instance(src / name, wght, opsz)
        opts = subset.Options()
        opts.flavor = "woff2"
        opts.layout_features = FEATURES
        opts.hinting = False
        sub = subset.Subsetter(opts)
        sub.populate(unicodes=UNICODES)
        sub.subset(font)
        font.flavor = "woff2"
        font.save(dest / f"{stem}.woff2")
        print(f"fonts/{stem}.woff2: {(dest / f'{stem}.woff2').stat().st_size / 1024:.1f} kB")
    shutil.copyfile(src / "OFL.txt", dest / "OFL.txt")


def typst_fonts():
    """Static, renamed instances so Typst can address the optical sizes."""
    src = font_sources()
    out = WORK / "typst-fonts"
    out.mkdir(parents=True, exist_ok=True)
    for stem, (name, wght, opsz, family, style) in TYPST_FACES.items():
        path = out / f"{stem}.ttf"
        if path.exists():
            continue
        font = instance(src / name, wght, opsz)
        for rec in font["name"].names:
            value = {1: family, 2: style, 4: f"{family} {style}", 6: stem,
                     16: family, 17: style}.get(rec.nameID)
            if value:
                rec.string = value
        font.save(path)
    return out


# -------------------------------------------------------------------- icons
def emblem(size, stroke, radius):
    """Thin E + heavy square full stop on a 64-unit grid."""
    s = stroke
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="{size}" height="{size}" '
        f'role="img" aria-label="ENCRYPTION.red"><title>ENCRYPTION.red</title>'
        f'<rect width="64" height="64" rx="{radius}" fill="{BLACK}"/>'
        f'<path fill="{RED}" d="M12 16H38V{16 + s}H{12 + s}V{32 - s / 2:g}H36V{32 + s / 2:g}H{12 + s}V{48 - s}H38V48H12Z'
        f'M42 38H52V48H42Z"/></svg>\n'
    )


def typst_png(source, out, width, height, ppi, font_path=None):
    cmd = ["typst", "compile", "--root", str(REPO), "--ppi", str(ppi)]
    if font_path:
        cmd += ["--font-path", str(font_path)]
    subprocess.run(cmd + [str(source), str(out)], check=True)
    from PIL import Image

    img = Image.open(out).convert("RGB")
    if img.size != (width, height):
        img = img.resize((width, height), Image.LANCZOS)
    img.save(out, optimize=True)
    print(f"{out.name}: {img.size[0]} x {img.size[1]}, {out.stat().st_size / 1024:.0f} kB")


def icons():
    (SITE / "favicon.svg").write_text(emblem(64, 4, 12), encoding="utf-8")
    print("favicon.svg written")
    scratch = REPO / "paper" / ".icon-scratch"
    scratch.mkdir(exist_ok=True)
    try:
        for name, px, stroke, radius in (("favicon.png", 64, 4, 12),
                                         ("apple-touch-icon.png", 180, 3, 0)):
            (scratch / "e.svg").write_text(emblem(px, stroke, radius), encoding="utf-8")
            (scratch / "e.typ").write_text(
                f'#set page(width: {px}pt, height: {px}pt, margin: 0pt, fill: none)\n'
                f'#image("e.svg", width: {px}pt)\n', encoding="utf-8")
            out = SITE / name
            subprocess.run(["typst", "compile", "--root", str(REPO), "--ppi", "288",
                            str(scratch / "e.typ"), str(out)], check=True)
            from PIL import Image

            img = Image.open(out).convert("RGBA").resize((px, px), Image.LANCZOS)
            if radius == 0:
                img = img.convert("RGB")
            img.save(out, optimize=True)
            print(f"{name}: {px} x {px}, {out.stat().st_size} B")
    finally:
        shutil.rmtree(scratch, ignore_errors=True)


def og():
    typst_png(HERE / "og.typ", SITE / "og.png", 1200, 630, 144, typst_fonts())


STEPS = {"figs": figs, "fonts": fonts, "icons": icons, "og": og}

if __name__ == "__main__":
    WORK.mkdir(parents=True, exist_ok=True)
    for step in sys.argv[1:] or STEPS:
        STEPS[step]()
