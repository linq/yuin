import MusicCore
import SwiftUI

struct SourcesView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.musicPageIsActive) private var isActive
  @EnvironmentObject var model: AppModel
  @State private var link = ""

  private var activeSource: SourceRecord? {
    guard model.sourceReady else { return nil }
    return model.state.sources.first { $0.id == model.state.activeSourceID }
  }

  private var inactiveSources: [SourceRecord] {
    model.state.sources.filter { $0.id != activeSource?.id }
  }

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(alignment: .leading, spacing: 16) {
      // Frameless top import strip directly on canvas
      HStack(spacing: 10) {
        Image(systemName: "link")
          .font(.system(size: 13, weight: .bold))
          .foregroundStyle(palette.accentGoldText)
        TextField(L10n.text("粘贴音乐源的 HTTP(S) 链接"), text: $link)
          .textFieldStyle(.plain)
          .font(LunarTypography.body(13, weight: .medium))
          .foregroundStyle(palette.textPrimary)
        Button(L10n.text("在线导入")) {
          let value = link
          Task { await model.importOnline(value) }
        }
        .buttonStyle(LunarPillButtonStyle(role: .gold, height: 30, horizontalPadding: 14, fontSize: 12))
        .disabled(link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.sourceBusy)
      }
      .padding(.leading, 14)
      .padding(.trailing, 8)
      .frame(height: 44)
      .background(palette.insetFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .strokeBorder(palette.hairline, lineWidth: 1)
      )
      .padding(.horizontal, 32)

      if model.sourceBusy {
        HStack(spacing: 8) {
          ProgressView().controlSize(.small)
          Text(L10n.text("正在导入或验证音乐源…"))
            .font(LunarTypography.subtitle(12))
            .foregroundStyle(palette.textSecondary)
        }
        .padding(.horizontal, 32)
      }

      if let issue = model.sourceIssue {
        HStack(spacing: 10) {
          Image(systemName: "exclamationmark.triangle.fill")
            .foregroundStyle(palette.coral)
          Text(issue)
            .font(LunarTypography.subtitle(12))
            .foregroundStyle(palette.textPrimary)
            .textSelection(.enabled)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
          palette.coral.opacity(palette.isDark ? 0.13 : 0.08),
          in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 11, style: .continuous)
            .strokeBorder(palette.coral.opacity(0.28), lineWidth: 1)
        )
        .padding(.horizontal, 32)
      }

      if model.state.sources.isEmpty {
        ContentUnavailableView(
          L10n.text("添加你的第一个音乐源"), systemImage: "waveform.path",
          description: Text(L10n.text("支持本地 .js 文件或在线链接。\n导入后点击启用，即可尝试播放和下载。"))
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          VStack(alignment: .leading, spacing: 18) {
            if let active = activeSource {
              activeHeroCard(active)
            }

            if !inactiveSources.isEmpty {
              VStack(alignment: .leading, spacing: 8) {
                LunarEyebrow(text: L10n.text("可用音乐源"))
                  .padding(.leading, 4)
                LunarSectionFrame(cornerRadius: 16, padding: 10) {
                  VStack(spacing: 8) {
                    ForEach(inactiveSources) { source in
                      inactiveSourceRow(source)
                    }
                  }
                }
              }
            }
          }
          .padding(.horizontal, 32)
          .padding(.top, 2)
          .padding(.bottom, 20)
          .accessibilityHidden(!isActive)
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, FloatingPlayerOverlay.scrollClearance, for: .scrollContent)
        .background(ScrollPositionMemory(active: isActive))
      }
    }
    .padding(.top, 24)
    .toolbar {
      if isActive {
        ToolbarItem(placement: .primaryAction) {
          Button {
            model.importLocal()
          } label: {
            MusicToolbarLabel(symbol: "square.and.arrow.down", title: L10n.text("本地导入"))
          }
          .buttonStyle(.plain)
          .disabled(model.sourceBusy)
        }
      }
    }
  }

  private func activeHeroCard(_ source: SourceRecord) -> some View {
    LunarHeroCard(cornerRadius: 22, padding: 20, isLive: true) {
      VStack(alignment: .leading, spacing: 14) {
        HStack(alignment: .center, spacing: 10) {
          HStack(spacing: 6) {
            Circle()
              .fill(LunarColors.mintGreen)
              .frame(width: 7, height: 7)
            Text(L10n.text("正在使用"))
              .font(LunarTypography.eyebrow())
              .foregroundStyle(.white)
          }
          .padding(.horizontal, 10)
          .frame(height: 24)
          .background(Color.white.opacity(0.16), in: Capsule())

          if !source.version.isEmpty {
            Text(source.version)
              .font(LunarTypography.versionBadge())
              .foregroundStyle(.white)
              .padding(.horizontal, 9)
              .padding(.vertical, 3)
              .background(LunarColors.coralRed, in: Capsule())
          }

          Spacer(minLength: 0)

          Button(L10n.text("停用")) { model.disableSource() }
            .buttonStyle(LunarPillButtonStyle(role: .frosted, height: 28, horizontalPadding: 13, fontSize: 12))
            .disabled(model.sourceBusy)

          Menu {
            if source.origin != nil {
              Button(L10n.text("检查并更新")) { Task { await model.updateSource(source) } }
            }
            Button(L10n.text("移除"), role: .destructive) { model.deleteSource(source) }
          } label: {
            Image(systemName: "ellipsis")
              .font(.system(size: 13, weight: .bold))
              .foregroundStyle(.white)
              .frame(width: 28, height: 28)
              .background(Color.white.opacity(0.16), in: Circle())
          }
          .menuStyle(.borderlessButton)
          .menuIndicator(.hidden)
          .fixedSize()
          .tint(.white)
          .disabled(model.sourceBusy)
        }

        VStack(alignment: .leading, spacing: 4) {
          Text(source.name)
            .font(LunarTypography.heroTitle(21))
            .foregroundStyle(.white)
          Text(source.author.isEmpty ? L10n.text("作者未注明") : source.author)
            .font(LunarTypography.subtitle(12))
            .foregroundStyle(.white.opacity(0.74))
        }

        if !source.description.isEmpty {
          Text(source.description)
            .font(LunarTypography.subtitle(12))
            .foregroundStyle(.white.opacity(0.84))
            .textSelection(.enabled)
        }

        // Capabilities badges
        let supported = MusicPlatform.allCases.compactMap { platform -> (MusicPlatform, [String])? in
          guard let capability = model.capabilities[platform.rawValue],
            capability.actions.contains("musicUrl")
          else { return nil }
          return (platform, capability.qualitys)
        }
        if !supported.isEmpty {
          VStack(alignment: .leading, spacing: 6) {
            ForEach(supported, id: \.0.id) { platform, qualities in
              HStack(spacing: 8) {
                Text(platform.name)
                  .font(.system(size: 11, weight: .bold, design: .rounded))
                  .foregroundStyle(LunarColors.mauveDeep)
                  .padding(.horizontal, 8)
                  .padding(.vertical, 3)
                  .background(LunarColors.lunarYellow, in: Capsule())
                Text(qualities.joined(separator: " / "))
                  .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                  .foregroundStyle(.white.opacity(0.86))
              }
            }
          }
        }

        HStack {
          Label(
            source.origin == nil ? L10n.text("本地导入") : L10n.text("在线导入 · 手动更新"),
            systemImage: source.origin == nil ? "doc" : "link"
          )
          .font(LunarTypography.subtitle(11))
          .foregroundStyle(.white.opacity(0.68))
          Spacer()
        }
      }
    }
  }

  private func inactiveSourceRow(_ source: SourceRecord) -> some View {
    let palette = LunarPalette.of(colorScheme)
    return VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .center, spacing: 12) {
        Image(systemName: "waveform.path")
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(palette.textSecondary)
          .frame(width: 34, height: 34)
          .background(palette.pillBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        VStack(alignment: .leading, spacing: 3) {
          HStack(spacing: 7) {
            Text(source.name)
              .font(LunarTypography.body(13.5, weight: .bold))
              .foregroundStyle(palette.textPrimary)
            if !source.version.isEmpty {
              Text(source.version)
                .font(LunarTypography.versionBadge())
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(palette.pillBackground, in: Capsule())
            }
          }
          Text(
            [
              source.author.isEmpty ? L10n.text("作者未注明") : source.author,
              source.origin == nil ? L10n.text("本地导入") : L10n.text("在线导入"),
            ].joined(separator: " · ")
          )
          .font(LunarTypography.subtitle(11.5))
          .foregroundStyle(palette.textSecondary)
        }

        Spacer(minLength: 0)

        Button(L10n.text("启用")) { Task { await model.activate(source) } }
          .buttonStyle(LunarPillButtonStyle(role: .gold, height: 28, horizontalPadding: 14, fontSize: 12))
          .disabled(model.sourceBusy)

        Menu {
          if source.origin != nil {
            Button(L10n.text("检查并更新")) { Task { await model.updateSource(source) } }
          }
          Button(L10n.text("移除"), role: .destructive) { model.deleteSource(source) }
        } label: {
          Image(systemName: "ellipsis")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(palette.textSecondary)
            .frame(width: 28, height: 28)
            .background(palette.pillBackground, in: Circle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(model.sourceBusy)
      }

      if !source.description.isEmpty {
        Text(source.description)
          .font(LunarTypography.subtitle(11.5))
          .foregroundStyle(palette.textSecondary)
          .textSelection(.enabled)
          .padding(.leading, 46)
      }
    }
    .padding(12)
    .background(palette.insetFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
  }
}
