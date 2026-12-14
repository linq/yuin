import AppKit
import MusicCore
import SwiftUI

enum MusicSurface {
  static let navigationMaterial = Material.regular
  static let content = LunarColors.dynamicWindowBackground
  static let sidebar = LunarColors.dynamicSidebarCanvas
  static let toolbar = LunarColors.dynamicWindowBackground
  static let sidebarSelection = LunarColors.dynamicSidebarSelection
}

enum MusicAppearance: String, CaseIterable, Identifiable {
  case system, light, dark
  var id: String { rawValue }
  var name: String {
    switch self {
    case .system: return L10n.text("跟随系统")
    case .light: return L10n.text("亮色")
    case .dark: return L10n.text("深色")
    }
  }
  var colorScheme: ColorScheme? {
    switch self {
    case .system: return nil
    case .light: return .light
    case .dark: return .dark
    }
  }
  func apply() {
    switch self {
    case .system: NSApp.appearance = nil
    case .light: NSApp.appearance = NSAppearance(named: .aqua)
    case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
    }
    // Native windows must inherit the application again after a manual override.
    // One appearance owner keeps SwiftUI, materials and AppKit-painted dividers in sync.
    for window in NSApp.windows { window.appearance = nil }
  }
}

struct HideWindowToolbarTitle: ViewModifier {
  @ViewBuilder func body(content: Content) -> some View {
    if #available(macOS 15, *) {
      content.toolbar(removing: .title)
    } else {
      content
    }
  }
}

/// Draw only behind this column's toolbar, without covering adjacent columns.
struct NavigationToolbarBackdrop: View {
  let source: NavigationToolbarSource
  var body: some View {
    GeometryReader { geometry in
      NavigationToolbarSurface(source: source)
        .frame(height: geometry.safeAreaInsets.top)
        .offset(y: -geometry.safeAreaInsets.top)
    }.allowsHitTesting(false).accessibilityHidden(true)
  }
}

struct SidebarArtworkSample: Equatable, Identifiable {
  let id: String
  let url: String?
  let frame: CGRect
}

struct SidebarArtworkPreference: PreferenceKey {
  static var defaultValue: [SidebarArtworkSample] = []
  static func reduce(value: inout [SidebarArtworkSample], nextValue: () -> [SidebarArtworkSample]) {
    value += nextValue()
  }
}

/// Scroll geometry updates only the backdrop, at a bounded rate; the window root
/// must not observe every moving cover and invalidate its retained pages.
@MainActor final class SidebarBackdropState: ObservableObject {
  @Published private(set) var samples: [SidebarArtworkSample] = []
  private var pending: [SidebarArtworkSample] = []
  private var update: DispatchWorkItem?

  func submit(_ value: [SidebarArtworkSample]) {
    pending = value
    guard update == nil, value != samples else { return }
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.update = nil
      if self.samples != self.pending { self.samples = self.pending }
    }
    update = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
  }
  deinit { update?.cancel() }
}

/// Unified Lunar sidebar backdrop matching the window canvas seamlessly with a subtle horizon accent.
struct SidebarArtworkBackdrop: View {
  @Environment(\.locale) private var locale
  @ObservedObject var state: SidebarBackdropState
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  var body: some View {
    let palette = LunarPalette.of(colorScheme)
    GeometryReader { geometry in
      ZStack {
        palette.canvas
        // Subtle warm Lunar atmospheric glow near the bottom of the sidebar
        if !reduceTransparency {
          LinearGradient(
            colors: [
              .clear,
              palette.isDark
                ? Color.white.opacity(0.03)
                : LunarColors.lunarYellow.opacity(0.10),
            ],
            startPoint: .center, endPoint: .bottom)
        }
      }
      .frame(width: geometry.size.width, height: geometry.size.height)
      .clipped()
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

struct SidebarLabelStyle: LabelStyle {
  @Environment(\.colorScheme) private var colorScheme
  var selected = false

  func makeBody(configuration: Configuration) -> some View {
    let palette = LunarPalette.of(colorScheme)
    HStack(spacing: 10) {
      configuration.icon
        .foregroundStyle(selected ? palette.accentGoldText : palette.textSecondary)
        .font(.system(size: 15, weight: selected ? .bold : .medium))
        .frame(width: 20)
      configuration.title
    }
    .padding(.vertical, 2)
  }
}

/// Keep the native window controls, without a separate title strip or hard rule.
struct WindowChrome: NSViewRepresentable {
  @Environment(\.locale) private var locale
  func makeNSView(context: Context) -> ChromeView { ChromeView() }
  func updateNSView(_ nsView: ChromeView, context: Context) { nsView.scheduleScrollAppearance() }

  final class ChromeView: NSView {
    private var updates: NSObjectProtocol?
    private var scheduled = false
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if let updates { NotificationCenter.default.removeObserver(updates) }
      updates = nil
      guard let window else { return }
      updates = NotificationCenter.default.addObserver(
        forName: NSWindow.didUpdateNotification, object: window, queue: .main
      ) { [weak self] _ in self?.scheduleScrollAppearance() }
      scheduleScrollAppearance()
      window.styleMask.insert(.fullSizeContentView)
      window.titleVisibility = .hidden
      window.titlebarAppearsTransparent = true
      window.backgroundColor = LunarColors.dynamicWindowBackground
      window.titlebarSeparatorStyle = .none
    }
    func scheduleScrollAppearance() {
      guard !scheduled, window != nil else { return }
      scheduled = true
      // Coalesce native view reconstruction, without publishing SwiftUI state or forcing layout.
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
        guard let self else { return }
        self.scheduled = false
        if let root = self.window?.contentView { MusicScroller.applyTree(to: root) }
      }
    }
    deinit { if let updates { NotificationCenter.default.removeObserver(updates) } }
  }
}
