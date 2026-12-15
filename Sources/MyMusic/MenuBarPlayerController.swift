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

/// Owns the macOS menu bar `NSStatusItem`: left-click toggles seamless Lunar `NSPopover`,
/// right-click opens a full contextual `NSMenu`.
final class MenuBarPlayerController: NSObject, NSPopoverDelegate {
  private var statusItem: NSStatusItem?
  private let popover = NSPopover()
  private weak var model: AppModel?
  private var cancellables = Set<AnyCancellable>()
  private var currentState: YuinStatusIcon.State = .idle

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

    popover.behavior = .transient
    popover.animates = true
    popover.delegate = self

    Task { @MainActor [weak self, weak model] in
      guard let self, let model else { return }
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

      let controller = NSHostingController(rootView: root)
      controller.sizingOptions = []
      controller.preferredContentSize = NSSize(width: 316, height: 282)
      self.popover.contentViewController = controller
      self.popover.contentSize = NSSize(width: 316, height: 282)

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

  func uninstall() {
    closePopover()
    cancellables.removeAll()
    if let statusItem {
      NSStatusBar.system.removeStatusItem(statusItem)
    }
    statusItem = nil
  }

  func closePopover() {
    if popover.isShown {
      popover.performClose(nil)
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
      if popover.isShown {
        popover.performClose(sender)
      } else {
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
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
