// Plain, minimalist Open Graph card for encryption.red (1200 x 630).
#set page(width: 1200pt, height: 630pt, margin: 0pt, fill: rgb("#faf8f3"))
#set text(font: ("DejaVu Sans", "Helvetica", "Arial"), fill: rgb("#222222"), hyphenate: false)

#align(center + horizon)[
  #block(width: 82%)[
    #align(center)[
      #image("../logo/encryption-red.svg", width: 88%)
      #v(34pt)
      #text(size: 26pt, fill: rgb("#444444"))[Post-Quantum Cryptography Beyond Lattices]
    ]
  ]
]

#place(bottom + center, dy: -46pt)[
  #box(baseline: 20%, image("../logo/chony.png", height: 24pt))
  #h(10pt)
  #text(size: 18pt, fill: rgb("#666666"))[A research by #text(weight: "bold", fill: rgb("#222222"))[Chony Inc]]
]
