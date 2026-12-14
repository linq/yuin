import MusicCore
import SwiftUI

struct PlayerBar: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  @ObservedObject private var miniPlayer = MiniPlayerController.shared
  @State private var showVolume = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return GeometryReader { geometry in
      let compact = geometry.size.width < 560
      HStack(spacing: compact ? 10 : 14) {
        PlaybackControls(compact: compact)
        HStack(spacing: 10) {
          Button {
            model.showNowPlaying = true
          } label: {
            Color.clear.frame(width: 38, height: 38)
              .contentShape(Rectangle())
              .anchorPreference(key: PlayerArtworkAnchors.self, value: .bounds) { [.mini: $0] }
          }
          .buttonStyle(.plain)
          .disabled(model.current == nil)
          .accessibilityLabel(L10n.text("展开正在播放"))

          VStack(alignment: .leading, spacing: 3) {
            Button {
              model.showNowPlaying = true
            } label: {
              PlayerTrackMetadata(track: model.current).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.current == nil)
            .help(
              model.current.map { "\($0.title)\n\($0.artist) — \($0.album)" }
                ?? L10n.text("展开正在播放"))
            SeekBar(compact: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)

        HStack(spacing: compact ? 8 : 10) {
          CurrentTrackMenu()
          Button {
            model.showLyrics = model.showNowPlaying ? !model.showLyrics : true
            model.showQueue = false
            model.showNowPlaying = true
          } label: {
            Image(systemName: "quote.bubble")
              .font(.system(size: 13.5, weight: .semibold))
              .foregroundStyle(
                model.showNowPlaying && model.showLyrics ? palette.inkOnGold : palette.textSecondary
              )
              .frame(width: 28, height: 28)
              .background(
                model.showNowPlaying && model.showLyrics ? LunarColors.lunarYellow : .clear,
                in: Circle())
          }
          .accessibilityLabel(L10n.text("歌词"))
          .help(L10n.text("歌词"))

          Button {
            if model.showNowPlaying { model.showLyrics = false }
            model.showQueue.toggle()
          } label: {
            Image(systemName: "list.bullet")
              .font(.system(size: 13.5, weight: .semibold))
              .foregroundStyle(model.showQueue ? palette.inkOnGold : palette.textSecondary)
              .frame(width: 28, height: 28)
              .background(
                model.showQueue ? LunarColors.lunarYellow : .clear,
                in: Circle())
          }
          .accessibilityLabel(model.showQueue ? L10n.text("隐藏待播队列") : L10n.text("显示待播队列"))
          .help(L10n.text("待播队列"))

          if !compact {
            Button {
              miniPlayer.toggle(model: model)
            } label: {
              Image(systemName: "pip")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(miniPlayer.isVisible ? palette.inkOnGold : palette.textSecondary)
                .frame(width: 28, height: 28)
                .background(
                  miniPlayer.isVisible ? LunarColors.lunarYellow : .clear,
                  in: Circle())
            }
            .accessibilityLabel(L10n.text("迷你播放器"))
            .help(L10n.text("迷你播放器"))

            Button {
              showVolume.toggle()
            } label: {
              Image(
                systemName: model.state.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill"
              )
              .font(.system(size: 13.5, weight: .semibold))
              .foregroundStyle(showVolume ? palette.accentGoldText : palette.textSecondary)
              .frame(width: 28, height: 28)
            }
            .accessibilityLabel(L10n.text("音量"))
            .help(L10n.text("音量"))
            .popover(isPresented: $showVolume, arrowEdge: .top) {
              VolumeControl()
                .padding(16)
                .frame(width: 248)
            }
          }
        }
        .buttonStyle(.plain)
      }
      .padding(.horizontal, compact ? 14 : 18)
      .frame(height: 58)
      .background(palette.floatingBarFill, in: Capsule())
      .overlay {
        RoundedRectangle(cornerRadius: 29, style: .circular)
          .strokeBorder(palette.hairline, lineWidth: 1)
          .allowsHitTesting(false)
      }
      .shadow(
        color: .black.opacity(palette.isDark ? 0.28 : 0.08),
        radius: palette.isDark ? 16 : 12, y: 5)
    }
    .frame(height: 58)
    .frame(maxWidth: 720)
  }
}

private struct PlaybackControls: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  var compact = false
  var large = false
  var spread = false
  var onHero = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    let primaryInk: Color = onHero ? .white : palette.textPrimary
    return HStack(spacing: spread ? 0 : large ? 20 : 10) {
      if !compact { modeButton(.shuffle, symbol: "shuffle", label: L10n.text("随机播放")) }
      if spread { Spacer(minLength: 10) }
      Button {
        model.next(backward: true)
      } label: {
        Image(systemName: "backward.fill")
          .font(.system(size: large ? 17 : 13, weight: .bold))
          .foregroundStyle(primaryInk)
          .frame(width: large ? 36 : 26, height: large ? 36 : 26)
      }
      .accessibilityLabel(L10n.text("上一首"))
      .help(L10n.text("上一首"))

      if spread { Spacer(minLength: 10) }
      Button {
        model.togglePlayback()
      } label: {
        ZStack {
          Circle()
            .fill(LunarColors.lunarYellow)
          if model.isLoadingAudio {
            ProgressView().controlSize(.small).tint(palette.inkOnGold)
          } else {
            Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
              .font(.system(size: large ? 19 : 14, weight: .bold))
              .foregroundStyle(palette.inkOnGold)
              .offset(x: model.isPlaying ? 0 : 1)
              .contentTransition(.symbolEffect(.replace))
          }
        }
        .frame(width: large ? 48 : 34, height: large ? 48 : 34)
      }
      .accessibilityLabel(
        model.isLoadingAudio
          ? L10n.text("取消载入") : model.isPlaying ? L10n.text("暂停") : L10n.text("播放")
      )
      .help(
        model.isLoadingAudio
          ? L10n.text("取消载入") : model.isPlaying ? L10n.text("暂停") : L10n.text("播放"))

      if spread { Spacer(minLength: 10) }
      Button {
        model.next()
      } label: {
        Image(systemName: "forward.fill")
          .font(.system(size: large ? 17 : 13, weight: .bold))
          .foregroundStyle(primaryInk)
          .frame(width: large ? 36 : 26, height: large ? 36 : 26)
      }
      .accessibilityLabel(L10n.text("下一首"))
      .help(L10n.text("下一首"))

      if spread { Spacer(minLength: 10) }
      if !compact { modeButton(.repeatOne, symbol: "repeat.1", label: L10n.text("单曲循环")) }
    }
    .buttonStyle(.plain)
    .disabled(model.current == nil)
  }

  private func modeButton(_ mode: PlaybackMode, symbol: String, label: String) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let active = model.state.queue.mode == mode
    let activeColor = onHero ? LunarColors.lunarYellow : palette.accentGoldText
    let inactiveColor = onHero ? Color.white.opacity(0.55) : palette.textTertiary
    return Button {
      model.state.queue.mode = active ? .sequential : mode
      model.persist()
      model.prepareUpcomingPlayback()
    } label: {
      Image(systemName: symbol)
        .font(.system(size: large ? 14 : 11, weight: .bold))
        .foregroundStyle(active ? activeColor : inactiveColor)
        .frame(width: large ? 28 : 22, height: large ? 28 : 24)
        .background(
          active ? (onHero ? Color.white.opacity(0.14) : palette.pillBackground) : .clear,
          in: Circle())
    }
    .accessibilityLabel(label)
    .accessibilityValue(active ? L10n.text("已开启") : L10n.text("已关闭"))
    .help(label)
  }
}

private struct CurrentTrackMenu: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  @State private var showDownload = false
  var onHero = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return Menu {
      if let track = model.current {
        Button(L10n.text("正在播放…")) { model.showNowPlaying = true }
        Button(L10n.text("加入喜欢的音乐")) { model.favorite(track) }
        Menu(L10n.text("添加到列表")) {
          ForEach(model.state.playlists) { list in
            Button(list.name) { model.add([track], to: list.id) }
          }
        }
        Button(L10n.text("下载…")) { showDownload = true }
        Divider()
        Picker(
          L10n.text("播放模式"),
          selection: Binding(
            get: { model.state.queue.mode },
            set: {
              model.state.queue.mode = $0
              model.persist()
              model.prepareUpcomingPlayback()
            })
        ) {
          ForEach(PlaybackMode.allCases, id: \.self) { Text($0.name).tag($0) }
        }
      }
    } label: {
      Image(systemName: "ellipsis")
        .font(.system(size: 13.5, weight: .bold))
        .foregroundStyle(onHero ? Color.white : palette.textSecondary)
        .frame(width: 24, height: 24)
    }
    .menuStyle(.borderlessButton)
    .menuIndicator(.hidden)
    .fixedSize()
    .tint(onHero ? .white : palette.textSecondary)
    .disabled(model.current == nil)
    .accessibilityLabel(L10n.text("歌曲操作"))
    .help(L10n.text("歌曲操作"))
    .sheet(isPresented: $showDownload) {
      if let track = model.current { DownloadSheet(tracks: [track]) }
    }
  }
}

private struct VolumeControl: View {
  @Environment(\.locale) private var locale
  @EnvironmentObject var model: AppModel
  var height: CGFloat = 24
  var onHero = false

  var body: some View {
    let vol = Double(model.state.volume)
    LunarCapsuleMeter(
      value: vol,
      height: height,
      onHero: onHero,
      tone: .gold,
      leadingSymbol: vol <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill",
      valuePillText: "\(Int((vol * 100).rounded()))%",
      tickCount: 9,
      enabled: true,
      onChanged: { model.setVolume(Float($0)) },
      onEnded: { model.setVolume(Float($0)) },
      accessibilityLabelText: L10n.text("音量"),
      accessibilityValueText: "\(Int((vol * 100).rounded()))%"
    )
  }
}

struct SeekBar: View {
  @Environment(\.locale) private var locale
  @EnvironmentObject var model: AppModel
  var compact = false
  var onHero = false
  var body: some View {
    ClockSeekBar(
      clock: model.clock, enabled: model.current != nil, seek: model.seek,
      compact: compact, onHero: onHero)
  }
}

private struct ClockSeekBar: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var clock: PlaybackClock
  let enabled: Bool
  let seek: (Double) -> Void
  var compact = false
  var onHero = false
  @State private var scrubFraction: Double? = nil

  private var position: Double {
    if let scrubFraction, clock.duration > 0 {
      return scrubFraction * clock.duration
    }
    return clock.position
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    if compact {
      CompactSeekSlider(
        position: clock.position, duration: clock.duration,
        enabled: enabled && clock.duration > 0, seek: seek
      ).frame(height: 12)
    } else {
      let progress = clock.duration > 0 ? min(1, max(0, position / clock.duration)) : 0
      VStack(spacing: 6) {
        LunarCapsuleMeter(
          value: progress,
          height: 26,
          onHero: onHero,
          tone: .gold,
          leadingSymbol: "waveform",
          valuePillText: Track.time(position),
          tickCount: 9,
          enabled: enabled && clock.duration > 0,
          onChanged: { fraction in scrubFraction = fraction },
          onEnded: { fraction in
            scrubFraction = nil
            if clock.duration > 0 { seek(fraction * clock.duration) }
          },
          accessibilityLabelText: L10n.text("播放进度"),
          accessibilityValueText: "\(Track.time(position)) / \(Track.time(clock.duration))"
        )
        HStack {
          Text(Track.time(position))
          Spacer()
          Text("−" + Track.time(max(0, clock.duration - position)))
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
        .foregroundStyle(onHero ? Color.white.opacity(0.68) : palette.textSecondary)
      }
    }
  }
}

struct QueueView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  @State private var showHistory = false
  @State private var browsing = false
  @State private var jumpRequest = 0
  @State private var scrollScope = NativeScrollScope()
  @State private var headerReference = QueueHeaderReference()
  var inPlayer: Bool? = nil
  private var player: Bool { inPlayer ?? model.showNowPlaying }
  private var upcoming: [QueueEntry] { model.state.queue.upcoming }

  var body: some View {
    queueContent.ignoresSafeArea(.container, edges: player ? [] : .top)
  }

  private var queueContent: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(spacing: 0) {
      ZStack(alignment: .bottomTrailing) {
        List {
          if player {
            header.padding(.vertical, 8)
              .listRowInsets(EdgeInsets(top: 0, leading: -8, bottom: 0, trailing: 8))
              .listRowBackground(Color.clear)
              .listRowSeparator(.visible)
              .listRowSeparatorTint(palette.hairline)
              .id("queue-start")
          }
          ForEach(upcoming) { entry in
            QueueTrackRow(entry: entry, player: player).id(entry.id)
              .listRowBackground(Color.clear)
              .listRowInsets(
                EdgeInsets(top: 0, leading: player ? -8 : -10, bottom: 0, trailing: player ? 8 : 4)
              )
              .listRowSeparatorTint(palette.hairline)
              .alignmentGuide(.listRowSeparatorLeading) { _ in 46 }
          }
          .onMove { offsets, target in model.moveUpcoming(from: offsets, to: target) }
          if upcoming.isEmpty {
            Text(L10n.text("暂无待播歌曲"))
              .font(LunarTypography.subtitle(13))
              .foregroundStyle(palette.textTertiary)
              .padding(.vertical, 18)
              .listRowBackground(Color.clear)
              .listRowSeparator(.hidden)
          }
          if !model.state.history.isEmpty {
            DisclosureGroup(L10n.text("播放历史"), isExpanded: $showHistory) {
              ForEach(model.state.history.prefix(30)) { track in
                HStack(spacing: 10) {
                  Artwork(url: track.artwork, size: player ? 34 : 28, radius: 6)
                  VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                      .font(LunarTypography.body(player ? 13.5 : 12.5, weight: .semibold))
                      .foregroundStyle(palette.textPrimary)
                      .lineLimit(1)
                    Text(
                      [track.artist, track.album].filter { !$0.isEmpty }.joined(separator: " — ")
                    )
                    .font(LunarTypography.subtitle(player ? 11.5 : 11))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                  }
                }
                .padding(.vertical, 5)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { model.play(track, in: [track]) }
                .contextMenu {
                  Button(L10n.text("播放")) { model.play(track, in: [track]) }
                  Button(L10n.text("下一首播放")) { model.enqueue(track, next: true) }
                  Button(L10n.text("添加到队尾")) { model.enqueue(track, next: false) }
                }
                .listRowBackground(Color.clear)
              }
            }
            .font(LunarTypography.body(player ? 13.5 : 12, weight: .bold))
            .foregroundStyle(palette.textSecondary)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
          }
        }
        .listStyle(.plain)
        .font(LunarTypography.body(player ? 14 : 12.5, weight: .medium))
        .contentMargins(.horizontal, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .alternatingRowBackgrounds(.disabled)
        .background(NativeScrollBoundary(scope: scrollScope, isStart: true))
        .overlay(NativeScrollBoundary(scope: scrollScope, isStart: false).allowsHitTesting(false))
        .background(
          QueueListAppearance(
            player: player, scope: scrollScope, headerReference: headerReference,
            headerHeight: QueueHeaderLayout.height,
            entryIDs: upcoming.map(\.id),
            active: player
              ? model.showNowPlaying && model.showQueue : !model.showNowPlaying && model.showQueue,
            jumpRequest: jumpRequest, browsingChanged: { browsing = $0 })
        )
        .overlay(alignment: .top) {
          if !player {
            browserHeader.frame(height: QueueHeaderLayout.height)
          }
        }
        if browsing {
          Button {
            jumpRequest += 1
          } label: {
            Label(L10n.text("回到接下来播放"), systemImage: "arrow.up.to.line")
          }
          .buttonStyle(LunarPillButtonStyle(role: .gold, height: 28, horizontalPadding: 12, fontSize: 11.5))
          .padding(10)
        }
      }
      if model.state.queue.mode == .shuffle {
        Text(L10n.text("随机模式会从队列中随机选择歌曲"))
          .font(LunarTypography.subtitle(11))
          .foregroundStyle(palette.textTertiary)
          .padding(10)
      }
    }
    .background {
      if !player {
        Color(nsColor: MusicSurface.content)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(L10n.text("待播队列"))
  }

  private var browserHeader: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(spacing: 0) {
      HStack(spacing: 8) {
        queueMode(.repeatOne, symbol: "repeat.1", label: L10n.text("单曲循环"))
        queueMode(.shuffle, symbol: "shuffle", label: L10n.text("随机播放"))
      }.padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 14)
      header.padding(.horizontal, 16).padding(.bottom, 10)
      Rectangle().fill(palette.hairline).frame(height: 1)
    }
    .background(QueueHeaderAnchor(reference: headerReference))
  }

  private var header: some View {
    let palette = LunarPalette.of(colorScheme)
    return HStack(spacing: 12) {
      Text(L10n.text("待播队列"))
        .font(LunarTypography.sectionTitle(player ? 15.5 : 14))
        .foregroundStyle(palette.textPrimary)
      Spacer(minLength: 0)
      Button(L10n.text("清除")) { model.clearUpcoming() }
        .buttonStyle(.plain)
        .font(LunarTypography.body(12.5, weight: .bold))
        .foregroundStyle(upcoming.isEmpty ? palette.textTertiary : palette.accentGoldText)
        .disabled(upcoming.isEmpty)
        .help(L10n.text("保留正在播放和播放历史"))
    }
  }

  private func queueMode(_ mode: PlaybackMode, symbol: String, label: String) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let selected = model.state.queue.mode == mode
    return Button {
      model.state.queue.mode = selected ? .sequential : mode
      model.persist()
      model.prepareUpcomingPlayback()
    } label: {
      Image(systemName: symbol)
        .font(.system(size: 15, weight: .bold))
        .foregroundStyle(selected ? palette.inkOnGold : palette.textSecondary)
        .frame(maxWidth: .infinity, minHeight: 34)
        .background(
          selected
            ? LunarColors.lunarYellow
            : (palette.isDark ? Color.white.opacity(0.10) : LunarColors.mauve.opacity(0.075)),
          in: Capsule())
    }
    .buttonStyle(.plain)
    .help(label)
    .accessibilityLabel(label)
    .accessibilityValue(selected ? L10n.text("已开启") : L10n.text("已关闭"))
  }
}

private struct QueueTrackRow: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  let entry: QueueEntry
  var current = false
  var player = false
  @State private var hovered = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return HStack(spacing: 12) {
      Artwork(url: entry.track.artwork, size: 34, radius: 7)
        .overlay(
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .strokeBorder(palette.hairline, lineWidth: 0.75))
      VStack(alignment: .leading, spacing: 3) {
        Text(entry.track.title)
          .font(LunarTypography.body(13.5, weight: current ? .bold : .semibold))
          .lineLimit(1)
          .foregroundStyle(current ? palette.accentGoldText : palette.textPrimary)
        Text(
          [entry.track.artist, entry.track.album].filter { !$0.isEmpty }.joined(separator: " — ")
        )
        .font(LunarTypography.subtitle(11.5))
        .foregroundStyle(palette.textSecondary)
        .lineLimit(1)
      }.frame(maxWidth: .infinity, alignment: .leading)
      if current {
        PlaybackStateIcon(isLoading: model.isLoadingAudio, isPlaying: model.isPlaying).frame(
          width: 16)
      }
      Menu {
        actions
      } label: {
        Image(systemName: "ellipsis")
      }
      .menuStyle(.borderlessButton)
      .menuIndicator(.hidden)
      .frame(width: 20)
      .foregroundStyle(palette.textSecondary)
      .tint(palette.textSecondary)
      .opacity(hovered ? 1 : 0.7)
      .accessibilityLabel(L10n.text("\(entry.track.title)的队列操作"))
    }
    .padding(.vertical, 7)
    .contentShape(Rectangle())
    .onHover { hovered = $0 }
    .onTapGesture(count: 2) { model.selectQueue(entry.id) }
    .contextMenu { actions }
    .help("\(entry.track.title) — \(entry.track.artist)")
  }

  @ViewBuilder private var actions: some View {
    Button(L10n.text("播放")) { model.selectQueue(entry.id) }
    if !current { Button(L10n.text("移到下一首")) { model.playNext(entry.id) } }
    Button(L10n.text("从队列移除"), role: .destructive) { model.removeQueue(entry.id) }
  }
}

struct PlaybackStateIcon: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  var isLoading = false
  var isPlaying = false
  var onDarkSurface = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    Group {
      if isLoading {
        ProgressView().controlSize(.mini)
      } else {
        Image(systemName: isPlaying ? "waveform" : "pause.fill")
          .font(.system(size: 11, weight: .bold))
      }
    }
    .foregroundStyle(onDarkSurface ? LunarColors.lunarYellow : palette.accentGoldText)
    .accessibilityLabel(
      isLoading ? L10n.text("载入中") : isPlaying ? L10n.text("正在播放") : L10n.text("已暂停"))
  }
}

struct NowPlayingView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel

  private var isFavorite: Bool {
    guard let current = model.current else { return false }
    return model.state.playlists.first?.tracks.contains(where: { $0.id == current.id }) == true
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return GeometryReader { geometry in
      let split = model.showLyrics || model.showQueue
      let stageWidth = split
        ? min(390, max(290, geometry.size.width * 0.40))
        : min(410, max(310, geometry.size.width * 0.44))
      let coverSize = min(stageWidth - 72, max(136, geometry.size.height * 0.34))

      ZStack(alignment: .topLeading) {
        HStack(spacing: 0) {
          // Left / Center Hero Stage
          VStack(spacing: 12) {
            Spacer(minLength: 68)
            LunarHeroCard(cornerRadius: 24, padding: 20, isLive: model.isPlaying) {
              VStack(spacing: 16) {
                // Hero top bar: status pill + favorite + menu
                HStack(spacing: 8) {
                  HStack(spacing: 6) {
                    Circle()
                      .fill(
                        model.isPlaying
                          ? LunarColors.mintGreen
                          : model.isLoadingAudio ? LunarColors.lunarYellow : Color.white.opacity(0.45)
                      )
                      .frame(width: 7, height: 7)
                    Text(
                      model.isLoadingAudio
                        ? L10n.text("载入中")
                        : model.isPlaying ? L10n.text("正在播放") : L10n.text("已暂停")
                    )
                    .font(LunarTypography.eyebrow())
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.92))
                  }
                  .padding(.horizontal, 10)
                  .frame(height: 24)
                  .background(Color.white.opacity(0.14), in: Capsule())

                  Spacer(minLength: 0)

                  Button {
                    if let track = model.current { model.favorite(track) }
                  } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                      .font(.system(size: 13.5, weight: .bold))
                      .foregroundStyle(isFavorite ? LunarColors.lunarYellow : .white.opacity(0.86))
                      .frame(width: 28, height: 28)
                      .background(Color.white.opacity(0.14), in: Circle())
                  }
                  .buttonStyle(.plain)
                  .disabled(model.current == nil || isFavorite)
                  .accessibilityLabel(isFavorite ? L10n.text("已加入喜欢的音乐") : L10n.text("加入喜欢的音乐"))

                  CurrentTrackMenu(onHero: true)
                    .frame(width: 28, height: 28)
                    .background(Color.white.opacity(0.14), in: Circle())
                }

                // Cover anchor inside Hero Card
                cover(coverSize)

                // Track metadata
                VStack(spacing: 4) {
                  Text(model.current?.title ?? L10n.text("尚未播放"))
                    .font(LunarTypography.heroTitle(20))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .textSelection(.enabled)
                  Text(
                    model.current.map {
                      [$0.artist, $0.album].filter { !$0.isEmpty }.joined(separator: " — ")
                    } ?? L10n.text("选择一首歌曲，开始聆听")
                  )
                  .font(LunarTypography.body(13, weight: .semibold))
                  .foregroundStyle(LunarColors.lunarYellow)
                  .lineLimit(1)
                }
                .frame(maxWidth: .infinity)

                // Capsule Seek Bar
                SeekBar(onHero: true)

                // Transport Controls
                PlaybackControls(large: true, spread: true, onHero: true)
                  .frame(maxWidth: .infinity)
                  .padding(.top, 2)
              }
            }
            .frame(width: stageWidth)

            // Signature golden pointer + contextual platform/quality pill
            LunarTrianglePointer()
            HStack(spacing: 8) {
              Image(systemName: "waveform.path")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(palette.accentGoldText)
              Text(
                model.current.map {
                  "\($0.platform.name) · \(model.state.playbackQuality.uppercased())"
                } ?? L10n.text("余音音频引擎")
              )
              .font(LunarTypography.subtitle(11.5).monospacedDigit())
              .foregroundStyle(palette.textSecondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background(
              RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(palette.insetFill)
            )

            Spacer(minLength: 56)
          }
          .frame(maxWidth: split ? geometry.size.width * 0.48 : .infinity, maxHeight: .infinity)

          if model.showNowPlaying, split {
            Rectangle()
              .fill(palette.hairline)
              .frame(width: 1)
              .padding(.vertical, 76)

            Group {
              if model.showQueue {
                QueueView()
                  .mask {
                    LinearGradient(
                      stops: [
                        .init(color: .black, location: 0), .init(color: .black, location: 0.90),
                        .init(color: .clear, location: 1),
                      ], startPoint: .top, endPoint: .bottom)
                  }
                  .padding(.horizontal, geometry.size.width < 900 ? 18 : 34)
                  .padding(.top, 78)
                  .padding(.bottom, 54)
              } else if let track = model.current {
                LyricsPanel(track: track, clock: model.clock, seek: model.seek).id(track.id)
                  .padding(.horizontal, geometry.size.width < 900 ? 18 : 34)
                  .padding(.top, 64)
                  .padding(.bottom, 54)
              }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .overlay(alignment: .top) {
      ZStack {
        LunarWordmark(size: 17)
        HStack {
          Button {
            model.showNowPlaying = false
          } label: {
            Image(systemName: "xmark")
              .font(.system(size: 13.5, weight: .bold))
              .foregroundStyle(palette.textPrimary)
              .frame(width: 30, height: 30)
              .background(palette.pillBackground, in: Circle())
          }
          .buttonStyle(.plain)
          .keyboardShortcut(.cancelAction)
          .accessibilityLabel(L10n.text("返回浏览"))
          .help(L10n.text("返回浏览"))

          Button {
            model.showNowPlaying = false
            MiniPlayerController.shared.show(model: model)
          } label: {
            Image(systemName: "pip")
              .font(.system(size: 13, weight: .bold))
              .foregroundStyle(palette.textPrimary)
              .frame(width: 30, height: 30)
              .background(palette.pillBackground, in: Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(L10n.text("迷你播放器"))
          .help(L10n.text("迷你播放器"))

          Spacer()

          VolumeControl(height: 26)
            .frame(width: 158)
        }
        .padding(.leading, 86)
        .padding(.trailing, 18)
      }
      .frame(height: 44)
      .padding(.top, 12)
    }
    .overlay(alignment: .bottom) {
      footer.padding(.bottom, 16)
    }
    .background {
      LunarHorizonBackdrop().ignoresSafeArea()
    }
  }

  private func cover(_ size: CGFloat) -> some View {
    Color.clear.frame(width: size, height: size)
      .anchorPreference(key: PlayerArtworkAnchors.self, value: .bounds) { [.expanded: $0] }
      .accessibilityHidden(true)
  }

  private var footer: some View {
    let palette = LunarPalette.of(colorScheme)
    return HStack(spacing: 3) {
      footerTab(
        active: model.showLyrics && !model.showQueue,
        symbol: "quote.bubble.fill",
        title: L10n.text("歌词")
      ) {
        model.showLyrics.toggle()
        model.showQueue = false
      }
      footerTab(
        active: model.showQueue,
        symbol: "list.bullet",
        title: L10n.text("待播队列")
      ) {
        model.showQueue.toggle()
        if model.showQueue { model.showLyrics = false }
      }
    }
    .padding(3)
    .background(
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(palette.tabTrackFill)
    )
  }

  private func footerTab(active: Bool, symbol: String, title: String, action: @escaping () -> Void) -> some View {
    let palette = LunarPalette.of(colorScheme)
    return Button(action: action) {
      HStack(spacing: 6) {
        Image(systemName: symbol)
          .font(.system(size: 12, weight: .bold))
        Text(title)
          .font(.system(size: 12, weight: active ? .bold : .semibold, design: .rounded))
      }
      .foregroundStyle(active ? palette.textPrimary : palette.textSecondary)
      .padding(.horizontal, 14)
      .frame(height: 28)
      .background {
        if active {
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(palette.tabActiveFill)
            .shadow(color: .black.opacity(palette.isDark ? 0 : 0.08), radius: 3, y: 1)
        }
      }
      .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .help(title)
  }
}

/// A single cover is drawn above both layouts; only its frame and corner radius animate.
struct PlayerArtworkAnchors: PreferenceKey {
  enum Placement: Hashable { case mini, expanded }
  static var defaultValue: [Placement: Anchor<CGRect>] = [:]
  static func reduce(
    value: inout [Placement: Anchor<CGRect>],
    nextValue: () -> [Placement: Anchor<CGRect>]
  ) {
    value.merge(nextValue(), uniquingKeysWith: { _, new in new })
  }
}
