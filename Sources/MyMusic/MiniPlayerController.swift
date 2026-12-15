import AppKit
import MusicCore
import SwiftUI

enum MiniPlayerDrawer: Equatable {
  case none
  case lyrics
  case queue
}

/// Borderless floating panel for the minimal Mini Player (always draggable, no titlebar chrome).
final class MiniPlayerFloatingPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}

/// Manages the independent floating translucent Mini Player window (always-on-top optional).
@MainActor final class MiniPlayerController: NSObject, ObservableObject, NSWindowDelegate {
  static let shared = MiniPlayerController()
  static let compactSize = NSSize(width: 316, height: 148)
  static let expandedSize = NSSize(width: 316, height: 380)
  static let cornerRadius: CGFloat = 18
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
      guard oldValue != drawer, !suppressDrawerResize else { return }
      let expanded = drawer != .none
      // Defer outside SwiftUI's observation pass and avoid blocking setFrame(animate: true).
      DispatchQueue.main.async { [weak self] in
        self?.resizeWindow(expanded: expanded, animated: true)
      }
    }
  }

  private(set) var panel: NSPanel?
  private weak var boundModel: AppModel?
  private var openMainWindowAction: (() -> Void)?
  private var suppressDrawerResize = false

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
    if let initialDrawer, drawer != initialDrawer {
      suppressDrawerResize = true
      drawer = initialDrawer
      suppressDrawerResize = false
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
    let size = drawer == .none ? Self.compactSize : Self.expandedSize
    if let panel {
      if boundModel !== model {
        boundModel = model
        panel.contentView = makeHostedContentView(model: model, size: panel.contentLayoutRect.size)
        panel.invalidateShadow()
      }
      return panel
    }
    boundModel = model

    let panel = MiniPlayerFloatingPanel(
      contentRect: NSRect(origin: .zero, size: size),
      styleMask: [.borderless],
      backing: .buffered,
      defer: false
    )
    panel.identifier = NSUserInterfaceItemIdentifier("MyMusic.miniPlayer")
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.isMovableByWindowBackground = true
    panel.isFloatingPanel = true
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.contentMinSize = size
    panel.contentMaxSize = size
    panel.delegate = self

    panel.contentView = makeHostedContentView(model: model, size: size)
    panel.invalidateShadow()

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

  /// Wrap NSHostingView inside an `NSVisualEffectView` with `sizingOptions = []` so SwiftUI
  /// never recomputes window size extrema inside AppKit's `updateConstraintsIfNeeded` pass
  /// (which can trigger re-entrant `_postWindowNeedsUpdateConstraints` crashes on HiDPI displays).
  private func makeHostedContentView(model: AppModel, size: NSSize) -> NSVisualEffectView {
    let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
    effect.material = .underWindowBackground
    effect.blendingMode = .behindWindow
    effect.state = .active
    effect.maskImage = Self.stretchableContinuousMask(radius: Self.cornerRadius)
    effect.autoresizingMask = [.width, .height]

    let root = MiniPlayerRootView(controller: self).environmentObject(model)
    let hosting = NSHostingView(rootView: root)
    hosting.sizingOptions = []
    hosting.safeAreaRegions = []
    hosting.translatesAutoresizingMaskIntoConstraints = true
    hosting.frame = effect.bounds
    hosting.autoresizingMask = [.width, .height]

    effect.addSubview(hosting)
    return effect
  }

  /// 9-slice continuous squircle mask whose cap insets cover the full superellipse corner curve
  /// (~1.55× radius) so animated expand/collapse keeps identical continuous corners at every frame.
  private static func stretchableContinuousMask(radius: CGFloat) -> NSImage {
    let cap = ceil(radius * 1.55)
    let side = cap * 2 + 4
    let size = NSSize(width: side, height: side)
    let renderer = ImageRenderer(
      content: RoundedRectangle(cornerRadius: radius, style: .continuous)
        .fill(Color.black)
        .frame(width: side, height: side)
    )
    renderer.scale = max(2.0, NSScreen.main?.backingScaleFactor ?? 2.0)
    let image: NSImage
    if let cgImage = renderer.cgImage {
      image = NSImage(cgImage: cgImage, size: size)
    } else {
      image = NSImage(size: size, flipped: false) { _ in
        guard let context = NSGraphicsContext.current?.cgContext else { return false }
        let layer = CALayer()
        layer.frame = CGRect(origin: .zero, size: size)
        layer.backgroundColor = NSColor.black.cgColor
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.render(in: context)
        return true
      }
    }
    image.capInsets = NSEdgeInsets(top: cap, left: cap, bottom: cap, right: cap)
    image.resizingMode = .stretch
    return image
  }

  private func applyWindowLevel() {
    panel?.level = alwaysOnTop ? .floating : .normal
  }

  func resizeWindow(expanded: Bool, animated: Bool) {
    guard let panel else { return }
    let targetSize = expanded ? Self.expandedSize : Self.compactSize
    guard abs(panel.frame.size.width - targetSize.width) > 0.5
      || abs(panel.frame.size.height - targetSize.height) > 0.5
    else { return }
    var frame = panel.frame
    let deltaH = targetSize.height - frame.height
    frame.origin.y -= deltaH
    frame.size = targetSize
    panel.contentMinSize = targetSize
    panel.contentMaxSize = targetSize
    if animated {
      NSAnimationContext.runAnimationGroup { context in
        context.duration = 0.22
        context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        panel.animator().setFrame(frame, display: true)
      } completionHandler: { [weak panel] in
        Task { @MainActor in panel?.invalidateShadow() }
      }
    } else {
      panel.setFrame(frame, display: true, animate: false)
      panel.invalidateShadow()
    }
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
