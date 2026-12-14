import AppKit
import MusicCore
import SwiftUI

enum MiniPlayerDrawer: Equatable {
  case none
  case lyrics
  case queue
}

/// Manages the independent floating Lunar Mini Player window (always-on-top optional).
@MainActor final class MiniPlayerController: NSObject, ObservableObject, NSWindowDelegate {
  static let shared = MiniPlayerController()
  static let compactSize = NSSize(width: 356, height: 248)
  static let expandedSize = NSSize(width: 356, height: 460)
  static let alwaysOnTopKey = "miniPlayerAlwaysOnTop"

  @Published var isVisible = false
  @Published var alwaysOnTop: Bool {
    didSet {
      UserDefaults.standard.set(alwaysOnTop, forKey: Self.alwaysOnTopKey)
      applyWindowLevel()
    }
  }
  @Published var drawer: MiniPlayerDrawer = .none {
    didSet {
      guard oldValue != drawer else { return }
      resizeWindow(expanded: drawer != .none, animated: true)
    }
  }

  private(set) var panel: NSPanel?
  private weak var boundModel: AppModel?
  private var openMainWindowAction: (() -> Void)?

  private override init() {
    if UserDefaults.standard.object(forKey: Self.alwaysOnTopKey) == nil {
      alwaysOnTop = true
    } else {
      alwaysOnTop = UserDefaults.standard.bool(forKey: Self.alwaysOnTopKey)
    }
    super.init()
  }

  func configure(openMainWindow: @escaping () -> Void) {
    openMainWindowAction = openMainWindow
  }

  func toggle(model: AppModel) {
    if let panel, panel.isVisible {
      close()
    } else {
      show(model: model)
    }
  }

  func show(model: AppModel, drawer initialDrawer: MiniPlayerDrawer? = nil) {
    if let initialDrawer {
      drawer = initialDrawer
    }
    let window = ensurePanel(model: model)
    applyWindowLevel()
    resizeWindow(expanded: drawer != .none, animated: false)
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    isVisible = true
  }

  func close() {
    panel?.orderOut(nil)
    isVisible = false
  }

  func focusMainWindow() {
    let main = NSApp.windows.first { win in
      win !== panel
        && win.isCanBecomeMainWindow
        && !(win is NSPanel)
        && win.identifier?.rawValue != "com_apple_SwiftUI_Settings_window"
    }
    if let main {
      if main.isMiniaturized { main.deminiaturize(nil) }
      main.makeKeyAndOrderFront(nil)
      NSApp.activate(ignoringOtherApps: true)
    } else {
      openMainWindowAction?()
      NSApp.activate(ignoringOtherApps: true)
    }
  }

  func ensurePanel(model: AppModel) -> NSPanel {
    if let panel {
      if boundModel !== model {
        boundModel = model
        let hosting = NSHostingView(rootView: MiniPlayerRootView(controller: self).environmentObject(model))
        if #available(macOS 13.0, *) { hosting.safeAreaRegions = [] }
        panel.contentView = hosting
      }
      return panel
    }
    boundModel = model

    let size = drawer == .none ? Self.compactSize : Self.expandedSize
    let panel = NSPanel(
      contentRect: NSRect(origin: .zero, size: size),
      styleMask: [.titled, .closable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    panel.identifier = NSUserInterfaceItemIdentifier("MyMusic.miniPlayer")
    panel.titleVisibility = .hidden
    panel.titlebarAppearsTransparent = true
    panel.titlebarSeparatorStyle = .none
    panel.isMovableByWindowBackground = true
    panel.backgroundColor = LunarColors.dynamicWindowBackground
    panel.isFloatingPanel = true
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
    panel.standardWindowButton(.zoomButton)?.isHidden = true
    panel.delegate = self

    let root = MiniPlayerRootView(controller: self).environmentObject(model)
    let hosting = NSHostingView(rootView: root)
    if #available(macOS 13.0, *) {
      hosting.safeAreaRegions = []
    }
    panel.contentView = hosting

    // Place cleanly in the top-right quadrant of the main screen on first appearance
    if let screen = NSScreen.main?.visibleFrame {
      let origin = NSPoint(
        x: screen.maxX - size.width - 28,
        y: screen.maxY - size.height - 28
      )
      panel.setFrameOrigin(origin)
    } else {
      panel.center()
    }

    self.panel = panel
    applyWindowLevel()
    return panel
  }

  private func applyWindowLevel() {
    panel?.level = alwaysOnTop ? .floating : .normal
  }

  private func resizeWindow(expanded: Bool, animated: Bool) {
    guard let panel else { return }
    let targetSize = expanded ? Self.expandedSize : Self.compactSize
    var frame = panel.frame
    let deltaH = targetSize.height - frame.height
    frame.origin.y -= deltaH
    frame.size = targetSize
    panel.setFrame(frame, display: true, animate: animated)
  }

  nonisolated func windowWillClose(_ notification: Notification) {
    Task { @MainActor [weak self] in
      self?.isVisible = false
    }
  }
}

private extension NSWindow {
  var isCanBecomeMainWindow: Bool { canBecomeMain }
}

private struct MiniPlayerRootView: View {
  @ObservedObject var controller: MiniPlayerController
  @AppStorage(MusicLanguage.preferenceKey) private var language: MusicLanguage = .system
  var body: some View {
    MiniPlayerView(controller: controller)
      .environment(\.locale, language.locale)
      .tint(MusicAccent.color)
  }
}
