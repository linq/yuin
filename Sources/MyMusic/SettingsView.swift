import AppKit
import MusicCore
import SwiftUI

struct SettingsView: View {
  private enum Pane: String, CaseIterable, Identifiable {
    case general, playback, files, advanced
    var id: String { rawValue }
    var title: String {
      switch self {
      case .general: return L10n.text("通用")
      case .playback: return L10n.text("播放设置")
      case .files: return L10n.text("文件")
      case .advanced: return L10n.text("高级")
      }
    }
    var symbol: String {
      switch self {
      case .general: return "gearshape"
      case .playback: return "play.circle"
      case .files: return "folder"
      case .advanced: return "slider.horizontal.3"
      }
    }
  }

  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  @AppStorage(MusicLanguage.preferenceKey) private var language: MusicLanguage = .system
  @AppStorage(TrackListDensity.preferenceKey) private var density: TrackListDensity = .standard
  @AppStorage("appearanceMode") private var appearance: MusicAppearance = .system
  @State private var selectedPane: Pane = .general

  private var qualities: [String] {
    let available = Set(model.capabilities.values.flatMap(\.qualitys))
    return ["128k", "320k", "flac", "flac24bit"].filter { available.contains($0) }
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(spacing: 0) {
      // Seamless Lunar header
      HStack {
        LunarWordmark(size: 15, alignment: .leading)
        Spacer(minLength: 16)
        LunarSegmentedControl(
          options: Pane.allCases,
          selection: $selectedPane,
          title: { $0.title },
          symbol: { $0.symbol }
        )
      }
      .padding(.horizontal, 24)
      .padding(.top, 18)
      .padding(.bottom, 14)

      Rectangle().fill(palette.hairline).frame(height: 1)

      ScrollView {
        Group {
          switch selectedPane {
          case .general: generalPane
          case .playback: playbackPane
          case .files: filesPane
          case .advanced: advancedPane
          }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.horizontal, 28)
        .padding(.vertical, 22)
      }
      .scrollContentBackground(.hidden)

      Rectangle().fill(palette.hairline).frame(height: 1)

      HStack {
        let version =
          Bundle.main.bundleIdentifier == "local.mymusic.mac"
          ? (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "0.2.1")
          : "0.2.1"
        Text(L10n.text("余音") + "  " + L10n.text("\(version) · 开发版"))
          .font(LunarTypography.subtitle(11.5))
          .foregroundStyle(palette.textTertiary)
        Spacer()
        Button(L10n.text("完成")) { NSApp.keyWindow?.performClose(nil) }
          .keyboardShortcut(.defaultAction)
          .buttonStyle(LunarPillButtonStyle(role: .gold, height: 30, horizontalPadding: 18, fontSize: 12.5))
      }
      .padding(.horizontal, 24)
      .padding(.vertical, 12)
    }
    .frame(width: 680, height: 410)
    .background {
      LunarHorizonBackdrop().ignoresSafeArea()
    }
    .background(WindowChrome())
    .onChange(of: model.state.playbackQuality) { _, _ in model.persist() }
    .onChange(of: model.state.downloadQuality) { _, _ in model.persist() }
    .onDisappear { model.persist() }
  }

  private var generalPane: some View {
    let palette = LunarPalette.of(colorScheme)
    return Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 18) {
      row("外观模式") {
        VStack(alignment: .leading, spacing: 8) {
          LunarSegmentedControl(
            options: MusicAppearance.allCases,
            selection: $appearance,
            title: { $0.name }
          )
          note("跟随系统时，应用会随 macOS 的亮色、深色外观自动切换。")
        }
      }
      hairlineRow(palette)
      row("应用语言") {
        VStack(alignment: .leading, spacing: 8) {
          LunarSegmentedControl(
            options: MusicLanguage.allCases,
            selection: $language,
            title: { $0.name }
          )
          note("默认跟随 macOS 语言，切换后立即生效。")
        }
      }
      hairlineRow(palette)
      row("歌曲列表密度") {
        LunarSegmentedControl(
          options: TrackListDensity.allCases,
          selection: Binding(
            get: { density },
            set: {
              guard density != $0 else { return }
              TrackListDensity.prepareForChange()
              density = $0
            }),
          title: { $0.name }
        )
      }
    }
  }

  private var playbackPane: some View {
    let palette = LunarPalette.of(colorScheme)
    return Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 18) {
      row("音质") { qualityPicker(playback: true) }
      hairlineRow(palette)
      row("切歌淡出") {
        VStack(alignment: .leading, spacing: 8) {
          LunarCapsuleMeter(
            value: model.state.crossfadeSeconds / 12.0,
            height: 24,
            tone: .gold,
            leadingSymbol: "waveform.path",
            valuePillText: model.state.crossfadeSeconds == 0
              ? L10n.text("关闭") : L10n.text("\(Int(model.state.crossfadeSeconds)) 秒"),
            tickCount: 12,
            enabled: true,
            onChanged: { fraction in
              let seconds = (fraction * 12).rounded()
              if model.state.crossfadeSeconds != seconds {
                model.state.crossfadeSeconds = seconds
              }
            },
            onEnded: { fraction in
              model.state.crossfadeSeconds = (fraction * 12).rounded()
              model.persist()
            },
            accessibilityLabelText: L10n.text("切歌淡出时长"),
            accessibilityValueText: model.state.crossfadeSeconds == 0
              ? L10n.text("关闭") : L10n.text("\(Int(model.state.crossfadeSeconds)) 秒")
          )
          .frame(maxWidth: 320)
          note("新歌曲直接播放，原歌曲按设定时长淡出。0 秒关闭。")
        }
      }
      hairlineRow(palette)
      row("待播队列") { note("重启后恢复待播队列，但不会自动播放。") }
    }
  }

  private var filesPane: some View {
    let palette = LunarPalette.of(colorScheme)
    return Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 18) {
      row("音质") { qualityPicker(playback: false) }
      hairlineRow(palette)
      row("下载目录") {
        VStack(alignment: .leading, spacing: 10) {
          Text(model.state.downloadDirectory)
            .font(LunarTypography.subtitle(12))
            .foregroundStyle(palette.textSecondary)
            .lineLimit(2)
            .textSelection(.enabled)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.insetFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          Button(L10n.text("选择…")) { model.chooseDirectory() }
            .buttonStyle(LunarPillButtonStyle(role: .neutral, height: 28, horizontalPadding: 14, fontSize: 12))
        }
      }
      hairlineRow(palette)
      row("下载") { note("同时下载两首。") }
    }
  }

  private var advancedPane: some View {
    Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 18) {
      row("备份与恢复") {
        VStack(alignment: .leading, spacing: 14) {
          note("备份包含列表、历史、设置和音乐源脚本；音频文件保留在下载目录，不包含在备份中。")
          HStack(spacing: 10) {
            Button(L10n.text("导出备份…")) { model.exportBackup() }
              .buttonStyle(LunarPillButtonStyle(role: .gold, height: 30, horizontalPadding: 14, fontSize: 12))
            Button(L10n.text("恢复备份…")) { model.restoreBackup() }
              .buttonStyle(LunarPillButtonStyle(role: .neutral, height: 30, horizontalPadding: 14, fontSize: 12))
          }
        }
      }
    }
  }

  private func hairlineRow(_ palette: LunarPalette) -> some View {
    Rectangle()
      .fill(palette.hairline)
      .frame(height: 1)
      .gridCellUnsizedAxes(.horizontal)
  }

  private func row<Content: View>(_ title: MusicLocalizedText, @ViewBuilder content: () -> Content)
    -> some View
  {
    let palette = LunarPalette.of(colorScheme)
    return GridRow(alignment: .firstTextBaseline) {
      Text(L10n.text(title))
        .font(LunarTypography.body(13, weight: .bold))
        .foregroundStyle(palette.textPrimary)
        .frame(width: 132, alignment: .trailing)
      content().frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func note(_ text: MusicLocalizedText) -> some View {
    let palette = LunarPalette.of(colorScheme)
    return Text(L10n.text(text))
      .font(LunarTypography.subtitle(11.5))
      .foregroundStyle(palette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
  }

  @ViewBuilder private func qualityPicker(playback: Bool) -> some View {
    let palette = LunarPalette.of(colorScheme)
    if qualities.isEmpty {
      note("启用音乐源后可选择默认音质。")
    } else {
      let current = playback ? model.state.playbackQuality : model.state.downloadQuality
      HStack(spacing: 6) {
        ForEach(qualities, id: \.self) { option in
          let active = current == option
          Button {
            if playback {
              model.state.playbackQuality = option
            } else {
              model.state.downloadQuality = option
            }
          } label: {
            Text(option.uppercased())
              .font(.system(size: 11.5, weight: .bold, design: .rounded))
              .foregroundStyle(active ? palette.inkOnGold : palette.textPrimary)
              .padding(.horizontal, 12)
              .frame(height: 28)
              .background(active ? LunarColors.lunarYellow : palette.pillBackground, in: Capsule())
          }
          .buttonStyle(.plain)
        }
      }
    }
  }
}
