import MusicCore
import SwiftUI

/// Seamless native-vibrancy Lunar menu bar popover.
/// Root view intentionally leaves background transparent so NSPopover's arrow and body fuse cleanly.
struct MenuBarPlayerView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel

  let onOpenMini: (MiniPlayerDrawer?) -> Void
  let onOpenMain: () -> Void
  let onQuit: () -> Void

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(spacing: 12) {
      // Top status pill + quick pills
      HStack(spacing: 8) {
        HStack(spacing: 6) {
          Circle()
            .fill(
              model.isPlaying
                ? palette.mint
                : model.isLoadingAudio ? palette.accentGold : palette.coral
            )
            .frame(width: 7, height: 7)
          Text(
            model.isLoadingAudio
              ? L10n.text("载入中")
              : model.isPlaying
                ? L10n.text("正在播放")
                : model.current != nil ? L10n.text("已暂停") : L10n.text("尚未播放")
          )
          .font(.system(size: 11, weight: .bold, design: .rounded))
          .foregroundStyle(palette.textPrimary)
          .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(palette.pillBackground, in: Capsule())

        Spacer(minLength: 0)

        Text("YUIN")
          .font(.system(size: 11, weight: .heavy, design: .rounded))
          .tracking(2.2)
          .foregroundStyle(palette.wordmark)
      }

      // Single compact Lunar Hero strip
      LunarHeroCard(cornerRadius: 15, padding: 13, isLive: model.isPlaying) {
        VStack(spacing: 11) {
          HStack(spacing: 10) {
            Artwork(url: model.current?.artwork, size: 46, radius: 9)
              .shadow(color: .black.opacity(0.24), radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 2) {
              Text(model.current?.title ?? L10n.text("尚未播放"))
                .font(LunarTypography.body(13.5, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(1)
              Text(
                model.current.map {
                  [$0.artist, $0.album].filter { !$0.isEmpty }.joined(separator: " — ")
                } ?? L10n.text("选择一首歌曲，开始聆听")
              )
              .font(LunarTypography.subtitle(11))
              .foregroundStyle(LunarColors.lunarYellow)
              .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
              Button {
                model.next(backward: true)
              } label: {
                Image(systemName: "backward.fill")
                  .font(.system(size: 11.5, weight: .bold))
                  .foregroundStyle(.white.opacity(0.9))
                  .frame(width: 24, height: 24)
              }
              .accessibilityLabel(L10n.text("上一首"))

              Button {
                model.togglePlayback()
              } label: {
                ZStack {
                  Circle().fill(LunarColors.lunarYellow)
                  if model.isLoadingAudio {
                    ProgressView().controlSize(.mini).tint(palette.inkOnGold)
                  } else {
                    Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                      .font(.system(size: 13, weight: .bold))
                      .foregroundStyle(palette.inkOnGold)
                      .offset(x: model.isPlaying ? 0 : 1)
                  }
                }
                .frame(width: 32, height: 32)
              }
              .accessibilityLabel(model.isPlaying ? L10n.text("暂停") : L10n.text("播放"))

              Button {
                model.next()
              } label: {
                Image(systemName: "forward.fill")
                  .font(.system(size: 11.5, weight: .bold))
                  .foregroundStyle(.white.opacity(0.9))
                  .frame(width: 24, height: 24)
              }
              .accessibilityLabel(L10n.text("下一首"))
            }
            .buttonStyle(.plain)
            .disabled(model.current == nil)
          }

          MiniClockSeekBar(
            clock: model.clock,
            enabled: model.current != nil,
            seek: model.seek,
            height: 20
          )
        }
      }

      // Frameless volume meter + mode toggles directly on native vibrancy
      VStack(alignment: .leading, spacing: 6) {
        HStack {
          LunarEyebrow(text: L10n.text("音量"))
          Spacer()
          HStack(spacing: 5) {
            modeChip(.shuffle, symbol: "shuffle", label: L10n.text("随机播放"))
            modeChip(.repeatOne, symbol: "repeat.1", label: L10n.text("单曲循环"))
          }
        }
        let vol = Double(model.state.volume)
        LunarCapsuleMeter(
          value: vol,
          height: 22,
          tone: .gold,
          leadingSymbol: vol <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill",
          valuePillText: "\(Int((vol * 100).rounded()))%",
          tickCount: 8,
          enabled: true,
          onChanged: { model.setVolume(Float($0)) },
          onEnded: { model.setVolume(Float($0)) },
          accessibilityLabelText: L10n.text("音量"),
          accessibilityValueText: "\(Int((vol * 100).rounded()))%"
        )
      }

      Rectangle()
        .fill(palette.hairline)
        .frame(height: 1)

      // 4 equal-width Lunar footer pills
      HStack(spacing: 6) {
        footerPill(L10n.text("迷你窗"), role: .inset) {
          onOpenMini(nil)
        }
        footerPill(L10n.text("待播队列"), role: .inset) {
          onOpenMini(.queue)
        }
        footerPill(L10n.text("主窗口"), role: .inset) {
          onOpenMain()
        }
        footerPill(L10n.text("退出"), role: .coral) {
          onQuit()
        }
      }
    }
    .padding(14)
    .frame(width: 316)
  }

  private func modeChip(_ mode: PlaybackMode, symbol: String, label: String) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let active = model.state.queue.mode == mode
    return Button {
      model.state.queue.mode = active ? .sequential : mode
      model.persist()
      model.prepareUpcomingPlayback()
    } label: {
      Image(systemName: symbol)
        .font(.system(size: 10.5, weight: .bold))
        .foregroundStyle(active ? palette.inkOnGold : palette.textSecondary)
        .frame(width: 24, height: 20)
        .background(active ? LunarColors.lunarYellow : palette.pillBackground, in: Capsule())
    }
    .buttonStyle(.plain)
    .help(label)
    .accessibilityLabel(label)
  }

  private func footerPill(
    _ title: String,
    role: LunarPillButtonStyle.Role,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Text(title)
        .lineLimit(1)
        .frame(maxWidth: .infinity)
    }
    .buttonStyle(
      LunarPillButtonStyle(role: role, height: 28, horizontalPadding: 6, fontSize: 11.5))
  }
}
