import MusicCore
import SwiftUI

/// Minimal frameless menu bar player rendered directly on native macOS vibrancy.
struct MenuBarPlayerView: View {
  static let panelSize = NSSize(width: 300, height: 200)

  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel

  let onOpenMini: (MiniPlayerDrawer?) -> Void
  let onOpenMain: () -> Void
  let onQuit: () -> Void

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let accent = colorScheme == .dark ? LunarColors.lunarYellow : LunarColors.warmGoldDark
    let hairline = colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.08)

    return VStack(spacing: 0) {
      // Top playback block: 62pt cover on left, title/artist + plain transport on right
      HStack(alignment: .center, spacing: 12) {
        Button(action: onOpenMain) {
          Artwork(url: model.current?.artwork, size: 62, radius: 10)
            .shadow(
              color: .black.opacity(colorScheme == .dark ? 0.30 : 0.14),
              radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .help(L10n.text("回到主窗口"))
        .accessibilityLabel(L10n.text("回到主窗口"))

        VStack(alignment: .leading, spacing: 7) {
          Button(action: onOpenMain) {
            VStack(alignment: .leading, spacing: 2) {
              Text(model.current?.title ?? L10n.text("尚未播放"))
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
              Text(
                model.current.map {
                  [$0.artist, $0.album].filter { !$0.isEmpty }.joined(separator: " — ")
                } ?? L10n.text("选择一首歌曲，开始聆听")
              )
              .font(.system(size: 11.5, weight: .regular, design: .rounded))
              .foregroundStyle(palette.textSecondary)
              .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .help(L10n.text("回到主窗口"))

          HStack(spacing: 12) {
            MenuBarIconButton(
              symbol: "backward.fill",
              size: 13,
              width: 28,
              height: 24,
              tint: palette.textPrimary,
              label: L10n.text("上一首"),
              action: { model.next(backward: true) }
            )

            Button {
              model.togglePlayback()
            } label: {
              ZStack {
                if model.isLoadingAudio {
                  ProgressView().controlSize(.mini)
                } else {
                  Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .offset(x: model.isPlaying ? 0 : 1)
                }
              }
              .frame(width: 30, height: 24)
            }
            .buttonStyle(MenuBarQuietButtonStyle(cornerRadius: 7))
            .accessibilityLabel(model.isPlaying ? L10n.text("暂停") : L10n.text("播放"))

            MenuBarIconButton(
              symbol: "forward.fill",
              size: 13,
              width: 28,
              height: 24,
              tint: palette.textPrimary,
              label: L10n.text("下一首"),
              action: { model.next() }
            )
          }
          .padding(.leading, -6)
          .disabled(model.current == nil)
          .opacity(model.current == nil ? 0.35 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }

      Spacer(minLength: 12)

      // Slim progress bar with quiet monospaced elapsed / total timestamps
      MenuBarSlimSeekBar(
        clock: model.clock,
        enabled: model.current != nil,
        accent: accent,
        seek: model.seek
      )

      Spacer(minLength: 8)

      // Single-row volume slider + borderless shuffle / repeat toggles
      HStack(spacing: 8) {
        let vol = Double(model.state.volume)
        Image(systemName: vol <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill")
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(palette.textSecondary)
          .frame(width: 15, alignment: .center)
          .accessibilityHidden(true)

        MenuBarSlimSlider(
          value: vol,
          enabled: true,
          accent: accent,
          onChanged: { model.setVolume(Float($0)) },
          onEnded: { model.setVolume(Float($0)) },
          accessibilityLabel: L10n.text("音量"),
          accessibilityValue: "\(Int((vol * 100).rounded()))%"
        )

        HStack(spacing: 2) {
          modeButton(.shuffle, symbol: "shuffle", label: L10n.text("随机播放"), accent: accent)
          modeButton(.repeatOne, symbol: "repeat.1", label: L10n.text("单曲循环"), accent: accent)
        }
      }
      .frame(height: 22)

      Spacer(minLength: 9)

      Rectangle()
        .fill(hairline)
        .frame(height: 0.5)

      Spacer(minLength: 6)

      // Quiet transparent footer actions with subtle hover highlight
      HStack(spacing: 2) {
        footerAction(L10n.text("迷你窗")) { onOpenMini(nil) }
        footerAction(L10n.text("待播队列")) { onOpenMini(.queue) }
        footerAction(L10n.text("主窗口")) { onOpenMain() }
        footerAction(L10n.text("退出"), destructive: true) { onQuit() }
      }
      .frame(height: 26)
    }
    .padding(.horizontal, 14)
    .padding(.top, 14)
    .padding(.bottom, 10)
    .frame(width: Self.panelSize.width, height: Self.panelSize.height)
    .clipShape(RoundedRectangle(cornerRadius: MenuBarPlayerController.cornerRadius, style: .continuous))
  }

  private func modeButton(
    _ mode: PlaybackMode,
    symbol: String,
    label: String,
    accent: Color
  ) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let active = model.state.queue.mode == mode
    return MenuBarIconButton(
      symbol: symbol,
      size: 11,
      width: 22,
      height: 22,
      tint: active ? accent : palette.textTertiary,
      label: label
    ) {
      model.state.queue.mode = active ? .sequential : mode
      model.persist()
      model.prepareUpcomingPlayback()
    }
  }

  private func footerAction(
    _ title: String,
    destructive: Bool = false,
    action: @escaping () -> Void
  ) -> some View {
    MenuBarFooterButton(title: title, destructive: destructive, action: action)
  }
}

/// Isolated playback-clock seek bar so progress ticks never re-layout outer views.
private struct MenuBarSlimSeekBar: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var clock: PlaybackClock
  let enabled: Bool
  let accent: Color
  let seek: (Double) -> Void
  @State private var scrubFraction: Double? = nil

  private var position: Double {
    if let scrubFraction, clock.duration > 0 {
      return scrubFraction * clock.duration
    }
    return clock.position
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let progress = clock.duration > 0 ? min(1, max(0, position / clock.duration)) : 0
    let interactive = enabled && clock.duration > 0

    VStack(spacing: 3) {
      MenuBarSlimSlider(
        value: progress,
        enabled: interactive,
        accent: accent,
        onChanged: { scrubFraction = $0 },
        onEnded: { fraction in
          scrubFraction = nil
          if clock.duration > 0 { seek(fraction * clock.duration) }
        },
        accessibilityLabel: L10n.text("播放进度"),
        accessibilityValue: "\(Track.time(position)) / \(Track.time(clock.duration))"
      )
      .frame(height: 12)

      HStack {
        Text(Track.time(position))
        Spacer()
        Text(clock.duration > 0 ? Track.time(clock.duration) : "0:00")
      }
      .font(.system(size: 10, weight: .medium, design: .rounded).monospacedDigit())
      .foregroundStyle(palette.textTertiary)
    }
  }
}

/// Thin frameless capsule slider (4pt track, subtle knob on hover/drag) without ticks or pills.
private struct MenuBarSlimSlider: View {
  @Environment(\.colorScheme) private var colorScheme
  let value: Double
  let enabled: Bool
  let accent: Color
  let onChanged: (Double) -> Void
  let onEnded: (Double) -> Void
  let accessibilityLabel: String
  let accessibilityValue: String

  @State private var dragValue: Double? = nil
  @State private var hovered = false

  private var displayed: Double {
    min(1, max(0, dragValue ?? value))
  }

  var body: some View {
    let trackFill = colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10)
    let showKnob = enabled && (hovered || dragValue != nil)

    GeometryReader { geometry in
      let width = max(1, geometry.size.width)
      let fillWidth = width * displayed

      ZStack(alignment: .leading) {
        Capsule()
          .fill(trackFill)
          .frame(height: 4)

        if fillWidth > 0 {
          Capsule()
            .fill(accent)
            .frame(width: max(4, fillWidth), height: 4)
        }

        if showKnob {
          Circle()
            .fill(accent)
            .frame(width: 9, height: 9)
            .shadow(color: .black.opacity(0.22), radius: 2, y: 1)
            .offset(x: min(max(0, fillWidth - 4.5), max(0, width - 9)))
        }
      }
      .frame(width: width, height: geometry.size.height)
      .contentShape(Rectangle())
      .onHover { hovered = $0 }
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { gesture in
            guard enabled else { return }
            let next = min(1, max(0, Double(gesture.location.x / width)))
            dragValue = next
            onChanged(next)
          }
          .onEnded { gesture in
            guard enabled else { return }
            let next = min(1, max(0, Double(gesture.location.x / width)))
            dragValue = nil
            onEnded(next)
          }
      )
    }
    .frame(height: 16)
    .opacity(enabled ? 1 : 0.40)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityValue(accessibilityValue)
  }
}

private struct MenuBarIconButton: View {
  let symbol: String
  let size: CGFloat
  let width: CGFloat
  let height: CGFloat
  let tint: Color
  let label: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.system(size: size, weight: .semibold))
        .foregroundStyle(tint)
        .frame(width: width, height: height)
    }
    .buttonStyle(MenuBarQuietButtonStyle(cornerRadius: 6))
    .help(label)
    .accessibilityLabel(label)
  }
}

private struct MenuBarFooterButton: View {
  @Environment(\.colorScheme) private var colorScheme
  let title: String
  var destructive = false
  let action: () -> Void
  @State private var hovered = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let hoverFill = colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.06)
    let textColor: Color = {
      if destructive && hovered { return palette.danger }
      return hovered ? palette.textPrimary : palette.textSecondary
    }()

    Button(action: action) {
      Text(title)
        .font(.system(size: 11.5, weight: .medium, design: .rounded))
        .foregroundStyle(textColor)
        .lineLimit(1)
        .frame(maxWidth: .infinity, minHeight: 24)
        .background(
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(hovered ? hoverFill : .clear)
        )
        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
    .buttonStyle(.plain)
    .onHover { hovered = $0 }
  }
}

private struct MenuBarQuietButtonStyle: ButtonStyle {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.isEnabled) private var isEnabled
  var cornerRadius: CGFloat = 7
  @State private var hovered = false

  func makeBody(configuration: Configuration) -> some View {
    let hoverFill = colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.07)
    let pressFill = colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.12)
    configuration.label
      .background(
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .fill(configuration.isPressed && isEnabled ? pressFill : hovered && isEnabled ? hoverFill : .clear)
      )
      .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
      .onHover { hovered = $0 }
  }
}
