import AppKit
import MusicCore
import SwiftUI
import XCTest

@testable import MyMusic

@MainActor final class MiniPlayerTests: XCTestCase {
  func testStatusIconIsMonochromeTemplateWithDistinctStates() throws {
    _ = NSApplication.shared
    var nonTransparentPixels: [YuinStatusIcon.State: Int] = [:]
    for state in YuinStatusIcon.State.allCases {
      let image = YuinStatusIcon.image(for: state)
      XCTAssertTrue(image.isTemplate, "Status bar icon must be a native monochrome template image")
      XCTAssertEqual(image.size.width, 20, accuracy: 0.5)
      XCTAssertEqual(image.size.height, 18, accuracy: 0.5)

      let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 40, pixelsHigh: 36, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
      image.draw(in: NSRect(x: 0, y: 0, width: 40, height: 36))
      NSGraphicsContext.restoreGraphicsState()

      // Corners must stay transparent (no square background tile)
      let corner = try XCTUnwrap(bitmap.colorAt(x: 1, y: 1))
      XCTAssertLessThan(corner.alphaComponent, 0.05, "Status bar icon must have transparent corners")

      var inkCount = 0
      for y in 0..<36 {
        for x in 0..<40 {
          if let pixel = bitmap.colorAt(x: x, y: y), pixel.alphaComponent > 0.2 {
            inkCount += 1
          }
        }
      }
      XCTAssertGreaterThan(inkCount, 20, "Status bar icon must draw visible glyph strokes")
      nonTransparentPixels[state] = inkCount
    }

    XCTAssertLessThan(
      try XCTUnwrap(nonTransparentPixels[.idle]),
      try XCTUnwrap(nonTransparentPixels[.playing]),
      "Playing state should have bolder strokes and active indicator dot than idle")
  }

  func testMiniPlayerWindowShellAndAlwaysOnTopToggle() throws {
    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)

    let controller = MiniPlayerController.shared
    let savedPin = controller.alwaysOnTop
    defer {
      controller.alwaysOnTop = savedPin
      controller.drawer = .none
      controller.close()
    }

    let panel = controller.ensurePanel(model: model)
    XCTAssertTrue(panel.styleMask.contains(.borderless))
    XCTAssertFalse(panel.isOpaque)
    XCTAssertEqual(panel.backgroundColor, .clear)
    XCTAssertTrue(panel.hasShadow)
    XCTAssertTrue(panel.isMovableByWindowBackground)

    // Verify NSHostingView is decoupled from direct window sizing extrema to prevent
    // re-entrant `_postWindowNeedsUpdateConstraints` crashes during display cycles.
    let effect = try XCTUnwrap(panel.contentView as? NSVisualEffectView)
    XCTAssertEqual(effect.material, .underWindowBackground)
    XCTAssertEqual(effect.blendingMode, .behindWindow)
    let mask = try XCTUnwrap(effect.maskImage)
    XCTAssertEqual(mask.resizingMode, .stretch)
    let hosting = try XCTUnwrap(effect.subviews.first { $0.className.contains("NSHostingView") })
    XCTAssertTrue(hosting.translatesAutoresizingMaskIntoConstraints)

    controller.alwaysOnTop = true
    XCTAssertEqual(panel.level, .floating)
    controller.alwaysOnTop = false
    XCTAssertEqual(panel.level, .normal)

    controller.drawer = .none
    controller.resizeWindow(expanded: false, animated: false)
    panel.updateConstraintsIfNeeded()
    panel.layoutIfNeeded()
    XCTAssertEqual(panel.frame.size.height, MiniPlayerController.compactSize.height, accuracy: 2)

    controller.drawer = .queue
    controller.resizeWindow(expanded: true, animated: false)
    panel.updateConstraintsIfNeeded()
    panel.layoutIfNeeded()
    XCTAssertEqual(panel.frame.size.height, MiniPlayerController.expandedSize.height, accuracy: 2)

    controller.drawer = .lyrics
    panel.updateConstraintsIfNeeded()
    panel.layoutIfNeeded()
    XCTAssertEqual(panel.frame.size.height, MiniPlayerController.expandedSize.height, accuracy: 2)
  }

  func testMenuBarFloatingPanelUsesBorderlessNativeVibrancyShell() throws {
    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)

    let controller = MenuBarPlayerController()
    defer { controller.uninstall() }

    let panel = controller.ensurePanel(model: model)
    XCTAssertTrue(panel.styleMask.contains(.borderless))
    XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
    XCTAssertFalse(panel.isOpaque)
    XCTAssertEqual(panel.backgroundColor, .clear)
    XCTAssertTrue(panel.hasShadow)
    XCTAssertEqual(panel.frame.size.width, MenuBarPlayerView.panelSize.width, accuracy: 1)
    XCTAssertEqual(panel.frame.size.height, MenuBarPlayerView.panelSize.height, accuracy: 1)

    let effect = try XCTUnwrap(panel.contentView as? NSVisualEffectView)
    XCTAssertEqual(effect.material, .underWindowBackground)
    XCTAssertEqual(effect.blendingMode, .behindWindow)
    let mask = try XCTUnwrap(effect.maskImage, "Continuous rounded mask image must shape the vibrancy surface")
    XCTAssertEqual(mask.size.width, MenuBarPlayerView.panelSize.width, accuracy: 0.5)
    XCTAssertEqual(mask.size.height, MenuBarPlayerView.panelSize.height, accuracy: 0.5)

    let hosting = try XCTUnwrap(effect.subviews.first { $0.className.contains("NSHostingView") })
    XCTAssertTrue(hosting.translatesAutoresizingMaskIntoConstraints)

    panel.updateConstraintsIfNeeded()
    panel.layoutIfNeeded()
    XCTAssertEqual(panel.frame.size.width, MenuBarPlayerView.panelSize.width, accuracy: 1)
    XCTAssertEqual(panel.frame.size.height, MenuBarPlayerView.panelSize.height, accuracy: 1)
  }

  func testVisualCaptureMiniAndMenuBarIfRequested() async throws {
    guard let outPath = ProcessInfo.processInfo.environment["LUNAR_MINI_CAPTURE_DIR"] else { return }
    let outDir = URL(fileURLWithPath: outPath)
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)

    let tracks = [
      Track(platform: .wy, songID: "1", title: "晴天", artist: "周杰伦", album: "叶惠美", duration: 269),
      Track(platform: .wy, songID: "2", title: "夜曲", artist: "周杰伦", album: "十一月的萧邦", duration: 226),
      Track(platform: .tx, songID: "3", title: "青花瓷", artist: "周杰伦", album: "我很忙", duration: 239),
      Track(platform: .kw, songID: "4", title: "稻香", artist: "周杰伦", album: "魔杰座", duration: 223),
    ]
    model.state.queue.replace(tracks, start: 0)
    model.isPlaying = true
    model.clock.position = 104
    model.clock.duration = 269
    model.state.volume = 0.76

    let controller = MiniPlayerController.shared
    controller.alwaysOnTop = true
    defer {
      controller.drawer = .none
      controller.close()
    }

    func captureWindow(_ window: NSWindow, name: String) async throws {
      for _ in 0..<20 {
        window.contentView?.layoutSubtreeIfNeeded()
        window.update()
        try await Task.sleep(for: .milliseconds(15))
      }
      let target = window.contentView?.superview ?? window.contentView!
      let bitmap = try XCTUnwrap(target.bitmapImageRepForCachingDisplay(in: target.bounds))
      target.cacheDisplay(in: target.bounds, to: bitmap)
      let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
      try png.write(to: outDir.appendingPathComponent("\(name).png"))
    }

    for appearance in [NSAppearance.Name.darkAqua, .aqua] {
      let suffix = appearance == .darkAqua ? "dark" : "light"

      // 1. Mini Player Compact
      controller.drawer = .none
      let panel = controller.ensurePanel(model: model)
      controller.resizeWindow(expanded: false, animated: false)
      panel.appearance = NSAppearance(named: appearance)
      panel.setFrameOrigin(NSPoint(x: -5000, y: -5000))
      try await captureWindow(panel, name: "mini-compact-\(suffix)")

      // 2. Mini Player Expanded (Queue Drawer)
      controller.drawer = .queue
      controller.resizeWindow(expanded: true, animated: false)
      try await captureWindow(panel, name: "mini-expanded-\(suffix)")

      // 3. Menu Bar Floating Panel Preview (real borderless native vibrancy shell)
      let menuBarController = MenuBarPlayerController()
      let popWin = menuBarController.ensurePanel(model: model)
      popWin.appearance = NSAppearance(named: appearance)
      popWin.setFrameOrigin(NSPoint(x: -5000, y: -5000))
      defer { menuBarController.uninstall() }
      try await captureWindow(popWin, name: "menubar-popover-\(suffix)")
    }

    // 4. Status bar icon preview (pure white on dark bar + pure black on light bar)
    let preview = StatusIconPreviewSheet()
    let renderer = ImageRenderer(content: preview)
    renderer.scale = 2.0
    if let cg = renderer.cgImage {
      let rep = NSBitmapImageRep(cgImage: cg)
      if let data = rep.representation(using: .png, properties: [:]) {
        try data.write(to: outDir.appendingPathComponent("status-icons.png"))
      }
    }
  }
}

private struct VisualEffectBackdrop: NSViewRepresentable {
  let material: NSVisualEffectView.Material
  let blendingMode: NSVisualEffectView.BlendingMode
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = material
    view.blendingMode = blendingMode
    view.state = .active
    return view
  }
  func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct StatusIconPreviewSheet: View {
  var body: some View {
    VStack(spacing: 12) {
      // Dark menu bar simulation (pure white template tint)
      HStack(spacing: 24) {
        ForEach(YuinStatusIcon.State.allCases, id: \.self) { state in
          VStack(spacing: 6) {
            Image(nsImage: YuinStatusIcon.image(for: state))
              .renderingMode(.template)
              .foregroundStyle(.white)
            Text("\(String(describing: state))")
              .font(.system(size: 10, weight: .semibold, design: .rounded))
              .foregroundStyle(.white.opacity(0.7))
          }
        }
      }
      .padding(.horizontal, 28)
      .padding(.vertical, 14)
      .background(Color(red: 0.14, green: 0.13, blue: 0.16), in: RoundedRectangle(cornerRadius: 10))

      // Light menu bar simulation (pure black template tint)
      HStack(spacing: 24) {
        ForEach(YuinStatusIcon.State.allCases, id: \.self) { state in
          VStack(spacing: 6) {
            Image(nsImage: YuinStatusIcon.image(for: state))
              .renderingMode(.template)
              .foregroundStyle(.black)
            Text("\(String(describing: state))")
              .font(.system(size: 10, weight: .semibold, design: .rounded))
              .foregroundStyle(.black.opacity(0.65))
          }
        }
      }
      .padding(.horizontal, 28)
      .padding(.vertical, 14)
      .background(Color(red: 0.94, green: 0.94, blue: 0.95), in: RoundedRectangle(cornerRadius: 10))
    }
    .padding(16)
    .background(Color.gray.opacity(0.2))
  }
}
