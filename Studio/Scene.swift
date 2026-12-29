import Foundation

// A small stand, an overhead goal and a cut-back across the six-yard box.
func drawScenery(_ p: Pixel) {
  var seed: UInt32 = 4098
  func sample(_ bound: Int) -> Int {
    seed = seed &* 1_664_525 &+ 1_013_904_223
    return Int(seed >> 10) % bound
  }
  for y in 0..<114 {
    let stripe = ((y + 9) / 16) % 2
    p.rect(0, y, 320, 1, stripe == 0 ? 0x249345 : 0x27843e)
  }
  for _ in 0..<950 {
    let x = sample(320)
    let y = sample(114)
    p.rect(x, y, 1 + sample(2), 1, [0x298c43, 0x21833f, 0x379948][sample(3)])
  }
  let white = 0xfffbc3
  p.rect(0, 0, 320, 15, 0x132331)
  let crowd = [0x93d8ff, 0xd94731, 0xc0e7dc, 0xf5af5d, 0x3153ae, 0x404268, 0x304759]
  for j in 0..<3 {
    for i in 0..<81 {
      let x = 4 * i + sample(3)
      let y = j * 4 + sample(2)
      p.rect(x, y, 2, 2, sample(3) == 1 ? 0xb8794e : 0xf2bc82)
      p.rect(x - 1, y + 2, 4, 2, crowd[sample(crowd.count)])
      p.rect(x, y, 2, 1, 0x493238)
    }
  }
  for x in stride(from: 0, to: 320, by: 52) {
    p.rect(x, 0, 3, 14, 0x252948)
    p.rect(x, 1, 1, 14, 0x9ca7a9)
    p.rect(x, 13, 51, 7, 0x15233b)
    let red = (x / 52) % 2 == 0
    p.rect(x, 13, 50, 5, red ? 0xb02c20 : 0x154886)
    for k in 0..<5 {
      p.line(x + 3 + k * 4, 17, x + 7 + k * 4, 13, 0xfffcce)
      p.line(x + 4 + k * 4, 17, x + 8 + k * 4, 13, 0xfffcce)
    }
    p.rect(x + 27, 15, 20, 1, 0xdaf1df)
  }
  p.rect(0, 20, 320, 2, 0x175936)
  p.rect(0, 26, 320, 1, white)
  for (dx, y) in [(66, 78), (30, 45)] {
    for x in [234 - dx, 234 + dx] { p.rect(x, 26, 1, y - 25, white) }
    p.rect(234 - dx, y, dx * 2, 1, white)
  }
  p.rect(233, 60, 3, 2, white)
  for x in -18...18 {
    let y = 60 + Int(sqrt(Double(26 * 26 - x * x)).rounded())
    p.dot(234 + x, y, white)
  }
  // Shaded net stretched back from the posts.
  p.rect(219, 18, 31, 9, 0x134c38)
  p.rect(219, 13, 31, 5, 0x132638)
  for i in 0...10 {
    let x = 219 + i * 3
    p.line(x, 12, x, 26, 0x859e9d)
  }
  for y in stride(from: 12, to: 26, by: 3) { p.rect(219, y, 31, 1, 0x87a999) }
  for x in [218, 249] {
    p.rect(x + 2, 18, 2, 10, 0x12553d)
    p.rect(x, 16, 2, 11, 0xf8fcef)
    p.line(x, 16, x + 1, 12, white)
  }
  p.rect(218, 15, 33, 2, 0xffffff)
  p.rect(218, 17, 33, 1, 0x89b4cb)
}

private let footballer = [
  "..hhhh..",
  ".hhhhhh.",
  ".hffffh.",
  "..fssf..",
  ".wccccw.",
  "fcwwwwcf",
  "f.cccc.f",
  "..dddd..",
  "..kkkk..",
  ".kk..kk.",
]

private func player(_ p: Pixel, _ x: Int, _ y: Int, _ away: Bool, _ tick: Int, _ id: Int) {
  let light = id % 4 != 0
  let shirt = away ? 0x2666d4 : 0xe4392a
  let trim = away ? 0xffedb5 : 0xfffbef
  let face = light ? 0xffc991 : 0xb87349
  let palette: [Character: Int] = [
    "h": id % 3 == 2 ? 0xfab94f : 0x39212c, "f": face, "s": light ? 0xd8875b : 0x773c2a,
    "w": trim, "c": shirt, "d": away ? 0x123a92 : 0x922233, "k": away ? 0xf0f0ef : 0x172239,
  ]
  p.oval(x + 2, y, 5, 2, 0x125536)
  let lift = ((tick + id * 2) / 3) % 3 - 1
  let run = ((tick + id) / 3) % 2
  p.sprite(x - 4, y - 12 + run, footballer, palette)
  for side in [-1, 1] {
    p.rect(x - 1 + side * 2, y - 2, 2, 2 + lift * side, shirt)
    p.rect(x - 1 + side * 2, y + lift * side, 2, 1, 0x101324)
  }
}

func drawAction(_ p: Pixel, _ t: Double, _ u: Double, _ boost: Double) {
  let tick = Int(t * 18)
  let run = t.truncatingRemainder(dividingBy: 5.6)
  let pass = min(1, max(0, (run - 0.18) / 0.88))
  let shot = min(1, max(0, (run - 1.42) / 0.52))
  let reset = min(1, max(0, (run - 3.5) / 1.8))
  let breakaway = pass - reset
  let bob = Int((sin(3 * t) * 2).rounded())
  let entry = Int(20 * pow(1 - u, 2))
  let team = [
    (269, 73, false, -3, -9), (234, 68, false, 10, -16), (191, 55, false, 7, -4),
    (215, 94, false, 7, -3), (302, 103, false, -7, -9), (220, 52, true, 6, -6),
    (263, 48, true, -6, 5), (199, 78, true, 5, 1), (253, 86, true, -9, -9),
    (284, 60, true, -4, 4), (180, 103, true, 5, -4),
  ]
  for (id, pl) in team.enumerated() {
    let drift = id == 0 || id == 1 ? 0 : (id % 2 == 0 ? bob : -bob)
    let x = pl.0 + Int(Double(pl.3) * breakaway) + drift
    let y = pl.1 + Int(Double(pl.4) * breakaway) + entry
    player(p, x, y, pl.2, tick, id)
  }
  let dive = min(1, max(0, (run - 1.52) / 0.45)) - min(1, max(0, (run - 2.8) / 0.8))
  let gx = 236 - Int(7 * dive)
  p.oval(gx + 2, 34, 6, 2, 0x155138)
  let keeper =
    dive > 0.45
    ? [
      "....kk.........", "...kffkyyyy.kk.", "wwyfssyyyyykkyk", "wwyyyyyyyyy.kk.", ".............yy",
    ]
    : [
      "...kkkk...", "..kffffk..", "w..fssf..w", "yyyyyyyyyy", "..yyyyyy..", "..ykyyky..",
      "..yyyyyy..", "..kkkkkk..", "..kk..kk..", "..yy..yy..", "..kk..kk..",
    ]
  p.sprite(
    gx - keeper[0].count / 2, 34 - keeper.count, keeper,
    ["k": 0x201c2a, "y": 0xffde26, "f": 0xffbb79, "s": 0xa95832, "w": 0xfffbfe])
  let bx = 265 - Int(24 * pass) - Int(17 * shot) + Int(41 * reset)
  let by = 62 - Int(15 * pass) - Int(24 * shot) + Int(39 * reset) + entry
  let lift = Int(
    5 * sin(pass * Double.pi) + 6 * sin(shot * Double.pi) + 4 * sin(reset * Double.pi) + 4 * boost)
  p.oval(bx + 1, by + 1, 2, 1, 0x124b35)
  p.sprite(
    bx - 2, by - lift - 3, [".kkk.", "kwwwk", "kwkwk", "kwwsk", ".ksk."],
    ["k": 0x13182c, "w": 0xffffff, "s": 0xc1cfcd])
  if run > 1.94 && run < 3.2 {
    for n in 0..<28 {
      let x = 174 + (n * 47) % 134
      let y = (tick * 2 + n * 13) % 29
      p.rect(x, y, 1, 2, n % 2 == 0 ? 0xffede5 : 0xff6146)
    }
  }
}
