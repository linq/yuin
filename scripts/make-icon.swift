import AppKit
import SwiftUI

/// Renders the Lunar-style macOS App Icon on Apple's 1024×1024 squircle grid
/// (824×824 continuous tile, 185px corner radius, warm-gold Yuin sound-wave emblem on dark mauve + rouge bloom).

struct LunarYuinIconView: View {
  let size: CGFloat

  private var s: CGFloat { size / 1024.0 }

  var body: some View {
    let tileSize = 824 * s
    let cornerRadius = 185 * s

    ZStack {
      ZStack {
        // 1. Base diagonal dark mauve gradient
        LinearGradient(
          colors: [
            Color(red: 0.243, green: 0.192, blue: 0.306), // #3E314E
            Color(red: 0.153, green: 0.129, blue: 0.176), // #27212D
          ],
          startPoint: .topLeading,
          endPoint: .bottomTrailing
        )

        // 2. Atmospheric rouge & lunarYellow bloom
        RadialGradient(
          colors: [
            Color(red: 0.600, green: 0.365, blue: 0.404).opacity(0.46), // #995D67
            Color(red: 0.600, green: 0.365, blue: 0.404).opacity(0.0),
          ],
          center: UnitPoint(x: 0.64, y: 0.32),
          startRadius: 0,
          endRadius: tileSize * 0.68
        )
        RadialGradient(
          colors: [
            Color(red: 1.0, green: 0.835, blue: 0.525).opacity(0.24), // #FFD586
            Color(red: 1.0, green: 0.835, blue: 0.525).opacity(0.0),
          ],
          center: UnitPoint(x: 0.46, y: 0.54),
          startRadius: 0,
          endRadius: tileSize * 0.45
        )

        // 3. Subtle bottom horizon matching main window sweep
        GeometryReader { geo in
          let w = geo.size.width
          let h = geo.size.height
          Path { path in
            path.move(to: CGPoint(x: 0, y: h * 0.89))
            path.addQuadCurve(
              to: CGPoint(x: w, y: h * 0.73),
              control: CGPoint(x: w * 0.56, y: h * 0.85))
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
          }
          .fill(Color.white.opacity(0.055))
        }

        // 4. Sculpted warm-gold Yuin dual sound-wave emblem (~22% breathing margin)
        YuinEmblemShape()
          .fill(
            LinearGradient(
              colors: [
                Color(red: 1.000, green: 0.945, blue: 0.800), // #FFF1CC
                Color(red: 1.000, green: 0.835, blue: 0.525), // #FFD586
                Color(red: 0.965, green: 0.655, blue: 0.176), // #F6A72D
              ],
              startPoint: .top,
              endPoint: .bottom
            )
          )
          .overlay {
            YuinEmblemShape()
              .stroke(
                LinearGradient(
                  colors: [Color.white.opacity(0.45), Color.clear],
                  startPoint: .top, endPoint: .center
                ),
                lineWidth: max(0.5, 2.5 * s)
              )
          }
          .shadow(color: Color.black.opacity(0.35), radius: 18 * s, y: 12 * s)
          .frame(width: tileSize * 0.72, height: tileSize * 0.72)
      }
      .frame(width: tileSize, height: tileSize)
      .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
      .overlay {
        // Inner specular glass rim
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .strokeBorder(
            LinearGradient(
              colors: [
                Color.white.opacity(0.28),
                Color.white.opacity(0.06),
                Color.black.opacity(0.22),
              ],
              startPoint: .top,
              endPoint: .bottom
            ),
            lineWidth: max(0.5, 3 * s)
          )
      }
      .shadow(color: Color.black.opacity(0.34), radius: 24 * s, y: 14 * s)
    }
    .frame(width: size, height: size)
  }
}

/// Yuin's iconic dual flowing sound-wave ribbons normalized to a 1024×1024 coordinate space.
struct YuinEmblemShape: Shape {
  func path(in rect: CGRect) -> Path {
    let sx = rect.width / 1024.0
    let sy = rect.height / 1024.0
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
    }

    var path = Path()
    // Upper flowing wave ribbon
    path.move(to: pt(137, 325))
    path.addCurve(to: pt(214, 282), control1: pt(152, 296), control2: pt(182, 282))
    path.addCurve(to: pt(410, 425), control1: pt(301, 282), control2: pt(362, 361))
    path.addCurve(to: pt(531, 500), control1: pt(450, 481), control2: pt(486, 503))
    path.addCurve(to: pt(693, 403), control1: pt(584, 496), control2: pt(637, 442))
    path.addCurve(to: pt(833, 362), control1: pt(744, 368), control2: pt(790, 351))
    path.addCurve(to: pt(898, 405), control1: pt(866, 368), control2: pt(894, 388))
    path.addCurve(to: pt(863, 421), control1: pt(901, 423), control2: pt(888, 427))
    path.addCurve(to: pt(698, 498), control1: pt(808, 406), control2: pt(754, 447))
    path.addCurve(to: pt(524, 599), control1: pt(636, 555), control2: pt(583, 598))
    path.addCurve(to: pt(326, 484), control1: pt(439, 600), control2: pt(380, 554))
    path.addCurve(to: pt(179, 394), control1: pt(274, 417), control2: pt(230, 407))
    path.addCurve(to: pt(137, 325), control1: pt(143, 385), control2: pt(117, 368))
    path.closeSubpath()

    // Lower resonant echo ribbon
    path.move(to: pt(325, 658))
    path.addCurve(to: pt(375, 663), control1: pt(341, 645), control2: pt(355, 652))
    path.addCurve(to: pt(520, 669), control1: pt(431, 694), control2: pt(475, 692))
    path.addCurve(to: pt(677, 562), control1: pt(574, 641), control2: pt(625, 593))
    path.addCurve(to: pt(820, 552), control1: pt(731, 530), control2: pt(781, 529))
    path.addCurve(to: pt(861, 612), control1: pt(846, 567), control2: pt(867, 589))
    path.addCurve(to: pt(813, 619), control1: pt(856, 631), control2: pt(837, 628))
    path.addCurve(to: pt(680, 670), control1: pt(769, 599), control2: pt(726, 629))
    path.addCurve(to: pt(510, 784), control1: pt(623, 721), control2: pt(567, 772))
    path.addCurve(to: pt(336, 713), control1: pt(438, 799), control2: pt(375, 764))
    path.addCurve(to: pt(325, 658), control1: pt(318, 690), control2: pt(301, 676))
    path.closeSubpath()

    return path
  }
}

@MainActor
func renderIcon() throws {
  let directory = URL(fileURLWithPath: CommandLine.arguments[1])
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

  for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
      let pixels = points * scale
      let renderer = ImageRenderer(content: LunarYuinIconView(size: CGFloat(pixels)))
      renderer.scale = 1.0
      guard let cgImage = renderer.cgImage else {
        fatalError("Failed to render icon at \(pixels)px")
      }
      let bitmap = NSBitmapImageRep(cgImage: cgImage)
      bitmap.size = NSSize(width: pixels, height: pixels)
      guard let data = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG at \(pixels)px")
      }
      let suffix = scale == 2 ? "@2x" : ""
      try data.write(to: directory.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
    }
  }
}

_ = NSApplication.shared
try MainActor.assumeIsolated {
  try renderIcon()
}
