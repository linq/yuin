import AppKit
import MusicCore
import SwiftUI

struct DownloadsView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.musicPageIsActive) private var isActive
  @State private var selection = Set<UUID>()
  @EnvironmentObject var model: AppModel

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(alignment: .leading, spacing: 14) {
      // Frameless top directory summary strip directly on canvas
      HStack(spacing: 10) {
        Image(systemName: "folder.fill")
          .font(.system(size: 12.5, weight: .semibold))
          .foregroundStyle(palette.accentGoldText)
        Text(model.state.downloadDirectory)
          .font(LunarTypography.subtitle(11.5))
          .foregroundStyle(palette.textSecondary)
          .lineLimit(1)
          .truncationMode(.middle)
          .textSelection(.enabled)
        Spacer(minLength: 0)
        Button(L10n.text("保存位置…")) { model.chooseDirectory() }
          .buttonStyle(LunarPillButtonStyle(role: .neutral, height: 26, horizontalPadding: 11, fontSize: 11.5))
      }
      .padding(.horizontal, 14)
      .frame(height: 40)
      .background(palette.insetFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
      .padding(.horizontal, 32)
      .padding(.top, 20)

      if model.state.downloads.isEmpty {
        ContentUnavailableView(
          L10n.text("还没有下载"), systemImage: "arrow.down.circle",
          description: Text(L10n.text("在歌曲菜单中选择下载，或批量下载整个列表。"))
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          LunarSectionFrame(cornerRadius: 16, padding: 10) {
            LazyVStack(spacing: 8) {
              ForEach(model.state.downloads.reversed()) { job in
                downloadRow(job)
              }
            }
          }
          .padding(.horizontal, 32)
          .padding(.bottom, 20)
          .accessibilityHidden(!isActive)
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, FloatingPlayerOverlay.scrollClearance, for: .scrollContent)
        .background(ScrollPositionMemory(active: isActive))
      }
    }
    .toolbar {
      if isActive {
        ToolbarItem(placement: .primaryAction) {
          Button {
            model.chooseDirectory()
          } label: {
            MusicToolbarLabel(symbol: "folder", title: L10n.text("保存位置…"))
          }
          .buttonStyle(.plain)
        }
      }
    }
    .onChange(of: model.state.downloads.map(\.id)) { _, ids in
      selection.formIntersection(Set(ids))
    }
  }

  private func downloadRow(_ job: DownloadJob) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let isFailed = job.status == .failed
    let isCompleted = [.completed, .skipped].contains(job.status)
    return HStack(spacing: 12) {
      Artwork(url: job.track.artwork, size: 36, radius: 7)
      VStack(alignment: .leading, spacing: 3) {
        Text(job.track.title)
          .font(LunarTypography.body(13.5, weight: .bold))
          .foregroundStyle(palette.textPrimary)
          .lineLimit(1)
        HStack(spacing: 6) {
          Text(job.track.artist)
            .font(LunarTypography.subtitle(11.5))
            .foregroundStyle(palette.textSecondary)
            .lineLimit(1)
          Text(job.quality.uppercased())
            .font(.system(size: 9.5, weight: .bold, design: .rounded))
            .foregroundStyle(palette.accentGoldText)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(palette.pillBackground, in: Capsule())
        }
        if let error = job.error {
          Text(error)
            .font(LunarTypography.subtitle(11))
            .foregroundStyle(palette.danger)
            .lineLimit(2)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      if job.status == .downloading {
        LunarCapsuleMeter(
          value: job.progress,
          height: 22,
          tone: .gold,
          leadingSymbol: "arrow.down",
          valuePillText: "\(Int((job.progress * 100).rounded()))%",
          tickCount: 6,
          enabled: true
        )
        .frame(width: 150)
      } else {
        HStack(spacing: 6) {
          Circle()
            .fill(isFailed ? palette.danger : isCompleted ? palette.mint : palette.accentGold)
            .frame(width: 6, height: 6)
          Text(job.status.name)
            .font(LunarTypography.subtitle(11.5))
            .foregroundStyle(isFailed ? palette.danger : palette.textSecondary)
        }
        .padding(.horizontal, 9)
        .frame(height: 24)
        .background(palette.pillBackground, in: Capsule())
      }

      if [.queued, .resolving, .downloading].contains(job.status) {
        Button {
          model.cancelDownload(job.id)
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(palette.textSecondary)
            .frame(width: 26, height: 26)
            .background(palette.pillBackground, in: Circle())
        }
        .buttonStyle(.plain)
        .help(L10n.text("取消下载"))
      }

      if [.failed, .cancelled].contains(job.status) {
        Button(L10n.text("重试")) { model.retryDownload(job.id) }
          .buttonStyle(LunarPillButtonStyle(role: .coral, height: 26, horizontalPadding: 11, fontSize: 11.5))
      }

      if let path = job.file, isCompleted {
        Button {
          model.play(job.track)
        } label: {
          Image(systemName: "play.fill")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(palette.inkOnGold)
            .frame(width: 28, height: 28)
            .background(LunarColors.lunarYellow, in: Circle())
        }
        .buttonStyle(.plain)
        .help(L10n.text("播放已下载歌曲"))

        Button {
          NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } label: {
          Image(systemName: "folder")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(palette.textPrimary)
            .frame(width: 28, height: 28)
            .background(palette.pillBackground, in: Circle())
        }
        .buttonStyle(.plain)
        .help(L10n.text("在 Finder 显示"))
      }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
    .background(
      isFailed
        ? palette.coral.opacity(palette.isDark ? 0.13 : 0.08)
        : palette.insetFill,
      in: RoundedRectangle(cornerRadius: 11, style: .continuous)
    )
    .overlay {
      if isFailed {
        RoundedRectangle(cornerRadius: 11, style: .continuous)
          .strokeBorder(palette.coral.opacity(0.28), lineWidth: 1)
      }
    }
  }
}

struct DownloadSheet: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  @Environment(\.dismiss) var dismiss
  let tracks: [Track]
  @State private var quality = "320k"

  private var choices: [String] {
    guard let first = tracks.first else { return [] }
    let intersection = tracks.dropFirst().reduce(Set(model.qualities(for: first))) {
      $0.intersection(model.qualities(for: $1))
    }
    return ["128k", "320k", "flac", "flac24bit"].filter { intersection.contains($0) }
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 4) {
        LunarEyebrow(text: L10n.text("下载"))
        Text(L10n.text("下载 \(tracks.count) 首歌曲"))
          .font(LunarTypography.heroTitle(20))
          .foregroundStyle(palette.textPrimary)
        Text(L10n.text("选择下载音质，文件将保存在指定目录。已有文件会跳过。"))
          .font(LunarTypography.subtitle(12))
          .foregroundStyle(palette.textSecondary)
      }

      Rectangle().fill(palette.hairline).frame(height: 1)

      if choices.isEmpty {
        HStack(spacing: 10) {
          Image(systemName: "exclamationmark.triangle.fill")
            .foregroundStyle(palette.coral)
          Text(L10n.text("当前音乐源无法以同一种音质下载这些歌曲，请先启用源或按平台分批选择。"))
            .font(LunarTypography.subtitle(12))
            .foregroundStyle(palette.textPrimary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
          palette.coral.opacity(palette.isDark ? 0.13 : 0.08),
          in: RoundedRectangle(cornerRadius: 11, style: .continuous))
      } else {
        VStack(alignment: .leading, spacing: 8) {
          LunarEyebrow(text: L10n.text("音质"))
          HStack(spacing: 6) {
            ForEach(choices, id: \.self) { option in
              let active = quality == option
              Button {
                quality = option
              } label: {
                Text(option.uppercased())
                  .font(.system(size: 12, weight: .bold, design: .rounded))
                  .foregroundStyle(active ? palette.inkOnGold : palette.textPrimary)
                  .padding(.horizontal, 14)
                  .frame(height: 30)
                  .background(active ? LunarColors.lunarYellow : palette.pillBackground, in: Capsule())
              }
              .buttonStyle(.plain)
            }
          }
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        LunarEyebrow(text: L10n.text("下载目录"))
        HStack(spacing: 10) {
          Text(model.state.downloadDirectory)
            .font(LunarTypography.subtitle(12))
            .foregroundStyle(palette.textSecondary)
            .lineLimit(2)
            .textSelection(.enabled)
          Spacer()
          Button(L10n.text("更改…")) { model.chooseDirectory() }
            .buttonStyle(LunarPillButtonStyle(role: .neutral, height: 28, horizontalPadding: 12, fontSize: 12))
        }
        .padding(12)
        .background(palette.insetFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
      }

      HStack(spacing: 10) {
        Spacer()
        Button(L10n.text("取消"), role: .cancel) { dismiss() }
          .buttonStyle(LunarPillButtonStyle(role: .neutral, height: 32, horizontalPadding: 16, fontSize: 12.5))
        Button(L10n.text("开始下载")) {
          model.state.downloadQuality = quality
          model.enqueueDownloads(tracks, quality: quality)
          dismiss()
        }
        .buttonStyle(LunarPillButtonStyle(role: .gold, height: 32, horizontalPadding: 18, fontSize: 12.5))
        .disabled(!choices.contains(quality) || tracks.isEmpty)
      }
      .padding(.top, 4)
    }
    .padding(26)
    .frame(width: 500)
    .background {
      LunarHorizonBackdrop().ignoresSafeArea()
    }
    .onAppear {
      quality =
        choices.contains(model.state.downloadQuality)
        ? model.state.downloadQuality : choices.first ?? "320k"
    }
  }
}
