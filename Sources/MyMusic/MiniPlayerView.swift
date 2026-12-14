import MusicCore
import SwiftUI

/// Compact floating Lunar Mini Player with Hero Card, capsule seek/volume meters,
/// Always-on-Top pin toggle, and expandable Lyrics / Queue drawer.
struct MiniPlayerView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  @ObservedObject var controller: MiniPlayerController

  private var isFavorite: Bool {
    guard let current = model.current else { return false }
    return model.state.playlists.first?.tracks.contains(where: { $0.id == current.id }) == true
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(spacing: 0) {
      // Seamless header aligned at traffic-light height with mathematically centered wordmark
      ZStack {
        HStack(spacing: 6) {
          Circle()
            .fill(
              model.isPlaying
                ? palette.mint
                : model.isLoadingAudio ? palette.accentGold : palette.textTertiary
            )
            .frame(width: 6, height: 6)
          Text("YUIN")
            .font(.system(size: 11.5, weight: .heavy, design: .rounded))
            .tracking(2.4)
            .foregroundStyle(palette.wordmark)
        }

        HStack(spacing: 8) {
          Spacer(minLength: 0)

          Button {
            controller.alwaysOnTop.toggle()
          } label: {
            Image(systemName: controller.alwaysOnTop ? "pin.fill" : "pin")
              .font(.system(size: 11, weight: .bold))
              .foregroundStyle(controller.alwaysOnTop ? palette.inkOnGold : palette.textSecondary)
              .frame(width: 24, height: 24)
              .background(
                controller.alwaysOnTop ? LunarColors.lunarYellow : palette.pillBackground,
                in: Circle())
          }
          .buttonStyle(.plain)
          .help(controller.alwaysOnTop ? L10n.text("取消始终置顶") : L10n.text("始终置顶"))
          .accessibilityLabel(controller.alwaysOnTop ? L10n.text("取消始终置顶") : L10n.text("始终置顶"))

          Button {
            controller.focusMainWindow()
          } label: {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
              .font(.system(size: 10.5, weight: .bold))
              .foregroundStyle(palette.textPrimary)
              .frame(width: 24, height: 24)
              .background(palette.pillBackground, in: Circle())
          }
          .buttonStyle(.plain)
          .help(L10n.text("回到主窗口"))
          .accessibilityLabel(L10n.text("回到主窗口"))
        }
      }
      .frame(height: 32)
      .padding(.top, 6)
      .padding(.horizontal, 12)

      // Single focal Lunar Hero Card
      LunarHeroCard(cornerRadius: 20, padding: 14, isLive: model.isPlaying) {
        VStack(spacing: 12) {
          HStack(spacing: 12) {
            Artwork(url: model.current?.artwork, size: 54, radius: 11)
              .shadow(color: .black.opacity(0.28), radius: 8, y: 4)

            VStack(alignment: .leading, spacing: 3) {
              Text(model.current?.title ?? L10n.text("尚未播放"))
                .font(LunarTypography.body(14.5, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(1)
              Text(
                model.current.map {
                  [$0.artist, $0.album].filter { !$0.isEmpty }.joined(separator: " — ")
                } ?? L10n.text("选择一首歌曲，开始聆听")
              )
              .font(LunarTypography.subtitle(11.5))
              .foregroundStyle(LunarColors.lunarYellow)
              .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
              if let track = model.current { model.favorite(track) }
            } label: {
              Image(systemName: isFavorite ? "star.fill" : "star")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(isFavorite ? LunarColors.lunarYellow : .white.opacity(0.82))
                .frame(width: 26, height: 26)
                .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(model.current == nil || isFavorite)
            .accessibilityLabel(isFavorite ? L10n.text("已加入喜欢的音乐") : L10n.text("加入喜欢的音乐"))
          }

          MiniClockSeekBar(
            clock: model.clock,
            enabled: model.current != nil,
            seek: model.seek
          )

          // Transport Controls
          HStack(spacing: 0) {
            modeToggle(.shuffle, symbol: "shuffle", label: L10n.text("随机播放"))
            Spacer(minLength: 8)
            Button {
              model.next(backward: true)
            } label: {
              Image(systemName: "backward.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
            }
            .accessibilityLabel(L10n.text("上一首"))

            Spacer(minLength: 8)
            Button {
              model.togglePlayback()
            } label: {
              ZStack {
                Circle().fill(LunarColors.lunarYellow)
                if model.isLoadingAudio {
                  ProgressView().controlSize(.small).tint(palette.inkOnGold)
                } else {
                  Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.inkOnGold)
                    .offset(x: model.isPlaying ? 0 : 1)
                }
              }
              .frame(width: 38, height: 38)
            }
            .accessibilityLabel(
              model.isLoadingAudio
                ? L10n.text("取消载入") : model.isPlaying ? L10n.text("暂停") : L10n.text("播放")
            )

            Spacer(minLength: 8)
            Button {
              model.next()
            } label: {
              Image(systemName: "forward.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
            }
            .accessibilityLabel(L10n.text("下一首"))

            Spacer(minLength: 8)
            modeToggle(.repeatOne, symbol: "repeat.1", label: L10n.text("单曲循环"))
          }
          .buttonStyle(.plain)
          .disabled(model.current == nil)
        }
      }
      .padding(.horizontal, 14)
      .padding(.top, 4)

      // Frameless bottom volume + drawer toggle strip
      HStack(spacing: 10) {
        let vol = Double(model.state.volume)
        LunarCapsuleMeter(
          value: vol,
          height: 22,
          tone: .gold,
          leadingSymbol: vol <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill",
          valuePillText: "\(Int((vol * 100).rounded()))%",
          tickCount: 7,
          enabled: true,
          onChanged: { model.setVolume(Float($0)) },
          onEnded: { model.setVolume(Float($0)) },
          accessibilityLabelText: L10n.text("音量"),
          accessibilityValueText: "\(Int((vol * 100).rounded()))%"
        )

        drawerButton(.lyrics, symbol: "quote.bubble.fill", label: L10n.text("歌词"))
        drawerButton(.queue, symbol: "list.bullet", label: L10n.text("待播队列"))
      }
      .padding(.horizontal, 14)
      .padding(.top, 12)
      .padding(.bottom, controller.drawer == .none ? 14 : 8)

      // Expandable Lyrics or Queue drawer directly on unified canvas
      if controller.drawer != .none {
        LunarTrianglePointer()
          .padding(.bottom, 4)
        Rectangle()
          .fill(palette.hairline)
          .frame(height: 1)
          .padding(.horizontal, 14)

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
    .background {
      LunarHorizonBackdrop().ignoresSafeArea()
    }
    .ignoresSafeArea()
  }

  private func modeToggle(_ mode: PlaybackMode, symbol: String, label: String) -> some View {
    let active = model.state.queue.mode == mode
    return Button {
      model.state.queue.mode = active ? .sequential : mode
      model.persist()
      model.prepareUpcomingPlayback()
    } label: {
      Image(systemName: symbol)
        .font(.system(size: 12, weight: .bold))
        .foregroundStyle(active ? LunarColors.lunarYellow : Color.white.opacity(0.55))
        .frame(width: 26, height: 26)
        .background(active ? Color.white.opacity(0.14) : .clear, in: Circle())
    }
    .accessibilityLabel(label)
    .help(label)
  }

  private func drawerButton(_ target: MiniPlayerDrawer, symbol: String, label: String) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let active = controller.drawer == target
    return Button {
      controller.drawer = active ? .none : target
    } label: {
      Image(systemName: symbol)
        .font(.system(size: 11.5, weight: .bold))
        .foregroundStyle(active ? palette.inkOnGold : palette.textSecondary)
        .frame(width: 26, height: 24)
        .background(active ? LunarColors.lunarYellow : palette.pillBackground, in: Capsule())
    }
    .buttonStyle(.plain)
    .help(label)
    .accessibilityLabel(label)
  }
}

/// Isolated playback-clock seek capsule so progress ticks never re-layout outer containers.
struct MiniClockSeekBar: View {
  @ObservedObject var clock: PlaybackClock
  let enabled: Bool
  let seek: (Double) -> Void
  var height: CGFloat = 22
  @State private var scrubFraction: Double? = nil

  private var position: Double {
    if let scrubFraction, clock.duration > 0 {
      return scrubFraction * clock.duration
    }
    return clock.position
  }

  var body: some View {
    let progress = clock.duration > 0 ? min(1, max(0, position / clock.duration)) : 0
    LunarCapsuleMeter(
      value: progress,
      height: height,
      onHero: true,
      tone: .gold,
      leadingSymbol: "waveform",
      valuePillText: Track.time(position),
      tickCount: 8,
      enabled: enabled && clock.duration > 0,
      onChanged: { scrubFraction = $0 },
      onEnded: { fraction in
        scrubFraction = nil
        if clock.duration > 0 { seek(fraction * clock.duration) }
      },
      accessibilityLabelText: L10n.text("播放进度"),
      accessibilityValueText: "\(Track.time(position)) / \(Track.time(clock.duration))"
    )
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
                        .font(LunarTypography.body(isCurrent ? 14 : 12.5, weight: isCurrent ? .heavy : .medium))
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
              .padding(.vertical, 18)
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
              .font(LunarTypography.body(13, weight: .medium))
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
    let upcoming = model.state.queue.upcoming
    return VStack(spacing: 0) {
      HStack {
        LunarEyebrow(text: L10n.text("待播队列"))
        Spacer()
        if !upcoming.isEmpty {
          Button(L10n.text("清除")) { model.clearUpcoming() }
            .buttonStyle(.plain)
            .font(LunarTypography.body(11.5, weight: .bold))
            .foregroundStyle(palette.accentGoldText)
        }
      }
      .padding(.horizontal, 16)
      .padding(.top, 10)
      .padding(.bottom, 6)

      if upcoming.isEmpty {
        Text(L10n.text("暂无待播歌曲"))
          .font(LunarTypography.subtitle(12.5))
          .foregroundStyle(palette.textTertiary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          LazyVStack(spacing: 6) {
            ForEach(upcoming) { entry in
              Button {
                model.selectQueue(entry.id)
              } label: {
                HStack(spacing: 10) {
                  Artwork(url: entry.track.artwork, size: 30, radius: 6)
                  VStack(alignment: .leading, spacing: 2) {
                    Text(entry.track.title)
                      .font(LunarTypography.body(12.5, weight: .semibold))
                      .foregroundStyle(palette.textPrimary)
                      .lineLimit(1)
                    Text(entry.track.artist)
                      .font(LunarTypography.subtitle(11))
                      .foregroundStyle(palette.textSecondary)
                      .lineLimit(1)
                  }
                  Spacer(minLength: 0)
                  Text(Track.time(entry.track.duration))
                    .font(LunarTypography.subtitle(10.5).monospacedDigit())
                    .foregroundStyle(palette.textTertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(palette.insetFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
              }
              .buttonStyle(.plain)
            }
          }
          .padding(.horizontal, 14)
          .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
      }
    }
  }
}
