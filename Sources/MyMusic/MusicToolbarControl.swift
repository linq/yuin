import MusicCore
import SwiftUI

/// Shared borderless Lunar pill target for toolbar actions and menus in every music table.
struct MusicToolbarLabel: View {
  @Environment(\.colorScheme) private var colorScheme
  let symbol: String
  var title: String? = nil
  var disclosure = false
  var onHero = false

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    HStack(spacing: 6) {
      Image(systemName: symbol)
        .font(.system(size: 12.5, weight: .semibold))
      if let title {
        Text(title)
          .font(LunarTypography.body(12.5, weight: .semibold))
          .lineLimit(1)
      }
      if disclosure {
        Image(systemName: "chevron.down")
          .font(.system(size: 9, weight: .bold))
          .foregroundStyle(onHero ? Color.white.opacity(0.75) : palette.textTertiary)
      }
    }
    .foregroundStyle(onHero ? Color.white : palette.textPrimary)
    .padding(.horizontal, title == nil ? 0 : 12)
    .frame(minWidth: 34, minHeight: 34)
    .background(onHero ? Color.white.opacity(0.16) : palette.pillBackground, in: Capsule())
    .contentShape(Capsule())
  }
}

enum TrackSearchContext {
  case playlist, chart, history, list, results
  var placeholder: String {
    switch self {
    case .playlist: return L10n.text("在歌单中查找")
    case .chart: return L10n.text("在排行榜中查找")
    case .history: return L10n.text("在最近播放中查找")
    case .list: return L10n.text("在列表中查找")
    case .results: return L10n.text("在搜索结果中查找")
    }
  }
}
