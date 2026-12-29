import AppKit
import CoreText

typealias F = CGFloat
func hue(_ code: Int, _ a: F = 1) -> NSColor {
  NSColor(
    srgbRed: F(code >> 16 & 255) / 255, green: F(code >> 8 & 255) / 255,
    blue: F(code & 255) / 255, alpha: a)
}
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ colors: [Int]) -> CGGradient {
  CGGradient(colorsSpace: rgb, colors: colors.map { hue($0).cgColor } as CFArray, locations: nil)!
}
func fill(_ c: CGContext, _ p: CGPath, _ colors: [Int]) {
  c.saveGState()
  let b = p.boundingBoxOfPath
  c.addPath(p)
  c.clip()
  c.drawLinearGradient(
    gradient(colors), start: CGPoint(x: 0, y: b.minY), end: CGPoint(x: 0, y: b.maxY), options: [])
  c.restoreGState()
}
func studioBox(_ c: CGContext, _ b: CGRect, _ r: F, _ color: Int, _ a: F = 1) {
  c.setFillColor(hue(color, a).cgColor)
  c.addPath(CGPath(roundedRect: b, cornerWidth: r, cornerHeight: r, transform: nil))
  c.fillPath()
}
struct Ink {
  let c: CGContext
  func box(_ x: F, _ y: F, _ w: F, _ h: F, _ k: Int, _ a: F = 1) {
    c.setFillColor(hue(k, a).cgColor)
    c.fill(CGRect(x: x, y: y, width: w, height: h))
  }
  func line(_ x: F, _ y: F, _ u: F, _ v: F, _ k: Int, _ w: F = 1, _ a: F = 1) {
    c.setLineWidth(w)
    c.setStrokeColor(hue(k, a).cgColor)
    c.move(to: CGPoint(x: x, y: y))
    c.addLine(to: CGPoint(x: u, y: v))
    c.strokePath()
  }
  func orb(_ x: F, _ y: F, _ r: F, _ colors: [Int]) {
    fill(
      c, CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil),
      colors)
  }
  func halo(_ x: F, _ y: F, _ radius: F, _ k: Int, _ a: F) {
    let g = CGGradient(
      colorsSpace: rgb, colors: [hue(k, a).cgColor, hue(k, 0).cgColor] as CFArray, locations: nil)!
    let center = CGPoint(x: x, y: y)
    c.drawRadialGradient(
      g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
  }
  func poly(_ pts: [F], _ k: Int, _ a: F = 1) {
    c.setFillColor(hue(k, a).cgColor)
    c.move(to: CGPoint(x: pts[0], y: pts[1]))
    for i in stride(from: 2, to: pts.count, by: 2) {
      c.addLine(to: CGPoint(x: pts[i], y: pts[i + 1]))
    }
    c.closePath()
    c.fillPath()
  }
  func band(_ y: F, _ h: F, _ colors: [Int]) {
    fill(c, CGPath(rect: CGRect(x: 0, y: y, width: 960, height: h), transform: nil), colors)
  }
}

private struct Dice {
  var state: UInt64 = 9621
  mutating func next(_ max: F) -> F {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return F(state >> 40) / 16_777_216 * max
  }
}

// Build the 12 pentagons and 20 hexagons by truncating an icosahedron.
private typealias Vec = SIMD3<Double>
private func norm(_ a: Vec) -> Vec { a / sqrt((a * a).sum()) }
private func cross(_ a: Vec, _ b: Vec) -> Vec {
  Vec(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}
private let leather: [[Vec]] = {
  var verts = [Vec]()
  var faces = [[Vec]]()
  for a in [-1.0, 1.0] {
    for b in [-1.0, 1.0] {
      let p = b * (1 + sqrt(5.0)) / 2
      verts += [Vec(0, a, p), Vec(a, p, 0), Vec(p, 0, a)]
    }
  }
  func edge(_ i: Int, _ j: Int) -> Bool {
    let d = verts[i] - verts[j]
    return abs((d * d).sum() - 4) < 0.001
  }
  func corner(_ i: Int, _ j: Int) -> Vec { norm(2 * verts[i] + verts[j]) }
  for i in verts.indices {
    let neighbors = verts.indices.filter { edge(i, $0) }
    let axis = norm(verts[i])
    let tangent = norm(cross(axis, Vec(0.13, 0.87, 0.24)))
    let v = cross(axis, tangent)
    func angle(_ p: Vec) -> Double { atan2((p * v).sum(), (p * tangent).sum()) }
    faces.append(neighbors.map { corner(i, $0) }.sorted { angle($0) < angle($1) })
    for j in neighbors where j > i {
      for k in neighbors where k > j && edge(j, k) {
        faces.append([
          corner(i, j), corner(j, i), corner(j, k), corner(k, j), corner(k, i), corner(i, k),
        ])
      }
    }
  }
  return faces.map { face in
    var pts = [Vec]()
    for j in face.indices {
      let p = face[j]
      let q = face[(j + 1) % face.count]
      for k in 0..<7 { pts.append(norm(p + (q - p) * (Double(k) / 7))) }
    }
    return pts
  }
}()

func football(_ c: CGContext, _ t: F, spin: F) {
  let a = Double(t) * 0.43 + Double(spin) + 0.12
  let b = Double(t) * 0.28 + 0.38
  let x: F = 716
  let y: F = 161 + sin(t * 1.22) * 6
  let r: F = 122
  let d = Ink(c: c)
  for i in 0..<16 {
    let k = F(i)
    let u = 560 + (k * 84 + t * 165).truncatingRemainder(dividingBy: 375)
    d.line(
      u, 292 - k * 9, u + 68 + k * 5, 252 - k * 10, 0x68ffbb,
      1 + k.truncatingRemainder(dividingBy: 4), 0.38)
  }
  d.halo(x, y, r + 60, 0x57ffc8, 0.66)
  let ellipse = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
  c.saveGState()
  c.setFillColor(hue(0x213035).cgColor)
  c.fillEllipse(in: ellipse)
  c.addEllipse(in: ellipse)
  c.clip()
  func rot(_ p: Vec) -> Vec {
    let s = cos(a) * p.x + sin(a) * p.z
    let z = -sin(a) * p.x + cos(a) * p.z
    return Vec(s, cos(b) * p.y - sin(b) * z, sin(b) * p.y + cos(b) * z)
  }
  var panels = [(Double, [Vec])]()
  for face in leather {
    let f = face.map(rot)
    if f.contains(where: { $0.z > 0 }) {
      panels.append((f.map(\.z).reduce(0, +) / Double(f.count), f))
    }
  }
  for (depth, f) in panels.sorted(by: { $0.0 < $1.0 }) {
    let p = CGMutablePath()
    for (i, v) in f.enumerated() {
      let scale = v.z < 0 ? 1 / max(0.01, hypot(v.x, v.y)) : 1
      let q = CGPoint(x: x + F(v.x * scale) * r, y: y + F(v.y * scale) * r)
      if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
    }
    p.closeSubpath()
    let dark = f.count == 35
    c.addPath(p)
    c.setFillColor(hue(dark ? 0x11182e : 0xf1fffa).cgColor)
    c.setStrokeColor(hue(0x1c2840, 0.9).cgColor)
    c.setLineWidth(1.7)
    c.drawPath(using: .fillStroke)
    if depth > 0.15 {
      c.saveGState()
      c.addPath(p)
      c.clip()
      c.translateBy(x: 1.6, y: 2.1)
      c.addPath(p)
      c.setLineWidth(2.6)
      c.setStrokeColor(hue(0x374463, 0.25).cgColor)
      c.strokePath()
      c.restoreGState()
    }
  }
  let g = CGGradient(
    colorsSpace: rgb,
    colors: [hue(0xaffffd, 0.04).cgColor, hue(0x364776, 0.08).cgColor, hue(0x091b40, 0.88).cgColor]
      as CFArray, locations: [0, 0.48, 1])!
  c.drawRadialGradient(
    g, startCenter: CGPoint(x: x - 40, y: y - 60), startRadius: 0,
    endCenter: CGPoint(x: x - 34, y: y - 46), endRadius: r * 1.43, options: [.drawsAfterEndLocation]
  )
  d.halo(x - 52, y - 72, 55, 0xffffff, 0.47)
  c.setLineWidth(12)
  c.setStrokeColor(hue(0x58ffca, 0.48).cgColor)
  c.strokeEllipse(in: ellipse)
  c.setLineWidth(4)
  c.setStrokeColor(hue(0xc8fff5, 0.86).cgColor)
  c.strokeEllipse(in: ellipse)
  c.restoreGState()
}

func backdrop(_ c: CGContext) {
  var rng = Dice()
  let d = Ink(c: c)
  d.band(0, 340, [0x050a20, 0x163378, 0x289389, 0x092439])
  d.halo(650, 150, 360, 0xff6381, 0.21)
  for _ in 0..<(185) {
    let xx = rng.next(960)
    let yy = rng.next(172)
    let s = rng.next(1.8)
    d.box(xx, yy, s, s, 0xdffeff, 0.22 + rng.next(0.72))
    if s > 1.75 {
      d.line(xx - 4, yy, xx + 5, yy, 0xbce7ff, 0.7, 0.72)
      d.line(xx, yy - 5, xx, yy + 5, 0xbce7ff, 0.7, 0.7)
    }
  }

  for i in 0..<2 {
    let x: F = i == 0 ? 512 : 894
    let y: F = i == 0 ? 83 : 57
    d.line(x, y, x + 12, 236, 0x121836, 9)
    d.halo(x, y, 123, 0x79cfff, 0.96)
    for a in -4...4 {
      for b in 0...2 {
        let xx = x + F(a) * 10
        let yy = y + F(b) * 9 - abs(F(a))
        d.box(xx, yy, 8, 7, 0xecfff8)
        d.halo(xx, yy, 14, 0xb7faff, 0.72)
      }
    }
  }
  d.poly([0, 179, 560, 213, 960, 131, 960, 340, 0, 340], 0x101733)
  for i in 0..<1650 {
    let x = rng.next(960)
    let y = 207 - abs(560 - x) * 0.17 + rng.next(55)
    d.box(
      x, y, 2 + rng.next(4), 1 + rng.next(3), [0xc0eaff, 0x69edcd, 0x3f57a8, 0xe672bb][i % 4],
      rng.next(0.7))
  }
  d.poly([0, 243, 568, 272, 960, 199, 960, 340, 0, 340], 0x106354)
  for j in 0...12 {
    let x = F(j) * 160 - 400
    d.poly([550, 270, 550, 270, x + 70, 340, x, 340], 0x2bc48b, 0.37)
  }
  d.line(573, 271, 960, 199, 0xc0ffe2, 3)
  d.line(509, 265, 940, 340, 0xc0ffe2, 4)
  d.line(550, 259, 960, 182, 0x52eefe, 5, 0.84)

  let fog = CGGradient(
    colorsSpace: rgb,
    colors: [hue(0x050817, 0.96).cgColor, hue(0x090c23, 0.68).cgColor, hue(0x0b0b21, 0).cgColor]
      as CFArray, locations: [0, 0.5, 1])!
  c.drawLinearGradient(fog, start: .zero, end: CGPoint(x: 618, y: 0), options: [])
}

func letters(
  _ text: String, _ size: F, _ weight: NSFont.Weight = .medium, mono: Bool = false,
  _ color: NSColor, _ x: F, _ y: F, _ spacing: F = 0
) {
  let font =
    mono
    ? NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    : NSFont.systemFont(ofSize: size, weight: weight)
  (text as NSString).draw(
    at: CGPoint(x: x, y: y), withAttributes: [.font: font, .foregroundColor: color, .kern: spacing])
}

// Shape the lettering once at artwork resolution, then apply the metal bands.
private func logo(_ c: CGContext, _ words: String, _ bounds: CGRect, _ accent: Int, _ top: Bool) {
  let f = CTFontCreateWithName("AvenirNext-Heavy" as CFString, 100, nil)
  let chars = Array(words.utf16)
  var glyphs = Array(repeating: CGGlyph(0), count: chars.count)
  CTFontGetGlyphsForCharacters(f, chars, &glyphs, chars.count)
  var widths = Array(repeating: CGSize.zero, count: chars.count)
  CTFontGetAdvancesForGlyphs(f, .horizontal, glyphs, &widths, glyphs.count)
  let path = CGMutablePath()
  var cursor: F = 0
  for (i, g) in glyphs.enumerated() {
    if let shape = CTFontCreatePathForGlyph(f, g, nil) {
      path.addPath(shape, transform: CGAffineTransform(translationX: cursor, y: 0))
    }
    cursor += widths[i].width - 2.1
  }
  let b = path.boundingBoxOfPath
  let shear: F = 0.21
  let sx = (bounds.width - bounds.height * shear) / b.width
  let sy = bounds.height / b.height
  var transform = CGAffineTransform(
    a: sx, b: 0, c: sy * shear, d: -sy, tx: bounds.minX - sx * b.minX, ty: bounds.maxY + sy * b.minY
  )
  guard let p = path.copy(using: &transform) else { return }
  c.saveGState()
  c.setLineJoin(.round)
  for i in [12, 7, 0] {
    c.saveGState()
    c.translateBy(x: -F(i) * 0.46, y: F(i))
    c.setFillColor(hue(i > 7 ? 0x070817 : 0x161b39).cgColor)
    c.setStrokeColor(hue(i == 7 ? 0x41385b : 0x06071a).cgColor)
    c.setLineWidth(7)
    c.addPath(p)
    c.drawPath(using: .fillStroke)
    c.restoreGState()
  }
  c.addPath(p)
  c.setLineWidth(2.4)
  c.setStrokeColor(hue(0xf6ffff).cgColor)
  c.strokePath()
  let colors =
    top
    ? [0xffffff, 0xadcce5, 0x5d84b4, 0xe1fcff, 0xffffff, 0x9ca6c8]
    : [0xffffed, accent, accent, 0x69638d]
  let grad = CGGradient(
    colorsSpace: rgb, colors: colors.map { hue($0).cgColor } as CFArray,
    locations: top ? [0, 0.42, 0.50, 0.52, 0.68, 1] : [0, 0.28, 0.81, 1])!
  c.addPath(p)
  c.clip()
  c.drawLinearGradient(
    grad, start: CGPoint(x: 0, y: bounds.minY), end: CGPoint(x: 0, y: bounds.maxY), options: [])
  c.restoreGState()
}

func plate(_ c: CGContext, _ g: Game) {

  let k = g.accent
  let d = Ink(c: c)
  for i in 0...2 {
    let v = F(i) * 10
    d.poly([46 + v, 45, 52 + v, 45, 58 + v, 32, 52 + v, 32], k, 1 - F(i) * 0.23)
  }
  let genre = "FOOTBALL"
  letters(genre, 13, .bold, mono: true, hue(k), 84, 30, 2.1)
  let first: F = 404
  let second: F = 362
  logo(c, "ULTIMATE", CGRect(x: 45, y: 73, width: first, height: 75), k, true)
  logo(c, "SWS", CGRect(x: 35, y: 159, width: second, height: 95), k, false)
  d.box(42, 294, 19, 2, k)
}

func still(_ scale: F, _ draw: (CGContext) -> Void) -> CGImage {
  let c = CGContext(
    data: nil, width: Int(960 * scale), height: Int(340 * scale), bitsPerComponent: 8,
    bytesPerRow: 0,
    space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.translateBy(x: 0, y: 340 * scale)
  c.scaleBy(x: scale, y: -scale)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
  draw(c)
  NSGraphicsContext.restoreGraphicsState()
  return c.makeImage()!
}

func layerImage(_ c: CGContext, _ frame: CGImage) {
  c.saveGState()
  c.translateBy(x: 0, y: 340)
  c.scaleBy(x: 1, y: -1)
  c.draw(frame, in: CGRect(x: 0, y: 0, width: 960, height: 340))
  c.restoreGState()
}

func animateArt(_ c: CGContext, _ game: Game, _ time: F, arrival: F = 1, boost: F = 0) {
  let ink = Ink(c: c)
  c.saveGState()
  c.clip(to: CGRect(x: 0, y: 0, width: 960, height: 340))
  for j in 0...29 {
    let k = F(j)
    let u = (k * 43 + time * (58 + F(j % 4) * 19)).truncatingRemainder(dividingBy: 520)
    let y = F((j * 97) % 326)
    ink.box(444 + u, y, 2 + F(j % 7), 2, game.accent, 0.38)
  }
  drawSubject(c, time, arrival, boost)
  for j in stride(from: 0, to: 340, by: 3) { ink.box(0, F(j), 960, 0.65, 0x040418, 0.21) }
  let i = (time * 170).truncatingRemainder(dividingBy: 1240) - 120
  ink.box(0, 338, 960, 2, game.accent, 0.83)
  ink.box(i, 338, 108, 2, 0xffffff, 0.95)
  c.restoreGState()
}
