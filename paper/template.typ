// MIT / NeurIPS-style Academic Monograph Template in Typst

#let thm-counter = counter("theorem")
#let alg-counter = counter("algorithm")

#let monograph(
  title: "",
  subtitle: none,
  running-title: "",
  author: "",
  affiliation: "",
  email: "",
  collab: "",
  date: "",
  artifacts: none,
  abstract: [],
  body,
) = {
  set document(title: title, author: author)
  set page(
    paper: "us-letter",
    margin: (left: 1.18in, right: 1.18in, top: 0.9in, bottom: 0.9in),
    header: context {
      if counter(page).get().first() > 1 {
        set text(size: 8.3pt, fill: luma(95))
        grid(
          columns: (1fr, auto),
          align: (left, right),
          [#running-title],
          [#counter(page).display()],
        )
        v(-6pt)
        line(length: 100%, stroke: 0.4pt + luma(180))
      }
    },
    footer: context {
      if counter(page).get().first() == 1 {
        set text(size: 8.3pt, fill: luma(95))
        align(center)[Preprint · Technical Monograph · #date]
      }
    },
  )

  set text(
    font: ("New Computer Modern", "DejaVu Serif"),
    size: 9.8pt,
    fill: luma(18),
    lang: "en",
  )
  show raw: set text(font: "DejaVu Sans Mono", size: 0.9em)
  set par(justify: true, leading: 0.6em, spacing: 0.8em)
  set heading(numbering: "1.1")
  set math.equation(numbering: "(1)")
  set figure(placement: auto)

  show heading.where(level: 1): it => {
    block(above: 1.35em, below: 0.55em, sticky: true)[
      #set text(size: 11.8pt, weight: "bold")
      #set par(justify: false)
      #it
    ]
  }
  show heading.where(level: 2): it => {
    block(above: 1.05em, below: 0.42em, sticky: true)[
      #set text(size: 10.3pt, weight: "bold")
      #set par(justify: false)
      #it
    ]
  }
  show heading.where(level: 3): it => {
    block(above: 0.85em, below: 0.34em, sticky: true)[
      #set text(size: 9.6pt, weight: "bold")
      #set par(justify: false)
      #it
    ]
  }

  show figure.caption: it => {
    set text(size: 8.5pt, fill: luma(40))
    pad(x: 0.08in, it)
  }

  show link: it => text(fill: rgb("#cc1414"), it)

  // Title block
  align(center)[
    #image("../logo/encryption-red.svg", width: 2.25in)
  ]
  v(0.35em)
  line(length: 100%, stroke: 2.0pt + black)
  v(0.42em)
  align(center)[
    #set par(justify: false, leading: 0.42em)
    #text(size: 15.0pt, weight: "bold", hyphenate: false)[#title]
    #if subtitle != none {
      v(0.28em)
      text(size: 9.8pt, fill: luma(60))[#subtitle]
    }
  ]
  v(0.38em)
  line(length: 100%, stroke: 0.75pt + black)
  v(0.48em)

  align(center)[
    #set par(justify: false, leading: 0.46em)
    #text(size: 10.3pt, weight: "bold")[#author] \
    #v(0.16em)
    #box(baseline: 22%, image("../logo/chony.png", height: 13.5pt)) #h(3pt) #text(size: 9.3pt)[A research by *#affiliation*] · #text(size: 8.8pt, font: "DejaVu Sans Mono")[#email] \
    #v(0.16em)
    #text(size: 8.3pt, style: "italic", fill: luma(70))[#collab] \
    #if artifacts != none {
      v(0.14em)
      text(size: 8.1pt, fill: luma(85))[#date · #artifacts]
    }
  ]

  v(0.55em)

  // Indented Abstract (fits cleanly on page 1)
  pad(x: 0.3in)[
    #align(center)[#text(size: 10.2pt, weight: "bold")[Abstract]]
    #v(0.15em)
    #set text(size: 9.0pt)
    #set par(leading: 0.52em, spacing: 0.58em)
    #abstract
  ]

  v(0.75em)
  body
}

// Formal environments
#let env-box(kind, name: none, accent: rgb("#1a4d8f"), body) = {
  thm-counter.step()
  v(0.45em, weak: true)
  block(
    width: 100%,
    inset: (left: 8pt, right: 6pt, top: 5pt, bottom: 5pt),
    stroke: (left: 1.5pt + accent),
    fill: luma(249),
    breakable: true,
  )[
    #context {
      let n = thm-counter.display()
      let title-str = if name != none { [#kind #n (#name).] } else { [#kind #n.] }
      [*#title-str* ]
    }
    #emph(body)
  ]
  v(0.45em, weak: true)
}

#let theorem(name: none, body) = env-box("Theorem", name: name, body)
#let lemma(name: none, body) = env-box("Lemma", name: name, body)
#let proposition(name: none, body) = env-box("Proposition", name: name, body)
#let corollary(name: none, body) = env-box("Corollary", name: name, body)
#let conjecture(name: none, body) = env-box("Conjecture", name: name, accent: rgb("#b86b11"), body)

#let definition(name: none, body) = {
  thm-counter.step()
  v(0.45em, weak: true)
  block(
    width: 100%,
    inset: (left: 8pt, right: 6pt, top: 5pt, bottom: 5pt),
    stroke: (left: 1.5pt + luma(120)),
    fill: luma(251),
    breakable: true,
  )[
    #context {
      let n = thm-counter.display()
      let title-str = if name != none { [Definition #n (#name).] } else { [Definition #n.] }
      [*#title-str* ]
    }
    #body
  ]
  v(0.45em, weak: true)
}

#let finding(name: none, body) = {
  v(0.45em, weak: true)
  block(
    width: 100%,
    inset: (left: 8pt, right: 6pt, top: 5pt, bottom: 5pt),
    stroke: (left: 1.5pt + rgb("#b83a2d")),
    fill: rgb("#fdf8f7"),
    breakable: true,
  )[
    #let hdr = if name != none { [*Obstruction (#name).* ] } else { [*Obstruction.* ] }
    #hdr #body
  ]
  v(0.45em, weak: true)
}

#let remark(name: none, body) = {
  v(0.35em, weak: true)
  block(width: 100%, breakable: true)[
    #let hdr = if name != none { [*Remark (#name).* ] } else { [*Remark.* ] }
    #hdr #body
  ]
  v(0.35em, weak: true)
}

#let proof(body) = {
  v(0.2em, weak: true)
  block(width: 100%, breakable: true)[
    _Proof._ #body #h(1fr) $square$
  ]
  v(0.5em, weak: true)
}

#let algorithm(title, inputs: none, outputs: none, body) = {
  alg-counter.step()
  v(0.55em, weak: true)
  block(width: 100%, breakable: true)[
    #line(length: 100%, stroke: 0.9pt + black)
    #v(-4pt)
    #context [
      #text(size: 9.1pt, weight: "bold")[Algorithm #alg-counter.display(): #title]
    ]
    #v(-4pt)
    #line(length: 100%, stroke: 0.45pt + black)
    #set text(size: 8.7pt)
    #set par(leading: 0.52em, spacing: 0.35em)
    #if inputs != none [ *Input:* #inputs \ ]
    #if outputs != none [ *Output:* #outputs \ ]
    #v(0.2em)
    #body
    #v(4pt)
    #line(length: 100%, stroke: 0.9pt + black)
  ]
  v(0.55em, weak: true)
}

#let booktabs(columns: auto, align: auto, text-size: 8.1pt, header: (), rows: ()) = {
  set text(size: text-size)
  table(
    columns: columns,
    align: align,
    stroke: (_, y) => (
      top: if y == 0 { 0.9pt + black } else if y == 1 { 0.45pt + black } else { none },
      bottom: if y == rows.len() { 0.9pt + black } else { none },
    ),
    inset: (x: 4pt, y: 3.4pt),
    ..header.map(h => [*#h*]),
    ..rows.flatten(),
  )
}
