import AppKit
import SwiftUI

/// Central Lunar design palette and dynamic AppKit colors.
/// Derived from Lunar's warm mauve/rouge + lunarYellow system with full Light & Dark parity.
enum LunarColors {
  // MARK: Raw Lunar palette (SwiftUI)
  static let darkMauve = Color(red: 0.165, green: 0.145, blue: 0.169)       // #2A252B
  static let blackMauve = Color(red: 0.118, green: 0.106, blue: 0.122)      // #1E1B1F
  static let mauve = Color(red: 0.239, green: 0.188, blue: 0.298)           // #3D304C
  static let mauveDeep = Color(red: 0.184, green: 0.145, blue: 0.235)       // #2F253C
  static let rouge = Color(red: 0.589, green: 0.358, blue: 0.394)           // #965B64
  static let rougeDeep = Color(red: 0.482, green: 0.286, blue: 0.322)       // #7B4952
  static let lunarYellow = Color(red: 1.000, green: 0.835, blue: 0.525)     // #FFD586
  static let sunYellow = Color(red: 0.992, green: 0.711, blue: 0.227)       // #FDB53A
  static let warmGoldDark = Color(red: 0.780, green: 0.525, blue: 0.125)    // #C78620
  static let wordmarkLight = Color(red: 0.875, green: 0.671, blue: 0.310)   // #DFAB4F
  static let mintGreen = Color(red: 0.329, green: 0.827, blue: 0.506)       // #54D381
  static let mintLight = Color(red: 0.145, green: 0.667, blue: 0.369)       // #25AA5E
  static let coralRed = Color(red: 0.835, green: 0.365, blue: 0.361)        // #D55D5C
  static let alertRed = Color(red: 0.949, green: 0.255, blue: 0.302)        // #F2414D
  static let alertRedDark = Color(red: 0.976, green: 0.416, blue: 0.435)    // #F96A6F
  static let softGray = Color(red: 0.933, green: 0.929, blue: 0.953)        // #EEEDF3
  static let lightInset = Color(red: 0.957, green: 0.957, blue: 0.969)      // #F4F4F7
  static let lightReadout = Color(red: 0.945, green: 0.949, blue: 0.961)    // #F1F2F5
  static let lightTextPrimary = Color(red: 0.165, green: 0.145, blue: 0.196) // #2A2532

  // MARK: Raw Lunar palette (AppKit)
  static let nsDarkMauve = NSColor(srgbRed: 0.165, green: 0.145, blue: 0.169, alpha: 1)
  static let nsBlackMauve = NSColor(srgbRed: 0.118, green: 0.106, blue: 0.122, alpha: 1)
  static let nsMauve = NSColor(srgbRed: 0.239, green: 0.188, blue: 0.298, alpha: 1)
  static let nsMauveDeep = NSColor(srgbRed: 0.184, green: 0.145, blue: 0.235, alpha: 1)
  static let nsRouge = NSColor(srgbRed: 0.589, green: 0.358, blue: 0.394, alpha: 1)
  static let nsLunarYellow = NSColor(srgbRed: 1.000, green: 0.835, blue: 0.525, alpha: 1)
  static let nsSunYellow = NSColor(srgbRed: 0.992, green: 0.711, blue: 0.227, alpha: 1)
  static let nsWarmGoldDark = NSColor(srgbRed: 0.780, green: 0.525, blue: 0.125, alpha: 1)
  static let nsCoralRed = NSColor(srgbRed: 0.835, green: 0.365, blue: 0.361, alpha: 1)
  static let nsSoftGray = NSColor(srgbRed: 0.933, green: 0.929, blue: 0.953, alpha: 1)
  static let nsLightInset = NSColor(srgbRed: 0.957, green: 0.957, blue: 0.969, alpha: 1)
  static let nsLightTextPrimary = NSColor(srgbRed: 0.165, green: 0.145, blue: 0.196, alpha: 1)

  // MARK: Dynamic AppKit Colors
  static func isDark(_ appearance: NSAppearance) -> Bool {
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
  }

  static let dynamicWindowBackground = NSColor(name: nil) { appearance in
    isDark(appearance) ? nsDarkMauve : NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
  }

  static let dynamicSidebarCanvas = NSColor(name: nil) { appearance in
    isDark(appearance) ? nsDarkMauve : NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
  }

  static let dynamicSidebarSelection = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.12)
      : nsSoftGray
  }

  static let dynamicTrackSelection = NSColor(name: nil) { appearance in
    isDark(appearance) ? nsRouge : nsMauve
  }

  static let dynamicAccent = NSColor(name: nil) { appearance in
    isDark(appearance) ? nsLunarYellow : nsWarmGoldDark
  }

  static let dynamicPillBackground = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.10)
      : nsSoftGray
  }

  static let dynamicInsetFill = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.055)
      : nsLightInset
  }

  static let dynamicHairline = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.10)
      : nsMauve.withAlphaComponent(0.09)
  }

  static let dynamicTextPrimary = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.94)
      : nsLightTextPrimary
  }

  static let dynamicTextSecondary = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.62)
      : nsMauve.withAlphaComponent(0.62)
  }

  static let dynamicTextTertiary = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.40)
      : nsMauve.withAlphaComponent(0.40)
  }

  static let dynamicMeterTrack = NSColor(name: nil) { appearance in
    isDark(appearance)
      ? NSColor.white.withAlphaComponent(0.12)
      : nsMauve.withAlphaComponent(0.10)
  }

  static let dynamicMeterFill = NSColor(name: nil) { appearance in
    isDark(appearance) ? nsLunarYellow : nsSunYellow
  }
}

/// Adaptive semantic tokens resolved from SwiftUI `ColorScheme`.
struct LunarPalette {
  let isDark: Bool

  static func of(_ colorScheme: ColorScheme) -> LunarPalette {
    LunarPalette(isDark: colorScheme == .dark)
  }

  var canvas: Color { isDark ? LunarColors.darkMauve : .white }
  var insetFill: Color { isDark ? Color.white.opacity(0.055) : LunarColors.lightInset }
  var readoutFill: Color { isDark ? Color.white.opacity(0.085) : LunarColors.lightReadout }
  var pillBackground: Color { isDark ? Color.white.opacity(0.10) : LunarColors.softGray }
  var tabTrackFill: Color { isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06) }
  var tabActiveFill: Color { isDark ? Color.white.opacity(0.16) : .white }
  var floatingBarFill: Color {
    isDark ? Color(red: 0.21, green: 0.185, blue: 0.22).opacity(0.95) : Color.white.opacity(0.96)
  }
  var sectionFrameFill: Color { isDark ? Color.white.opacity(0.025) : Color.black.opacity(0.015) }

  var heroTop: Color { isDark ? LunarColors.rouge : LunarColors.mauve }
  var heroBottom: Color { isDark ? LunarColors.rougeDeep : LunarColors.mauveDeep }
  var heroGradient: LinearGradient {
    LinearGradient(colors: [heroTop, heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
  }

  var hairline: Color { isDark ? Color.white.opacity(0.10) : LunarColors.mauve.opacity(0.09) }
  var textPrimary: Color { isDark ? Color.white.opacity(0.94) : LunarColors.lightTextPrimary }
  var textSecondary: Color { isDark ? Color.white.opacity(0.62) : LunarColors.mauve.opacity(0.62) }
  var textTertiary: Color { isDark ? Color.white.opacity(0.40) : LunarColors.mauve.opacity(0.40) }

  var wordmark: Color { isDark ? LunarColors.lunarYellow : LunarColors.wordmarkLight }
  var accentGold: Color { isDark ? LunarColors.lunarYellow : LunarColors.sunYellow }
  var accentGoldText: Color { isDark ? LunarColors.lunarYellow : LunarColors.warmGoldDark }
  var inkOnGold: Color { LunarColors.mauveDeep }

  var mint: Color { isDark ? LunarColors.mintGreen : LunarColors.mintLight }
  var coral: Color { LunarColors.coralRed }
  var danger: Color { isDark ? LunarColors.alertRedDark : LunarColors.alertRed }

  var meterTrack: Color { isDark ? Color.white.opacity(0.11) : LunarColors.mauve.opacity(0.09) }
  var heroMeterTrack: Color { Color.black.opacity(isDark ? 0.22 : 0.24) }
  var goldGradient: LinearGradient {
    LinearGradient(
      colors: [LunarColors.lunarYellow, LunarColors.sunYellow],
      startPoint: .leading, endPoint: .trailing)
  }
  var mintGradient: LinearGradient {
    LinearGradient(
      colors: [LunarColors.mintGreen, mint],
      startPoint: .leading, endPoint: .trailing)
  }
}

enum LunarTypography {
  static func wordmark(_ size: CGFloat = 19) -> Font {
    .system(size: size, weight: .heavy, design: .rounded)
  }
  static func versionBadge() -> Font {
    .system(size: 9.5, weight: .bold, design: .rounded)
  }
  static func eyebrow() -> Font {
    .system(size: 10.5, weight: .bold, design: .rounded)
  }
  static func heroReadout(_ size: CGFloat = 34) -> Font {
    .system(size: size, weight: .heavy, design: .rounded).monospacedDigit()
  }
  static func heroTitle(_ size: CGFloat = 23) -> Font {
    .system(size: size, weight: .heavy, design: .rounded)
  }
  static func sectionTitle(_ size: CGFloat = 15.5) -> Font {
    .system(size: size, weight: .bold, design: .rounded)
  }
  static func body(_ size: CGFloat = 13, weight: Font.Weight = .semibold) -> Font {
    .system(size: size, weight: weight, design: .rounded)
  }
  static func subtitle(_ size: CGFloat = 11.5) -> Font {
    .system(size: size, weight: .medium, design: .rounded)
  }
}
