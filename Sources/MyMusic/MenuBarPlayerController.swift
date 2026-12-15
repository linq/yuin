import AppKit
import Combine
import MusicCore
import SwiftUI

/// Renders native macOS monochrome `isTemplate = true` status bar icons tied to Yuin's
/// dual sound-wave silhouette across idle, ready/paused, and playing states.
enum YuinStatusIcon {
  enum State: CaseIterable {
    case idle
    case ready
    case playing
  }

  static func image(for state: State) -> NSImage {
    let size = NSSize(width: 20, height: 18)
    let image = NSImage(size: size, flipped: true) { rect in
      NSColor.black.setStroke()
      NSColor.black.setFill()

      let strokeWidth: CGFloat = {
        switch state {
        case .idle: return 1.35
        case .ready: return 1.60
        case .playing: return 1.85
        }
      }()

      // Upper Yuin flowing sound-wave arc (separate path for clean round caps)
      let upper = NSBezierPath()
      upper.lineWidth = strokeWidth
      upper.lineCapStyle = .round
      upper.lineJoinStyle = .round
      upper.move(to: NSPoint(x: 2.4, y: 6.2))
      upper.curve(
        to: NSPoint(x: 10.2, y: 10.1),
        controlPoint1: NSPoint(x: 5.2, y: 5.5),
        controlPoint2: NSPoint(x: 7.4, y: 10.3)
      )
      upper.curve(
        to: NSPoint(x: 17.0, y: 6.6),
        controlPoint1: NSPoint(x: 12.6, y: 9.9),
        controlPoint2: NSPoint(x: 14.5, y: 6.0)
      )
      upper.stroke()

      // Lower resonant echo wave arc (drawn as its own separate path)
      let lower = NSBezierPath()
      lower.lineWidth = max(1.2, strokeWidth - 0.15)
      lower.lineCapStyle = .round
      lower.lineJoinStyle = .round
      lower.move(to: NSPoint(x: 6.2, y: 12.8))
      lower.curve(
        to: NSPoint(x: 11.4, y: 13.7),
        controlPoint1: NSPoint(x: 8.0, y: 14.2),
        controlPoint2: NSPoint(x: 9.8, y: 14.3)
      )
      lower.curve(
        to: NSPoint(x: 16.4, y: 10.8),
        controlPoint1: NSPoint(x: 13.1, y: 13.0),
        controlPoint2: NSPoint(x: 14.6, y: 10.5)
      )
      lower.stroke()

      // Active playback indicator dot (crisp 2.6pt dot at top-right)
      if state == .playing {
        let dotRect = NSRect(x: 15.8, y: 2.2, width: 2.6, height: 2.6)
        NSBezierPath(ovalIn: dotRect).fill()
      }

      return true
    }
    image.isTemplate = true
    return image
  }
}

/// Borderless non-activating panel anchored below the status item (no popover arrow or heavy border).
final class MenuBarFloatingPanel: NSPanel {
  var onCancel: (() -> Void)?
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
  override func cancelOperation(_ sender: Any?) {
    onCancel?()
  }
}

/// Owns the macOS menu bar `NSStatusItem`: left-click toggles a borderless floating
/// native-vibrancy panel, right-click opens a full contextual `NSMenu`.
final class MenuBarPlayerController: NSObject, NSWindowDelegate {
  static let cornerRadius: CGFloat = 16

  private var statusItem: NSStatusItem?
  private(set) var panel: MenuBarFloatingPanel?
  private weak var model: AppModel?
  private var cancellables = Set<AnyCancellable>()
  private var currentState: YuinStatusIcon.State = .idle
  private var globalMouseMonitor: Any?
  private var localMouseMonitor: Any?
  private var lastResignDismissAt: TimeInterval = 0

  func install(model: AppModel) {
    guard statusItem == nil else { return }
    self.model = model

    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let button = item.button {
      button.image = YuinStatusIcon.image(for: .idle)
      button.imagePosition = .imageOnly
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
      button.target = self
      button.action = #selector(handleStatusClick(_:))
      button.setAccessibilityLabel(L10n.text("余音"))
    }
    statusItem = item

    Task { @MainActor [weak self, weak model] in
      guard let self, let model else { return }
      _ = self.ensurePanel(model: model)
      self.refreshStatusAppearance(model: model)
      model.objectWillChange
        .receive(on: DispatchQueue.main)
        .sink { [weak self, weak model] _ in
          guard let self, let model else { return }
          // Defer one tick so published properties have finished mutating
          DispatchQueue.main.async { [weak self, weak model] in
            guard let self, let model else { return }
            self.refreshStatusAppearance(model: model)
          }
        }
        .store(in: &self.cancellables)
    }
  }

  @MainActor func ensurePanel(model: AppModel) -> MenuBarFloatingPanel {
    if let panel { return panel }

    let size = MenuBarPlayerView.panelSize
    let panel = MenuBarFloatingPanel(
      contentRect: NSRect(origin: .zero, size: size),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    panel.isFloatingPanel = true
    panel.level = .statusBar
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.isMovable = false
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.delegate = self
    panel.onCancel = { [weak self] in self?.closePopover() }

    let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
    effect.material = .underWindowBackground
    effect.blendingMode = .behindWindow
    effect.state = .active
    effect.maskImage = Self.continuousMaskImage(size: size, radius: Self.cornerRadius)
    effect.autoresizingMask = [.width, .height]

    let root = MenuBarPlayerRootView(
      onOpenMini: { [weak self] drawer in
        self?.closePopover()
        MiniPlayerController.shared.show(model: model, drawer: drawer)
      },
      onOpenMain: { [weak self] in
        self?.closePopover()
        MiniPlayerController.shared.focusMainWindow()
      },
      onQuit: {
        NSApp.terminate(nil)
      }
    ).environmentObject(model)

    let hosting = NSHostingView(rootView: root)
    hosting.sizingOptions = []
    hosting.safeAreaRegions = []
    hosting.translatesAutoresizingMaskIntoConstraints = true
    hosting.frame = effect.bounds
    hosting.autoresizingMask = [.width, .height]
    effect.addSubview(hosting)

    panel.contentView = effect
    panel.invalidateShadow()
    self.panel = panel
    return panel
  }

  /// Renders an exact continuous-curve rounded rect mask matching SwiftUI's `RoundedRectangle(..., style: .continuous)`
  /// so `NSVisualEffectView` avoids circular/continuous corner mismatches and popover glass rim artifacts.
  @MainActor private static func continuousMaskImage(size: NSSize, radius: CGFloat) -> NSImage {
    let renderer = ImageRenderer(
      content: RoundedRectangle(cornerRadius: radius, style: .continuous)
        .fill(Color.black)
        .frame(width: size.width, height: size.height)
    )
    renderer.scale = max(2.0, NSScreen.main?.backingScaleFactor ?? 2.0)
    if let cgImage = renderer.cgImage {
      return NSImage(cgImage: cgImage, size: size)
    }
    return NSImage(size: size, flipped: false) { _ in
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

  func uninstall() {
    closePopover()
    cancellables.removeAll()
    panel?.delegate = nil
    panel?.close()
    panel = nil
    if let statusItem {
      NSStatusBar.system.removeStatusItem(statusItem)
    }
    statusItem = nil
  }

  func closePopover() {
    removeDismissMonitors()
    if let panel, panel.isVisible {
      panel.orderOut(nil)
    }
  }

  func windowDidResignKey(_ notification: Notification) {
    guard let panel, notification.object as AnyObject? === panel, panel.isVisible else { return }
    lastResignDismissAt = ProcessInfo.processInfo.systemUptime
    closePopover()
  }

  @MainActor private func showPanel(relativeTo button: NSStatusBarButton) {
    guard let model else { return }
    let panel = ensurePanel(model: model)
    positionPanel(panel, relativeTo: button)
    panel.orderFrontRegardless()
    panel.makeKey()
    installDismissMonitors()
  }

  private func positionPanel(_ panel: NSPanel, relativeTo button: NSStatusBarButton) {
    guard let buttonWindow = button.window else { return }
    let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
    let size = MenuBarPlayerView.panelSize
    let screenFrame = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame
    var x = round(buttonRect.midX - size.width / 2)
    if let screenFrame {
      x = min(max(x, screenFrame.minX + 8), screenFrame.maxX - size.width - 8)
    }
    let y = round(buttonRect.minY - size.height - 6)
    panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
  }

  private func installDismissMonitors() {
    removeDismissMonitors()
    globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown]
    ) { [weak self] _ in
      guard let self, let panel = self.panel, panel.isVisible else { return }
      let location = NSEvent.mouseLocation
      if !panel.frame.contains(location) {
        self.closePopover()
      }
    }
    localMouseMonitor = NSEvent.addLocalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown]
    ) { [weak self] event in
      guard let self, let panel = self.panel, panel.isVisible else { return event }
      let isInPanel = event.window === panel
      let isInStatusButton = event.window === self.statusItem?.button?.window
      if !isInPanel && !isInStatusButton {
        self.closePopover()
      }
      return event
    }
  }

  private func removeDismissMonitors() {
    if let globalMouseMonitor {
      NSEvent.removeMonitor(globalMouseMonitor)
      self.globalMouseMonitor = nil
    }
    if let localMouseMonitor {
      NSEvent.removeMonitor(localMouseMonitor)
      self.localMouseMonitor = nil
    }
  }

  @MainActor private func refreshStatusAppearance(model: AppModel) {
    let next: YuinStatusIcon.State
    if model.isPlaying {
      next = .playing
    } else if model.current != nil {
      next = .ready
    } else {
      next = .idle
    }

    if next != currentState || statusItem?.button?.image == nil {
      currentState = next
      statusItem?.button?.image = YuinStatusIcon.image(for: next)
    }

    if let track = model.current {
      let stateText = model.isPlaying ? L10n.text("正在播放") : L10n.text("已暂停")
      statusItem?.button?.toolTip = "\(L10n.text("余音")) · \(stateText) — \(track.title) (\(track.artist))"
    } else {
      statusItem?.button?.toolTip = L10n.text("余音")
    }
  }

  @objc private func handleStatusClick(_ sender: AnyObject?) {
    guard let button = statusItem?.button else { return }
    let event = NSApp.currentEvent
    let isRightClick =
      event?.type == .rightMouseUp
      || (event?.modifierFlags.contains(.control) == true)

    if isRightClick {
      closePopover()
      Task { @MainActor [weak self] in
        guard let self else { return }
        let menu = self.buildContextMenu()
        menu.popUp(
          positioning: nil,
          at: NSPoint(x: 0, y: button.bounds.maxY + 4),
          in: button)
      }
    } else {
      if panel?.isVisible == true {
        closePopover()
      } else if ProcessInfo.processInfo.systemUptime - lastResignDismissAt < 0.18 {
        // Avoid immediately reopening when the status-bar click itself triggered resignKey.
        return
      } else {
        Task { @MainActor [weak self] in
          self?.showPanel(relativeTo: button)
        }
      }
    }
  }

  @MainActor private func buildContextMenu() -> NSMenu {
    let menu = NSMenu()
    if let model, let track = model.current {
      let header = NSMenuItem(title: "\(track.title) — \(track.artist)", action: nil, keyEquivalent: "")
      header.isEnabled = false
      menu.addItem(header)
      menu.addItem(.separator())

      let playItem = NSMenuItem(
        title: model.isPlaying ? L10n.text("暂停") : L10n.text("播放"),
        action: #selector(menuTogglePlayback),
        keyEquivalent: "")
      playItem.target = self
      menu.addItem(playItem)

      let nextItem = NSMenuItem(
        title: L10n.text("下一首"),
        action: #selector(menuNext),
        keyEquivalent: "")
      nextItem.target = self
      menu.addItem(nextItem)

      let prevItem = NSMenuItem(
        title: L10n.text("上一首"),
        action: #selector(menuPrevious),
        keyEquivalent: "")
      prevItem.target = self
      menu.addItem(prevItem)

      menu.addItem(.separator())
    }

    let miniItem = NSMenuItem(
      title: MiniPlayerController.shared.isVisible ? L10n.text("隐藏迷你播放器") : L10n.text("迷你播放器"),
      action: #selector(menuToggleMini),
      keyEquivalent: "")
    miniItem.target = self
    menu.addItem(miniItem)

    let mainItem = NSMenuItem(
      title: L10n.text("回到主窗口"),
      action: #selector(menuOpenMain),
      keyEquivalent: "")
    mainItem.target = self
    menu.addItem(mainItem)

    menu.addItem(.separator())

    let quitItem = NSMenuItem(
      title: L10n.text("退出余音"),
      action: #selector(menuQuit),
      keyEquivalent: "q")
    quitItem.target = self
    menu.addItem(quitItem)

    return menu
  }

  @objc private func menuTogglePlayback() {
    Task { @MainActor [weak self] in self?.model?.togglePlayback() }
  }
  @objc private func menuNext() {
    Task { @MainActor [weak self] in self?.model?.next() }
  }
  @objc private func menuPrevious() {
    Task { @MainActor [weak self] in self?.model?.next(backward: true) }
  }
  @objc private func menuToggleMini() {
    Task { @MainActor [weak self] in
      guard let model = self?.model else { return }
      MiniPlayerController.shared.toggle(model: model)
    }
  }
  @objc private func menuOpenMain() {
    Task { @MainActor in MiniPlayerController.shared.focusMainWindow() }
  }
  @objc private func menuQuit() {
    DispatchQueue.main.async { NSApp.terminate(nil) }
  }
}

private struct MenuBarPlayerRootView: View {
  @AppStorage(MusicLanguage.preferenceKey) private var language: MusicLanguage = .system
  let onOpenMini: (MiniPlayerDrawer?) -> Void
  let onOpenMain: () -> Void
  let onQuit: () -> Void

  var body: some View {
    MenuBarPlayerView(
      onOpenMini: onOpenMini,
      onOpenMain: onOpenMain,
      onQuit: onQuit
    )
    .environment(\.locale, language.locale)
    .tint(MusicAccent.color)
  }
}
