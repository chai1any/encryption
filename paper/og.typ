// Open Graph card for encryption.red (1200 x 630).
// Build: python3 paper/build_site_assets.py og
#let red = rgb("#FF1A1A")
#let paper = rgb("#f6f3ec")
#let soft = rgb("#b4aea2")
#let mute = rgb("#807a6f")
#let hair = rgb("#2e2c29")

#set page(width: 1200pt, height: 630pt, margin: 0pt, fill: rgb("#0d0d0d"))
#set text(font: "Newsreader Text", fill: paper, size: 20pt, hyphenate: false)
#set par(leading: 0.5em, spacing: 0pt)

#let label(body, fill: mute) = text(
  font: "JetBrains Mono", size: 13.5pt, tracking: 1.6pt, fill: fill, upper(body),
)
#let stat(value, unit, name, note) = [
  #text(font: "Newsreader Display", weight: 300, size: 60pt, fill: paper)[#value]#h(7pt)#text(
    font: "Newsreader Display", weight: 300, size: 30pt, fill: soft)[#unit]
  #v(20pt)
  #label(name, fill: red)
  #v(12pt)
  #text(size: 17.5pt, fill: soft)[#note]
]

#place(top + left, rect(width: 100%, height: 6pt, fill: red))

#pad(left: 72pt, right: 72pt, top: 58pt, bottom: 44pt)[
  #grid(
    columns: (1fr, auto),
    label[Technical monograph · December 2026], label[NIST Category 5 · Post-quantum KEMs],
  )
  #v(44pt)
  #image("../logo/encryption-red.svg", width: 100%)
  #v(54pt)
  #text(font: "Newsreader Display", weight: 300, size: 50pt, fill: paper)[
    Beyond Lattice Monoculture at NIST Category 5
  ]
  #v(24pt)
  #text(font: "Newsreader Display", weight: 300, style: "italic", size: 25pt, fill: soft)[
    A nine-round falsification search, Support-Rounded Ideal-LRPC, and AVX-512 IFMA for MIKE-V
  ]
  #v(1fr)
  #line(length: 100%, stroke: 0.9pt + hair)
  #v(26pt)
  #grid(
    columns: (1fr, 1fr, 1.12fr),
    column-gutter: 40pt,
    stat[2,063][B][RR-ILRPC-97-89 (v2)][−34.2% vs ML-KEM-1024 \ 98.6 µs CT-2 · ephemeral],
    stat[2,395][B][RR-ILRPC-103-97 (v2)][−23.6% vs ML-KEM-1024 \ 270.9 µs CT-3 · modeled 2⁻¹³⁵·⁷],
    stat[320][B][FastMIKE-V + our IFMA engine][−89.8% vs ML-KEM-1024 \ 9.05 / 6.36 ms DH Encaps / Decaps],
  )
  #v(26pt)
  #grid(
    columns: (1fr, auto),
    label[Chaitanya Mishra · Aditya Singh Bhandari (Mony) · Chony],
    label(fill: red)[encryption.red],
  )
]
