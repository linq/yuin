import AppKit
import SwiftUI

enum MusicAccent {
  static let native = LunarColors.dynamicAccent
  static let color = Color(nsColor: native)
}

struct MusicCollectionActionStyle: ButtonStyle {
  var prominent = false
  var onHero = false
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.isEnabled) private var enabled
  @Environment(\.isFocused) private var focused
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hovered = false

  func makeBody(configuration: Configuration) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let fill: Color = {
      if prominent {
        return LunarColors.lunarYellow
      }
      if onHero {
        return Color.white.opacity(hovered ? 0.24 : 0.16)
      }
      return hovered ? palette.pillBackground.opacity(0.95) : palette.pillBackground
    }()
    let foreground: Color = {
      if prominent { return palette.inkOnGold }
      if onHero { return .white }
      return palette.textPrimary
    }()

    configuration.label
      .font(.system(size: 13, weight: .bold, design: .rounded))
      .padding(.horizontal, 16)
      .frame(minWidth: 82, minHeight: 34)
      .foregroundStyle(foreground)
      .background(Capsule().fill(fill))
      .overlay {
        Capsule()
          .fill(
            Color.black.opacity(configuration.isPressed ? 0.12 : hovered && prominent ? 0.05 : 0)
          )
          .allowsHitTesting(false)
        if focused {
          RoundedRectangle(cornerRadius: 17, style: .circular)
            .strokeBorder(LunarColors.lunarYellow.opacity(0.8), lineWidth: 2.5)
            .padding(-2.5)
            .allowsHitTesting(false)
        }
      }
      .opacity(enabled ? 1 : 0.38)
      .scaleEffect(configuration.isPressed && enabled ? 0.98 : 1)
      .contentShape(Capsule())
      .onHover { hovered = $0 && enabled }
      .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
  }
}
