import AppKit

private let displayKeys: Set<String> = [
  "video.scaling", "video.subpixel_scroll", "video.crt_mask",
  "video.crt_mask_strength", "video.crt_vignette", "video.crt_corners",
]

// Only read display options. A missing or malformed file falls back to the
// engine defaults. Sample renders never consult a user's preferences.
func displayOptions(_ ini: String) -> [String: String] {
  var section = ""
  var values = [String: String]()
  for raw in ini.split(whereSeparator: { $0.isNewline }) {
    let line = raw.prefix { $0 != ";" && $0 != "#" }.trimmingCharacters(in: .whitespaces)
      .lowercased()
    if line.hasPrefix("[") && line.hasSuffix("]") {
      section = line.dropFirst().dropLast().trimmingCharacters(in: .whitespaces)
    } else if let i = line.firstIndex(of: "=") {
      let key = line[..<i].trimmingCharacters(in: .whitespaces)
      if displayKeys.contains(section + "." + key) {
        values[section + "." + key] = line[line.index(after: i)...].trimmingCharacters(
          in: .whitespaces)
      }
    }
  }
  return values
}

struct ProfilePreview {
  let smooth, subpixel, closeUp: Bool
  let glass: Glass?
  var rate: Double { subpixel ? 60 : 24 }
  var detail: String? {
    guard closeUp else { return nil }
    return "Atual  ·  " + (smooth ? "Suave" : "Nítido")
      + (subpixel ? "  ·  Subpíxel" : "  ·  Passo inteiro")
      + (glass == nil ? "" : "  ·  CRT")
  }
  static func load(sample: Bool) -> [Self] {
    let url = FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Library/Application Support/UltimateSWS/SWOS.ini")
    return profiles(sample ? "" : (try? String(contentsOf: url, encoding: .utf8)) ?? "")
  }
  static func profiles(_ ini: String) -> [Self] {
    let v = displayOptions(ini)
    let smooth = v["video.scaling"] != "sharp"
    let subpixel = !["0", "no", "false", "off"].contains(v["video.subpixel_scroll"] ?? "")
    func percent(_ key: String, _ fallback: Int = 0) -> Int {
      min(100, max(0, Int(v["video.crt_" + key] ?? "") ?? fallback))
    }
    let mask = v["video.crt_mask"] ?? "off"
    let strength = percent("mask_strength", 45)
    let vignette = Double(percent("vignette")) / 100
    let corners = Double(percent("corners")) / 100
    let grille = ["slot", "aperture"].contains(mask)
    let active = (grille || mask == "scanlines") && strength > 0
    var glass: Glass?
    if active || vignette > 0 || corners > 0 {
      let half = hypot(480.0, 171.0)
      let radius = half * 0.18 * corners
      let dim = 255 - strength * 255 / 100
      glass = Glass { x, y in
        var c = SIMD3<Int>(repeating: 255)
        if grille {
          let offset = mask == "slot" && (y / 2) % 2 == 1 ? 2 : 0
          c = SIMD3<Int>(repeating: dim)
          c[(x + offset) % 3] = 255
          if mask == "slot" && y % 3 == 2 { c = (c &* dim) / 255 }
        } else if mask == "scanlines" {
          c = SIMD3<Int>(repeating: 255 - (255 - dim) * (y % 3) / 2)
        }
        let dx = abs(Double(x) - 479.5)
        let dy = abs(Double(y) - 170.5)
        let falloff = max(0, (hypot(dx, dy) / half - 0.30) / 0.70)
        var gain = 1 - vignette * falloff * falloff
        if radius > 0 {
          let d = hypot(max(0, dx - 480 + radius), max(0, dy - 171 + radius)) - radius
          gain *= max(0, min(1, 1 - d / (half * 0.01)))
        }
        return (c &* Int(255 * gain)) / 255
      }
    }
    return [
      Self(smooth: true, subpixel: true, closeUp: false, glass: glass),
      Self(smooth: false, subpixel: false, closeUp: false, glass: glass),
      Self(smooth: smooth, subpixel: subpixel, closeUp: true, glass: glass),
    ]
  }
  func frameTime(_ t: Double) -> Double { t }
  func draw(_ c: CGContext, _ scene: CGImage, _ t: Double) {
    // Match the sampling, not a fictional third filter. Current uses a
    // touchline close-up even when the saved settings match a preset.
    let scale = closeUp ? 4.0 : 3.28
    let run = t.truncatingRemainder(dividingBy: 5.6)
    let phase = min(1, max(0, (run - 0.18) / 1.8)) - min(1, max(0, (run - 3.5) / 1.8))
    let pan = (phase - 0.5) * (closeUp ? 62 : 28)
    var x = 711 - 237 * scale + pan
    var y = 171 - 57 * scale - (closeUp ? 27 : 0) + (closeUp ? 8 : 3) * sin(t * 2 * Double.pi / 5.6)
    if !subpixel {
      x = (x / scale).rounded() * scale
      y = (y / scale).rounded() * scale
    }
    if !smooth && !closeUp {
      c.draw(scene, in: bannerRect)
    } else {
      c.draw(scene, in: CGRect(x: x, y: y, width: 320 * scale, height: 114 * scale))
    }
    glass?.apply(c)
  }
  static func check() {
    let saved = profiles(
      "[video]\r\nScaling = SHARP\r\nsubpixel_scroll=no ; saved\ncrt_mask=slot\n[chat]\nscaling=smooth"
    )
    precondition(saved[0].smooth && !saved[1].smooth && !saved[2].smooth && !saved[2].subpixel)
    precondition(saved.allSatisfy { $0.glass != nil })
    let defaults = profiles("bad input")[2]
    precondition(defaults.smooth && defaults.subpixel && defaults.glass == nil)
  }
}
