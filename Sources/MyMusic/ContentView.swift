import MusicCore
import SwiftUI

struct ContentView: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentObject var model: AppModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var navigation = BrowserNavigationHistory()
  private var section: String? {
    get { navigation.current.section }
    nonmutating set { if let newValue { navigation.visit(MusicLocation(section: newValue)) } }
  }
  @State private var columnVisibility: NavigationSplitViewVisibility = .all
  @State private var showNewList = false
  @State private var listName = ""
  @State private var searchFocusRequest = 0
  @State private var backdrop = SidebarBackdropState()
  @State private var toolbarSource = NavigationToolbarSource()

  var body: some View {
    browser
      .background(
        PlaybackKeyboardShortcuts(expanded: model.showNowPlaying, toggle: model.togglePlayback)
      )
      .allowsHitTesting(!model.showNowPlaying)
      .accessibilityHidden(model.showNowPlaying)
      .overlay {
        // Keep both artwork anchors alive so reversing the animation uses the actual
        // mini-player position, including sidebar, queue and window-size changes.
        NowPlayingView()
          .opacity(model.showNowPlaying ? 1 : 0)
          .allowsHitTesting(model.showNowPlaying)
          .accessibilityHidden(!model.showNowPlaying)
          .ignoresSafeArea()
          .animation(.easeInOut(duration: reduceMotion ? 0.15 : 0.32), value: model.showNowPlaying)
      }
      .overlayPreferenceValue(PlayerArtworkAnchors.self) { anchors in
        GeometryReader { geometry in
          if let anchor = anchors[model.showNowPlaying ? .expanded : .mini] {
            let rect = geometry[anchor]
            PlayerArtwork(
              url: model.current?.artwork, size: rect.width,
              radius: model.showNowPlaying ? 16 : 7
            )
            .shadow(
              color: .black.opacity(model.showNowPlaying ? 0.30 : 0.16),
              radius: model.showNowPlaying ? 20 : 6, y: model.showNowPlaying ? 10 : 2
            )
            .scaleEffect(
              model.showNowPlaying && !(model.isPlaying || model.isLoadingAudio) ? 0.90 : 1
            )
            .animation(
              reduceMotion ? nil : .spring(response: 0.46, dampingFraction: 0.86),
              value: model.isPlaying || model.isLoadingAudio
            )
            .position(x: rect.midX, y: rect.midY)
            .animation(
              reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.9),
              value: model.showLyrics
            )
            .animation(
              reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.9),
              value: model.showQueue
            )
            .animation(
              reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.88),
              value: model.showNowPlaying
            )
          }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
      .toolbar(model.showNowPlaying ? .hidden : .visible, for: .windowToolbar)
      .toolbarBackground(.hidden, for: .windowToolbar)
      .ignoresSafeArea(.container, edges: model.showNowPlaying ? .top : [])
  }

  private var browser: some View {
    let palette = LunarPalette.of(colorScheme)
    return NavigationSplitView(columnVisibility: $columnVisibility) {
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          LunarWordmark(size: 16, alignment: .leading)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 12)

        Rectangle()
          .fill(palette.hairline)
          .frame(height: 1)
          .padding(.horizontal, 16)

        List {
          Section {
            sidebarItem(L10n.text("搜索"), icon: "magnifyingglass", id: "search")
            sidebarItem(L10n.text("歌单"), icon: "square.grid.2x2", id: "playlists")
            sidebarItem(L10n.text("排行榜"), icon: "chart.bar.xaxis", id: "charts")
          }
          Section {
            sidebarItem(L10n.text("最近播放"), icon: "clock", id: "history")
            sidebarItem(L10n.text("下载"), icon: "arrow.down.circle", id: "downloads")
          } header: {
            sidebarHeader(L10n.text("资料库"))
          }
          Section {
            ForEach(model.state.playlists) { list in
              sidebarItem(list.name, icon: "music.note.list", id: "list:\(list.id)")
            }
            Button {
              listName = ""
              showNewList = true
            } label: {
              HStack(spacing: 10) {
                Image(systemName: "plus")
                  .font(.system(size: 13, weight: .bold))
                  .foregroundStyle(palette.accentGoldText)
                  .frame(width: 20)
                Text(L10n.text("新建列表"))
                  .font(LunarTypography.body(13.5, weight: .medium))
                  .foregroundStyle(palette.textSecondary)
              }
              .padding(.horizontal, 12)
              .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowInsets(EdgeInsets(top: 1, leading: 6, bottom: 1, trailing: 6))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
          } header: {
            sidebarHeader(L10n.text("我的列表"))
          }
          Section {
            sidebarItem(L10n.text("音乐源"), icon: "waveform.path", id: "sources")
          } header: {
            sidebarHeader(L10n.text("系统"))
          }
        }
        .listStyle(.plain)
        .font(LunarTypography.body(14, weight: .medium))
        .contentMargins(.horizontal, 0, for: .scrollContent)
        .listRowSeparator(.hidden)
        .onMoveCommand { direction in
          let ids =
            ["search", "playlists", "charts", "history", "downloads"]
            + model.state.playlists.map { "list:\($0.id)" } + ["sources"]
          guard let index = ids.firstIndex(of: section ?? "search") else { return }
          if direction == .up { section = ids[max(0, index - 1)] }
          if direction == .down { section = ids[min(ids.count - 1, index + 1)] }
        }
        .scrollContentBackground(.hidden)
        .padding(.top, 6)
        .environment(\.defaultMinListRowHeight, 26)

        Rectangle()
          .fill(palette.hairline)
          .frame(height: 1)
          .padding(.horizontal, 16)

        Button {
          section = "sources"
          model.showNowPlaying = false
        } label: {
          LunarStatusPill(
            dotColor: model.sourceReady ? palette.mint : palette.coral,
            title: model.activeSource?.name ?? L10n.text("导入音乐源"),
            trailingChevron: true
          )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .help(model.sourceReady ? L10n.text("音乐源已启用 · 点击管理") : L10n.text("音乐源未就绪 · 点击查看详情"))
        .accessibilityLabel(model.sourceReady ? L10n.text("管理音乐源") : L10n.text("查看音乐源状态"))
      }
      .frame(minWidth: 200, idealWidth: 200)
      .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 260)
      .background(SidebarWidthAnchor())
      .background {
        SidebarArtworkBackdrop(state: backdrop).ignoresSafeArea(edges: .top)
      }
      .background(SidebarDividerCover(visible: !model.showNowPlaying))
      .toolbar(removing: .sidebarToggle)
    } detail: {
      VStack(spacing: 0) {
        ZStack {
          // Retain each visited catalog and its native scroll views across sidebar navigation.
          ForEach(navigation.visited.filter { $0.catalog != nil }) { location in
            if let kind = location.catalog {
              CatalogView(
                kind: kind, isActive: navigation.current == location && !model.showNowPlaying,
                searchFocusRequest: searchFocusRequest, initialCollection: location.collection,
                navigateCollection: { item in
                  navigation.visit(MusicLocation(section: kind.rawValue, collection: item))
                }
              )
              .modifier(
                RetainedPage(active: navigation.current == location, covered: model.showNowPlaying))
            }
          }
          ForEach(
            navigation.visited.filter { $0.catalog == nil && libraryPages.contains($0.section) }
          ) { location in
            libraryPage(location.section)
              .modifier(
                RetainedPage(active: navigation.current == location, covered: model.showNowPlaying))
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      }
      .coordinateSpace(name: "musicDetail")
      .background {
        LunarHorizonBackdrop().ignoresSafeArea()
      }
      .overlay(alignment: .top) {
        // Scope toolbar blur to this column; a window-wide material would also
        // paint over the sidebar's continuous background behind the controls.
        NavigationToolbarBackdrop(source: toolbarSource)
      }
      .environment(\.navigationToolbarSource, toolbarSource)
      .modifier(FloatingPlayerOverlay())
    }
    .background(WindowChrome())
    .modifier(HideWindowToolbarTitle())
    .onChange(of: navigation.current) { _, _ in model.showNowPlaying = false }
    .onChange(of: model.state.playlists.map(\.id)) { _, _ in
      navigation.removeMissingLists(valid: Set(libraryPages))
    }
    .onReceive(NotificationCenter.default.publisher(for: .focusMusicSearch)) { _ in
      model.showNowPlaying = false
      section = "search"
      searchFocusRequest += 1
    }
    .onPreferenceChange(SidebarArtworkPreference.self) {
      if !model.showNowPlaying { backdrop.submit($0) }
    }
    .toolbar {
      if !model.showNowPlaying {
        ToolbarItem(placement: .navigation) {
          Button {
            columnVisibility = columnVisibility == .detailOnly ? .all : .detailOnly
          } label: {
            Image(systemName: "sidebar.left")
              .foregroundStyle(palette.textSecondary)
          }
          .help(columnVisibility == .detailOnly ? L10n.text("显示侧栏") : L10n.text("隐藏侧栏"))
          .accessibilityLabel(columnVisibility == .detailOnly ? L10n.text("显示侧栏") : L10n.text("隐藏侧栏"))
          .keyboardShortcut("s", modifiers: [.command, .control])
        }
        ToolbarItem(placement: .navigation) {
          HStack(spacing: 10) {
            Button {
              navigation.back()
            } label: {
              Image(systemName: "chevron.left")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(navigation.canGoBack ? palette.textPrimary : palette.textTertiary)
                .frame(width: 24, height: 28)
            }.disabled(!navigation.canGoBack)
              .help(L10n.text("后退")).accessibilityLabel(L10n.text("后退"))
              .keyboardShortcut("[", modifiers: .command)
            Button {
              navigation.forward()
            } label: {
              Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(navigation.canGoForward ? palette.textPrimary : palette.textTertiary)
                .frame(width: 24, height: 28)
            }.disabled(!navigation.canGoForward)
              .help(L10n.text("前进")).accessibilityLabel(L10n.text("前进"))
              .keyboardShortcut("]", modifiers: .command)
            Text(pageTitle)
              .lineLimit(1)
              .truncationMode(.tail)
              .frame(maxWidth: 240, alignment: .leading)
              .font(LunarTypography.body(13.5, weight: .bold))
              .foregroundStyle(palette.textPrimary)
          }
          .padding(.trailing, 8)
          .fixedSize()
        }
      }
      if #available(macOS 26, *) {
        ToolbarSpacer(.flexible, placement: .primaryAction)
      } else {
        ToolbarItem(placement: .automatic) { Spacer() }
      }
    }
    .inspector(
      isPresented: Binding(
        get: { model.queueInspectorIsPresented }, set: { model.queueInspectorIsPresented = $0 })
    ) {
      QueueView(inPlayer: false)
        .allowsHitTesting(!model.showNowPlaying)
        .accessibilityHidden(model.showNowPlaying)
        .inspectorColumnWidth(min: 240, ideal: QueueWidthPreference.width(), max: 360)
        .background(QueueWidthMemory(active: model.showQueue && !model.showNowPlaying))
        .background(SidebarDividerCover(visible: !model.showNowPlaying, edge: .leading))
    }
    .alert(
      L10n.text("余音"),
      isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })
    ) {
      Button(L10n.text("好"), role: .cancel) { model.message = nil }
    } message: {
      Text(model.message ?? "")
    }
    .alert(L10n.text("新建列表"), isPresented: $showNewList) {
      TextField(L10n.text("列表名称"), text: $listName)
      Button(L10n.text("取消"), role: .cancel) {}
      Button(L10n.text("创建")) {
        let id = model.createPlaylist(listName)
        section = "list:\(id)"
      }
    }
  }

  private func sidebarHeader(_ title: String) -> some View {
    LunarEyebrow(text: title)
      .padding(.leading, 12)
      .padding(.top, 8)
      .padding(.bottom, 2)
  }

  private func sidebarItem(_ title: String, icon: String, id: String) -> some View {
    let palette = LunarPalette.of(colorScheme)
    let selected = section == id
    return Button {
      section = id
    } label: {
      Label(title, systemImage: icon)
        .labelStyle(SidebarLabelStyle(selected: selected))
        .font(LunarTypography.body(14, weight: selected ? .bold : .medium))
        .foregroundStyle(selected ? palette.textPrimary : palette.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(
          selected ? palette.pillBackground : .clear,
          in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .listRowInsets(EdgeInsets(top: 1, leading: 6, bottom: 1, trailing: 6))
    .listRowBackground(Color.clear)
    .listRowSeparator(.hidden)
  }

  private var libraryPages: [String] {
    ["sources", "downloads", "history"] + model.state.playlists.map { "list:\($0.id)" }
  }

  private var pageTitle: String {
    if let activeCatalog { return activeCatalog.title }
    switch section {
    case "sources": return L10n.text("音乐源")
    case "downloads": return L10n.text("下载")
    case "history": return L10n.text("最近播放")
    default:
      return model.state.playlists.first { "list:\($0.id)" == section }?.name ?? L10n.text("我的列表")
    }
  }

  @ViewBuilder private func libraryPage(_ page: String) -> some View {
    switch page {
    case "sources": SourcesView()
    case "downloads": DownloadsView()
    case "history": TrackLibraryView(tracks: model.state.history)
    default:
      if let list = model.state.playlists.first(where: { "list:\($0.id)" == page }) {
        PlaylistView(id: list.id)
      }
    }
  }

  private var activeCatalog: CatalogView.Kind? {
    switch section {
    case nil, "search": return .search
    case "playlists": return .playlists
    case "charts": return .charts
    default: return nil
    }
  }
}

struct Artwork: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  let url: String?
  var size: CGFloat = 48
  var radius: CGFloat = 10

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    AsyncImage(url: URL(string: url ?? "")) { image in
      image.resizable().scaledToFill()
    } placeholder: {
      ZStack {
        LinearGradient(
          colors: palette.isDark
            ? [LunarColors.rouge.opacity(0.45), LunarColors.mauveDeep.opacity(0.85)]
            : [LunarColors.mauve.opacity(0.14), LunarColors.lunarYellow.opacity(0.24)],
          startPoint: .topLeading,
          endPoint: .bottomTrailing)
        Image(systemName: "music.note")
          .font(.system(size: size * 0.32, weight: .semibold, design: .rounded))
          .foregroundStyle(palette.accentGoldText.opacity(0.85))
      }
    }
    .frame(width: size, height: size)
    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    .accessibilityHidden(true)
  }
}

struct PageTitle: View {
  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  let title: String
  let subtitle: String
  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    VStack(alignment: .leading, spacing: 3) {
      Text(title)
        .font(LunarTypography.heroTitle(22))
        .foregroundStyle(palette.textPrimary)
        .lineLimit(2)
      if !subtitle.isEmpty {
        Text(subtitle)
          .font(LunarTypography.subtitle(11.5))
          .foregroundStyle(palette.textSecondary)
          .lineLimit(1)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
