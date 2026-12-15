import AppKit
import SwiftUI

/// Unified Lunar canvas with the signature subtle diagonal horizon sweep along the bottom.
struct LunarHorizonBackdrop: View {
  @Environment(\.colorScheme) private var colorScheme
  var showHorizon = true

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    GeometryReader { geometry in
      let w = geometry.size.width
      let h = geometry.size.height
      ZStack {
        palette.canvas
        if showHorizon, w > 0, h > 0 {
          if palette.isDark {
            Path { path in
              path.move(to: CGPoint(x: 0, y: h * 0.91))
              path.addQuadCurve(
                to: CGPoint(x: w, y: h * 0.75),
                control: CGPoint(x: w * 0.56, y: h * 0.86))
              path.addLine(to: CGPoint(x: w, y: h))
              path.addLine(to: CGPoint(x: 0, y: h))
              path.closeSubpath()
            }
            .fill(Color.white.opacity(0.065))
          } else {
            Path { path in
              path.move(to: CGPoint(x: 0, y: h * 0.84))
              path.addQuadCurve(
                to: CGPoint(x: w, y: h * 0.80),
                control: CGPoint(x: w * 0.48, y: h * 0.92))
              path.addLine(to: CGPoint(x: w, y: h))
              path.addLine(to: CGPoint(x: 0, y: h))
              path.closeSubpath()
            }
            .fill(LunarColors.lunarYellow.opacity(0.24))

            Path { path in
              path.move(to: CGPoint(x: 0, y: h * 0.91))
              path.addQuadCurve(
                to: CGPoint(x: w, y: h * 0.75),
                control: CGPoint(x: w * 0.56, y: h * 0.86))
              path.addLine(to: CGPoint(x: w, y: h))
              path.addLine(to: CGPoint(x: 0, y: h))
              path.closeSubpath()
            }
            .fill(LunarColors.mauve.opacity(0.055))
          }
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// Centered or leading tracked uppercase Lunar wordmark + coral version capsule.
struct LunarWordmark: View {
  @Environment(\.colorScheme) private var colorScheme
  var title = "YUIN"
  var version: String = {
    if Bundle.main.bundleIdentifier == "local.mymusic.mac",
      let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    {
      return "v" + raw
    }
    return "v0.2.1"
  }()
  var size: CGFloat = 17
  var alignment: HorizontalAlignment = .center

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    VStack(alignment: alignment, spacing: 3) {
      Text(title)
        .font(LunarTypography.wordmark(size))
        .tracking(3.0)
        .foregroundStyle(palette.wordmark)
      Text(version)
        .font(LunarTypography.versionBadge())
        .foregroundStyle(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 2)
        .background(LunarColors.coralRed, in: Capsule())
    }
  }
}

/// Small tracked uppercase eyebrow label.
struct LunarEyebrow: View {
  @Environment(\.colorScheme) private var colorScheme
  let text: String
  var onHero = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    Text(text.uppercased())
      .font(LunarTypography.eyebrow())
      .tracking(1.2)
      .foregroundStyle(onHero ? Color.white.opacity(0.68) : palette.textTertiary)
  }
}

/// Focal Hero card using Lunar's signature rouge (Dark) / mauve (Light) gradient.
struct LunarHeroCard<Content: View>: View {
  @Environment(\.colorScheme) private var colorScheme
  var cornerRadius: CGFloat = 22
  var padding: CGFloat = 20
  var isLive = false
  @ViewBuilder let content: () -> Content

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    content()
      .padding(padding)
      .background(
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .fill(palette.heroGradient)
      )
      .overlay {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .strokeBorder(
            isLive ? LunarColors.lunarYellow.opacity(0.55) : Color.white.opacity(0.12),
            lineWidth: 1)
          .allowsHitTesting(false)
      }
      .shadow(
        color: Color.black.opacity(palette.isDark ? 0.24 : 0.14),
        radius: palette.isDark ? 18 : 14, y: 8)
  }
}

/// Flat hairline container for dense lists/settings without heavy card chrome or drop shadows.
struct LunarSectionFrame<Content: View>: View {
  @Environment(\.colorScheme) private var colorScheme
  var cornerRadius: CGFloat = 14
  var padding: CGFloat = 12
  @ViewBuilder let content: () -> Content

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    content()
      .padding(padding)
      .background(
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .fill(palette.sectionFrameFill)
      )
      .overlay {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .strokeBorder(palette.hairline, lineWidth: 1)
          .allowsHitTesting(false)
      }
  }
}

/// Borderless flat pill button style adhering to Lunar's contrast rules (mauveDeep ink on gold).
struct LunarPillButtonStyle: ButtonStyle {
  enum Role {
    case gold
    case neutral
    case inset
    case coral
    case danger
    case frosted
  }

  var role: Role = .neutral
  var height: CGFloat = 30
  var horizontalPadding: CGFloat = 14
  var fontSize: CGFloat = 12.5

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hovered = false

  func makeBody(configuration: Configuration) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let fill: Color = {
      switch role {
      case .gold: return LunarColors.lunarYellow
      case .neutral: return palette.pillBackground
      case .inset: return palette.insetFill
      case .coral: return LunarColors.coralRed
      case .danger: return palette.danger
      case .frosted: return Color.white.opacity(0.16)
      }
    }()
    let ink: Color = {
      switch role {
      case .gold: return palette.inkOnGold
      case .neutral, .inset: return palette.textPrimary
      case .coral, .danger, .frosted: return .white
      }
    }()

    configuration.label
      .font(.system(size: fontSize, weight: .bold, design: .rounded))
      .foregroundStyle(ink)
      .padding(.horizontal, horizontalPadding)
      .frame(minHeight: height)
      .background(fill, in: Capsule())
      .overlay {
        Capsule()
          .fill(
            Color.black.opacity(configuration.isPressed ? 0.12 : hovered ? 0.05 : 0)
          )
          .allowsHitTesting(false)
      }
      .opacity(isEnabled ? 1 : 0.40)
      .scaleEffect(configuration.isPressed && isEnabled ? 0.97 : 1)
      .contentShape(Capsule())
      .onHover { hovered = $0 && isEnabled }
      .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
  }
}

/// Interactive or read-only Lunar capsule slider/meter with studio tick marks,
/// leading glyph, and optional trailing white monospaced readout pill.
struct LunarCapsuleMeter: View {
  enum Tone {
    case gold
    case mint
  }

  let value: Double // 0...1
  var height: CGFloat = 24
  var onHero = false
  var tone: Tone = .gold
  var leadingSymbol: String? = nil
  var valuePillText: String? = nil
  var tickCount = 9
  var enabled = true
  var onChanged: ((Double) -> Void)? = nil
  var onEnded: ((Double) -> Void)? = nil
  var accessibilityLabelText: String? = nil
  var accessibilityValueText: String? = nil

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var dragValue: Double? = nil

  private var displayed: Double {
    min(1, max(0, dragValue ?? value))
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let fillGradient = tone == .gold ? palette.goldGradient : palette.mintGradient
    let leadingInk: Color = tone == .gold ? palette.inkOnGold : .white
    let trackColor = onHero ? palette.heroMeterTrack : palette.meterTrack
    let tickColor = onHero ? Color.white.opacity(0.14) : palette.textPrimary.opacity(0.08)

    GeometryReader { geometry in
      let width = max(1, geometry.size.width)
      let minFillWidth = (leadingSymbol != nil ? height + 4 : height * 0.6)
      let fillWidth = displayed <= 0.001
        ? 0
        : max(min(width, minFillWidth), width * displayed)

      ZStack(alignment: .leading) {
        Capsule().fill(trackColor)

        // Studio tick marks
        if tickCount > 1 {
          HStack(spacing: 0) {
            ForEach(0..<tickCount, id: \.self) { index in
              if index > 0 { Spacer(minLength: 0) }
              Rectangle()
                .fill(tickColor)
                .frame(width: 1, height: height * 0.32)
            }
          }
          .padding(.horizontal, height * 0.55)
          .allowsHitTesting(false)
        }

        // Active fill capsule
        if fillWidth > 0 {
          Capsule()
            .fill(fillGradient)
            .frame(width: fillWidth, height: height)
            .animation(
              (dragValue != nil || reduceMotion) ? nil : .easeOut(duration: 0.11),
              value: fillWidth)
        }

        // Leading icon inside left tip
        if let leadingSymbol {
          Image(systemName: leadingSymbol)
            .font(.system(size: max(10, height * 0.44), weight: .bold))
            .foregroundStyle(fillWidth >= height * 0.9 ? leadingInk : (onHero ? .white.opacity(0.75) : palette.textSecondary))
            .frame(width: height, height: height)
            .allowsHitTesting(false)
        }

        // Trailing white value badge with mauveDeep monospaced digits
        if let valuePillText {
          HStack {
            Spacer(minLength: 0)
            Text(valuePillText)
              .font(.system(size: max(9.5, height * 0.41), weight: .bold, design: .rounded).monospacedDigit())
              .foregroundStyle(palette.inkOnGold)
              .padding(.horizontal, 7)
              .frame(height: max(15, height - 6))
              .background(Color.white.opacity(0.94), in: Capsule())
              .padding(.trailing, 3)
          }
          .allowsHitTesting(false)
        }
      }
      .frame(width: width, height: height)
      .clipShape(Capsule())
      .contentShape(Capsule())
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { gesture in
            guard enabled, onChanged != nil || onEnded != nil else { return }
            let next = min(1, max(0, Double(gesture.location.x / width)))
            dragValue = next
            onChanged?(next)
          }
          .onEnded { gesture in
            guard enabled, onChanged != nil || onEnded != nil else { return }
            let next = min(1, max(0, Double(gesture.location.x / width)))
            dragValue = nil
            onEnded?(next)
          }
      )
    }
    .frame(height: height)
    .opacity(enabled ? 1 : 0.45)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabelText ?? "")
    .accessibilityValue(accessibilityValueText ?? "\(Int((displayed * 100).rounded()))%")
  }
}

/// Compact Lunar status pill with colored dot + label + optional chevron.
struct LunarStatusPill: View {
  @Environment(\.colorScheme) private var colorScheme
  let dotColor: Color
  let title: String
  var trailingChevron = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    HStack(spacing: 7) {
      Circle()
        .fill(dotColor)
        .frame(width: 7, height: 7)
      Text(title)
        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
        .foregroundStyle(palette.textPrimary)
        .lineLimit(1)
      if trailingChevron {
        Spacer(minLength: 0)
        Image(systemName: "chevron.right")
          .font(.system(size: 9, weight: .bold))
          .foregroundStyle(palette.textTertiary)
      }
    }
    .padding(.horizontal, 11)
    .frame(height: 28)
    .background(palette.pillBackground, in: Capsule())
  }
}

/// Warm golden rounded triangle pointer anchored beneath a Lunar Hero card.
struct LunarTrianglePointer: View {
  var body: some View {
    TrianglePointerShape()
      .fill(
        LinearGradient(
          colors: [LunarColors.lunarYellow, LunarColors.sunYellow],
          startPoint: .top, endPoint: .bottom)
      )
      .frame(width: 24, height: 12)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }
}

private struct TrianglePointerShape: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    let r: CGFloat = 3.5
    let top = CGPoint(x: rect.midX, y: rect.minY)
    let left = CGPoint(x: rect.minX, y: rect.maxY)
    let right = CGPoint(x: rect.maxX, y: rect.maxY)
    path.move(to: CGPoint(x: top.x - r, y: top.y + r))
    path.addQuadCurve(to: CGPoint(x: top.x + r, y: top.y + r), control: top)
    path.addLine(to: CGPoint(x: right.x - r, y: right.y - r * 0.5))
    path.addQuadCurve(to: CGPoint(x: right.x - r * 1.6, y: right.y), control: right)
    path.addLine(to: CGPoint(x: left.x + r * 1.6, y: left.y))
    path.addQuadCurve(to: CGPoint(x: left.x + r, y: left.y - r * 0.5), control: left)
    path.closeSubpath()
    return path
  }
}

/// Translucent segmented tab bar in Lunar's signature low-profile floating capsule/rounded-rect style.
struct LunarSegmentedControl<Option: Hashable & Identifiable>: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let options: [Option]
  @Binding var selection: Option
  let title: (Option) -> String
  var symbol: ((Option) -> String)? = nil
  @Namespace private var namespace

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    HStack(spacing: 3) {
      ForEach(options) { option in
        let isSelected = selection == option
        Button {
          if reduceMotion {
            selection = option
          } else {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
              selection = option
            }
          }
        } label: {
          HStack(spacing: 5) {
            if let symbol {
              Image(systemName: symbol(option))
                .font(.system(size: 11.5, weight: .semibold))
            }
            Text(title(option))
              .font(.system(size: 12, weight: isSelected ? .bold : .semibold, design: .rounded))
              .lineLimit(1)
          }
          .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
          .padding(.horizontal, 12)
          .frame(height: 28)
          .background {
            if isSelected {
              RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(palette.tabActiveFill)
                .shadow(
                  color: Color.black.opacity(palette.isDark ? 0 : 0.08),
                  radius: 3, y: 1)
                .matchedGeometryEffect(id: "lunar-seg-active", in: namespace)
            }
          }
          .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
      }
    }
    .padding(3)
    .background(
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(palette.tabTrackFill)
    )
  }
}
