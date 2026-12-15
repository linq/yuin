import MusicCore
import SwiftUI

/// Minimal floating glass Mini Player with hover-revealed utility controls
/// and optional expandable Lyrics / Queue drawer on the same translucent surface.
struct MiniPlayerView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @EnvironmentObject var model: AppModel
  @ObservedObject var controller: MiniPlayerController
  @State private var hovering = false

  private var showControls: Bool {
    hovering || controller.drawer != .none
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let accent = colorScheme == .dark ? LunarColors.lunarYellow : LunarColors.warmGoldDark
    let hairline = colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.08)

    return VStack(spacing: 0) {
      // Compact 3-row playback surface
      VStack(spacing: 0) {
        // Row 1: 46pt cover + marquee title & artist/album
        HStack(alignment: .center, spacing: 12) {
          Button {
            controller.focusMainWindow()
          } label: {
            Artwork(url: model.current?.artwork, size: 46, radius: 9)
              .shadow(
                color: .black.opacity(colorScheme == .dark ? 0.26 : 0.12),
                radius: 5, y: 2)
          }
          .buttonStyle(.plain)
          .help(L10n.text("回到主窗口"))
          .accessibilityLabel(L10n.text("回到主窗口"))

          VStack(alignment: .leading, spacing: 3) {
            MiniMarqueeText(
              text: model.current?.title ?? L10n.text("尚未播放"),
              font: .system(size: 15, weight: .semibold, design: .rounded),
              color: palette.textPrimary
            )
            MiniMarqueeText(
              text: model.current.map {
                [$0.artist, $0.album].filter { !$0.isEmpty }.joined(separator: " — ")
              } ?? L10n.text("选择一首歌曲，开始聆听"),
              font: .system(size: 12.5, weight: .regular, design: .rounded),
              color: palette.textSecondary
            )
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 46)

        Spacer(minLength: 14)

        // Row 2: Slim progress bar + elapsed & clickable remaining/total time
        MiniSlimSeekBar(
          clock: model.clock,
          enabled: model.current != nil,
          accent: accent,
          seek: model.seek
        )

        Spacer(minLength: 6)

        // Row 3: 5-button monochrome transport bar (warm gold for active shuffle/repeat)
        HStack(spacing: 0) {
          modeToggle(.shuffle, symbol: "shuffle", label: L10n.text("随机播放"), accent: accent)
          Spacer(minLength: 0)
          Button {
            model.next(backward: true)
          } label: {
            Image(systemName: "backward.fill")
              .font(.system(size: 17, weight: .semibold))
              .foregroundStyle(palette.textPrimary)
              .frame(width: 36, height: 30)
          }
          .buttonStyle(MiniQuietButtonStyle(cornerRadius: 8))
          .accessibilityLabel(L10n.text("上一首"))

          Spacer(minLength: 0)
          Button {
            model.togglePlayback()
          } label: {
            ZStack {
              if model.isLoadingAudio {
                ProgressView().controlSize(.small)
              } else {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                  .font(.system(size: 22, weight: .bold))
                  .foregroundStyle(palette.textPrimary)
                  .offset(x: model.isPlaying ? 0 : 1.5)
              }
            }
            .frame(width: 40, height: 30)
          }
          .buttonStyle(MiniQuietButtonStyle(cornerRadius: 8))
          .accessibilityLabel(
            model.isLoadingAudio
              ? L10n.text("取消载入") : model.isPlaying ? L10n.text("暂停") : L10n.text("播放")
          )

          Spacer(minLength: 0)
          Button {
            model.next()
          } label: {
            Image(systemName: "forward.fill")
              .font(.system(size: 17, weight: .semibold))
              .foregroundStyle(palette.textPrimary)
              .frame(width: 36, height: 30)
          }
          .buttonStyle(MiniQuietButtonStyle(cornerRadius: 8))
          .accessibilityLabel(L10n.text("下一首"))

          Spacer(minLength: 0)
          modeToggle(.repeatOne, symbol: "repeat.1", label: L10n.text("单曲循环"), accent: accent)
        }
        .disabled(model.current == nil)
        .opacity(model.current == nil ? 0.35 : 1)
      }
      .padding(.horizontal, 16)
      .padding(.top, 14)
      .padding(.bottom, 10)
      .frame(height: MiniPlayerController.compactSize.height)

      // Expandable Lyrics or Queue drawer directly on the same translucent glass surface
      if controller.drawer != .none {
        Rectangle()
          .fill(hairline)
          .frame(height: 0.5)
          .padding(.horizontal, 16)

        Group {
          switch controller.drawer {
          case .lyrics:
            if let track = model.current {
              MiniLyricsDrawer(track: track, clock: model.clock, seek: model.seek).id(track.id)
            } else {
              Text(L10n.text("暂无歌词"))
                .font(LunarTypography.subtitle(12.5))
                .foregroundStyle(palette.textTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
          case .queue:
            MiniQueueDrawer()
          case .none:
            EmptyView()
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .overlay(alignment: .topLeading) {
      hoverCloseButton
        .padding(.top, 7)
        .padding(.leading, 7)
        .opacity(showControls ? 1 : 0)
        .allowsHitTesting(showControls)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: showControls)
    }
    .overlay(alignment: .topTrailing) {
      hoverUtilityCapsule(accent: accent)
        .padding(.top, 7)
        .padding(.trailing, 7)
        .opacity(showControls ? 1 : 0)
        .allowsHitTesting(showControls)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: showControls)
    }
    .clipShape(RoundedRectangle(cornerRadius: MiniPlayerController.cornerRadius, style: .continuous))
    .onHover { hovering = $0 }
  }

  private var hoverCloseButton: some View {
    let palette = LunarPalette.of(colorScheme)
    let fill = colorScheme == .dark ? Color.black.opacity(0.55) : Color.white.opacity(0.84)
    return Button {
      controller.close()
    } label: {
      Image(systemName: "xmark")
        .font(.system(size: 8.5, weight: .bold))
        .foregroundStyle(palette.textPrimary)
        .frame(width: 20, height: 20)
        .background(fill, in: Circle())
    }
    .buttonStyle(.plain)
    .help(L10n.text("关闭"))
    .accessibilityLabel(L10n.text("关闭"))
  }

  private func hoverUtilityCapsule(accent: Color) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let capsuleFill =
      colorScheme == .dark
      ? Color(white: 0.14, opacity: 0.88)
      : Color(white: 0.96, opacity: 0.92)

    return HStack(spacing: 1) {
      utilityIcon(
        symbol: controller.drawer == .lyrics ? "quote.bubble.fill" : "quote.bubble",
        active: controller.drawer == .lyrics,
        accent: accent,
        label: L10n.text("歌词")
      ) {
        controller.drawer = controller.drawer == .lyrics ? .none : .lyrics
      }

      utilityIcon(
        symbol: "list.bullet",
        active: controller.drawer == .queue,
        accent: accent,
        label: L10n.text("待播队列")
      ) {
        controller.drawer = controller.drawer == .queue ? .none : .queue
      }

      utilityIcon(
        symbol: controller.alwaysOnTop ? "pin.fill" : "pin",
        active: controller.alwaysOnTop,
        accent: accent,
        label: controller.alwaysOnTop ? L10n.text("取消始终置顶") : L10n.text("始终置顶")
      ) {
        controller.alwaysOnTop.toggle()
      }

      utilityIcon(
        symbol: "arrow.up.left.and.arrow.down.right",
        active: false,
        accent: accent,
        label: L10n.text("回到主窗口")
      ) {
        controller.focusMainWindow()
      }
    }
    .padding(.horizontal, 4)
    .frame(height: 24)
    .background(capsuleFill, in: Capsule())
    .foregroundStyle(palette.textSecondary)
  }

  private func utilityIcon(
    symbol: String,
    active: Bool,
    accent: Color,
    label: String,
    action: @escaping () -> Void
  ) -> some View {
    let palette = LunarPalette.of(colorScheme)
    return Button(action: action) {
      Image(systemName: symbol)
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(active ? accent : palette.textSecondary)
        .frame(width: 22, height: 20)
    }
    .buttonStyle(MiniQuietButtonStyle(cornerRadius: 10))
    .help(label)
    .accessibilityLabel(label)
  }

  private func modeToggle(
    _ mode: PlaybackMode,
    symbol: String,
    label: String,
    accent: Color
  ) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let active = model.state.queue.mode == mode
    return Button {
      model.state.queue.mode = active ? .sequential : mode
      model.persist()
      model.prepareUpcomingPlayback()
    } label: {
      Image(systemName: symbol)
        .font(.system(size: 13.5, weight: .semibold))
        .foregroundStyle(active ? accent : palette.textSecondary)
        .frame(width: 30, height: 28)
    }
    .buttonStyle(MiniQuietButtonStyle(cornerRadius: 7))
    .accessibilityLabel(label)
    .help(label)
  }
}

/// Gently scrolls overflowing single-line metadata with feathered edges; static when it fits.
private struct MiniMarqueeText: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let text: String
  let font: Font
  let color: Color

  @State private var containerWidth: CGFloat = 0
  @State private var textWidth: CGFloat = 0
  @State private var startDate = Date()

  private let gap: CGFloat = 32
  private let speed: CGFloat = 24
  private let pauseDuration: Double = 2.0

  private var shouldScroll: Bool {
    !reduceMotion && containerWidth > 1 && textWidth > containerWidth + 1
  }

  var body: some View {
    Group {
      if shouldScroll {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
          let cycle = textWidth + gap
          let scrollDuration = Double(cycle / speed)
          let totalPeriod = pauseDuration + scrollDuration
          let elapsed = max(0, context.date.timeIntervalSince(startDate))
            .truncatingRemainder(dividingBy: totalPeriod)
          let progress = elapsed > pauseDuration ? (elapsed - pauseDuration) / scrollDuration : 0
          let offset = -CGFloat(progress) * cycle

          HStack(spacing: gap) {
            Text(text).font(font).foregroundStyle(color).lineLimit(1).fixedSize()
            Text(text).font(font).foregroundStyle(color).lineLimit(1).fixedSize()
          }
          .offset(x: offset)
          .frame(width: containerWidth, alignment: .leading)
          .clipped()
          .mask {
            HStack(spacing: 0) {
              if progress > 0.002 {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                  .frame(width: 10)
              }
              Color.black
              LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: 16)
            }
          }
        }
      } else {
        Text(text)
          .font(font)
          .foregroundStyle(color)
          .lineLimit(1)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .background {
      GeometryReader { geo in
        Color.clear.onChange(of: geo.size.width, initial: true) { _, width in
          if abs(containerWidth - width) > 0.5 { containerWidth = width }
        }
      }
    }
    .background {
      Text(text)
        .font(font)
        .lineLimit(1)
        .fixedSize()
        .hidden()
        .background {
          GeometryReader { geo in
            Color.clear.onChange(of: geo.size.width, initial: true) { _, width in
              if abs(textWidth - width) > 0.5 { textWidth = width }
            }
          }
        }
    }
    .onChange(of: text) { _, _ in
      startDate = Date()
    }
  }
}

/// Isolated playback-clock slim seek bar with clickable remaining/total time readout.
private struct MiniSlimSeekBar: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var clock: PlaybackClock
  let enabled: Bool
  let accent: Color
  let seek: (Double) -> Void
  @State private var scrubFraction: Double? = nil
  @State private var hovered = false
  @State private var showRemaining = true

  private var position: Double {
    if let scrubFraction, clock.duration > 0 {
      return scrubFraction * clock.duration
    }
    return clock.position
  }

  private var rightLabel: String {
    guard clock.duration > 0 else { return "0:00" }
    if showRemaining {
      let remaining = max(0, clock.duration - position)
      return "-\(Track.time(remaining))"
    }
    return Track.time(clock.duration)
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let trackFill = colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10)
    let progress = clock.duration > 0 ? min(1, max(0, position / clock.duration)) : 0
    let interactive = enabled && clock.duration > 0
    let showKnob = interactive && (hovered || scrubFraction != nil)

    VStack(spacing: 4) {
      GeometryReader { geometry in
        let width = max(1, geometry.size.width)
        let fillWidth = width * progress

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
              guard interactive else { return }
              scrubFraction = min(1, max(0, Double(gesture.location.x / width)))
            }
            .onEnded { gesture in
              guard interactive else { return }
              let fraction = min(1, max(0, Double(gesture.location.x / width)))
              scrubFraction = nil
              seek(fraction * clock.duration)
            }
        )
      }
      .frame(height: 12)
      .opacity(interactive ? 1 : 0.40)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(L10n.text("播放进度"))
      .accessibilityValue("\(Track.time(position)) / \(Track.time(clock.duration))")

      HStack {
        Text(Track.time(position))
        Spacer()
        Button {
          showRemaining.toggle()
        } label: {
          Text(rightLabel)
        }
        .buttonStyle(.plain)
      }
      .font(.system(size: 10.5, weight: .medium, design: .rounded).monospacedDigit())
      .foregroundStyle(palette.textSecondary)
    }
  }
}

private struct MiniQuietButtonStyle: ButtonStyle {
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

private struct MiniLyricsDrawer: View {
  @Environment(\.colorScheme) private var colorScheme
  let track: Track
  @ObservedObject var clock: PlaybackClock
  let seek: (Double) -> Void
  @StateObject private var lyrics = LyricsPresentation()

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    Group {
      if lyrics.loading {
        ProgressView().controlSize(.small)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if let document = lyrics.document, !document.isEmpty {
        if document.isTimed {
          let active = document.activeLine(at: clock.position)
          ScrollViewReader { proxy in
            ScrollView {
              LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(document.lines) { line in
                  let isCurrent = active == line.id
                  Button {
                    seek(line.time)
                  } label: {
                    VStack(alignment: .leading, spacing: 2) {
                      Text(line.text.isEmpty ? "•••" : line.text)
                        .font(LunarTypography.body(isCurrent ? 13.5 : 12, weight: isCurrent ? .bold : .medium))
                        .foregroundStyle(isCurrent ? palette.textPrimary : palette.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                      if let translation = line.translation, !translation.isEmpty {
                        Text(translation)
                          .font(LunarTypography.subtitle(11))
                          .foregroundStyle(isCurrent ? palette.accentGoldText : palette.textTertiary.opacity(0.8))
                          .fixedSize(horizontal: false, vertical: true)
                      }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                  }
                  .buttonStyle(.plain)
                  .id(line.id)
                }
              }
              .padding(.horizontal, 16)
              .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)
            .onAppear { if let active { proxy.scrollTo(active, anchor: .center) } }
            .onChange(of: active) { _, value in
              if let value {
                withAnimation(.easeInOut(duration: 0.3)) {
                  proxy.scrollTo(value, anchor: .center)
                }
              }
            }
          }
        } else {
          ScrollView {
            Text(document.plainText)
              .font(LunarTypography.body(12.5, weight: .medium))
              .foregroundStyle(palette.textPrimary)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(16)
          }
          .scrollIndicators(.hidden)
        }
      } else {
        Text(L10n.text("暂无歌词"))
          .font(LunarTypography.subtitle(12.5))
          .foregroundStyle(palette.textTertiary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .task(id: track.id) { await lyrics.load(track) }
  }
}

private struct MiniQueueDrawer: View {
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let rowHover = colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)
    let upcoming = model.state.queue.upcoming
    return VStack(spacing: 0) {
      HStack {
        LunarEyebrow(text: L10n.text("待播队列"))
        Spacer()
        if !upcoming.isEmpty {
          Button(L10n.text("清除")) { model.clearUpcoming() }
            .buttonStyle(.plain)
            .font(LunarTypography.body(11, weight: .semibold))
            .foregroundStyle(palette.accentGoldText)
        }
      }
      .padding(.horizontal, 16)
      .padding(.top, 10)
      .padding(.bottom, 6)

      if upcoming.isEmpty {
        Text(L10n.text("暂无待播歌曲"))
          .font(LunarTypography.subtitle(12))
          .foregroundStyle(palette.textTertiary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          LazyVStack(spacing: 4) {
            ForEach(upcoming) { entry in
              Button {
                model.selectQueue(entry.id)
              } label: {
                HStack(spacing: 10) {
                  Artwork(url: entry.track.artwork, size: 28, radius: 6)
                  VStack(alignment: .leading, spacing: 1.5) {
                    Text(entry.track.title)
                      .font(LunarTypography.body(12, weight: .semibold))
                      .foregroundStyle(palette.textPrimary)
                      .lineLimit(1)
                    Text(entry.track.artist)
                      .font(LunarTypography.subtitle(10.5))
                      .foregroundStyle(palette.textSecondary)
                      .lineLimit(1)
                  }
                  Spacer(minLength: 0)
                  Text(Track.time(entry.track.duration))
                    .font(LunarTypography.subtitle(10).monospacedDigit())
                    .foregroundStyle(palette.textTertiary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(rowHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
              }
              .buttonStyle(.plain)
            }
          }
          .padding(.horizontal, 12)
          .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
      }
    }
  }
}
