import AppKit
import MusicCore
import SwiftUI
import XCTest

@testable import MyMusic

@MainActor final class CollectionLayoutTests: XCTestCase {
  private final class Frames { var views: [Int: NSView] = [:] }
  private struct Probe: NSViewRepresentable {
    let index: Int
    let frames: Frames
    func makeNSView(context: Context) -> NSView {
      let view = NSView()
      frames.views[index] = view
      return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
  }
  private func settle(_ root: NSView) async throws {
    for _ in 0..<12 {
      root.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(20))
    }
  }
  private func window(_ root: NSView, width: CGFloat = 768, height: CGFloat = 450) -> NSWindow {
    _ = NSApplication.shared
    let window = NSWindow(
      contentRect: NSRect(x: -5000, y: -5000, width: width, height: height),
      styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = root
    return window
  }
  func testGridFitsFourCompactCoversAlongsideTheQueue() async throws {
    let frames = Frames()
    let root = NSHostingView(
      rootView: CollectionGrid {
        ForEach(0..<8) { index in
          Color.clear.frame(height: 160).background(Probe(index: index, frames: frames))
        }
      }.frame(width: 768, height: 450, alignment: .top))
    let window = window(root)
    defer { window.close() }
    try await settle(root)
    let first = try XCTUnwrap(frames.views[0])
    let y = first.convert(first.bounds, to: root).minY
    for index in 0..<4 {
      let view = try XCTUnwrap(frames.views[index])
      XCTAssertEqual(view.convert(view.bounds, to: root).minY, y, accuracy: 1)
      XCTAssertGreaterThanOrEqual(view.bounds.width, 155)
      XCTAssertLessThanOrEqual(view.bounds.width, 170)
    }
    let next = try XCTUnwrap(frames.views[4])
    XCTAssertGreaterThan(abs(next.convert(next.bounds, to: root).minY - y), 100)
  }
  func testSingleLineCardDoesNotReserveAnEmptySecondTitleLine() async throws {
    let frames = Frames()
    func card(_ title: String, index: Int) -> some View {
      CollectionCard(
        collection: MusicCollection(
          id: String(index), title: title, subtitle: "Artist", platform: .wy),
        saved: false, lists: [], busy: false, actionsDisabled: false,
        open: {}, perform: { _ in }, cancel: {}
      ).frame(width: 160).background(Probe(index: index, frames: frames))
    }
    let root = NSHostingView(
      rootView: HStack(alignment: .top) {
        card("Short title", index: 0)
        card("A longer playlist title that needs two lines", index: 1)
      }.fixedSize())
    let window = window(root, width: 400)
    defer { window.close() }
    try await settle(root)
    let short = try XCTUnwrap(frames.views[0])
    let long = try XCTUnwrap(frames.views[1])
    XCTAssertGreaterThan(long.bounds.height - short.bounds.height, 10)
    XCTAssertLessThan(long.bounds.height - short.bounds.height, 25)
  }
  func testNewRetainedDetailBindsItsOwnTableAndPagination() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)
    let songs = (0..<100).map {
      Track(
        platform: .wy, songID: String($0), title: "Song \($0)", artist: "Artist", album: "Album")
    }
    var requests = 0
    func content(second: Bool) -> some View {
      ZStack {
        TracksView(tracks: songs, scrollHeader: AnyView(Color.blue.frame(height: 180)))
          .modifier(RetainedPage(active: !second))
        if second {
          TracksView(
            tracks: songs, ranked: true, loadMore: { requests += 1 },
            scrollHeader: AnyView(Color.red.frame(height: 180))
          )
          .modifier(RetainedPage(active: true))
        }
      }.environmentObject(model)
    }
    let root = NSHostingView(rootView: content(second: false))
    let window = window(root)
    defer { window.close() }
    try await settle(root)
    root.rootView = content(second: true)
    try await settle(root)
    func tables(_ view: NSView) -> [NSTableView] {
      (view as? NSTableView).map { [$0] } ?? view.subviews.flatMap(tables)
    }
    let all = tables(root)
    XCTAssertEqual(all.count, 2)
    let table = try XCTUnwrap(all.last)
    let scroll = try XCTUnwrap(table.enclosingScrollView)
    XCTAssertFalse(table.usesAlternatingRowBackgroundColors)
    XCTAssertNil(table.headerView)
    XCTAssertGreaterThan(try XCTUnwrap(scroll.contentView as? MusicTableClipView).headerHeight, 200)
    scroll.contentView.scroll(
      to: NSPoint(x: 0, y: table.bounds.height - scroll.contentView.bounds.height))
    scroll.reflectScrolledClipView(scroll.contentView)
    try await settle(root)
    XCTAssertEqual(requests, 1)
    let origin = scroll.contentView.bounds.origin.y
    let visibleRow = table.row(at: NSPoint(x: 100, y: origin + 80))
    XCTAssertGreaterThanOrEqual(visibleRow, 0)
    table.scrollRowToVisible(visibleRow)
    XCTAssertEqual(
      scroll.contentView.bounds.origin.y, origin, accuracy: 1,
      "Selecting an already visible song must not jump below the former header inset")
    let point = table.convert(NSPoint(x: 100, y: scroll.contentView.bounds.midY), to: root)
    let target = try XCTUnwrap(root.hitTest(point))
    XCTAssertTrue(
      target === table || target.isDescendant(of: table),
      "Scroll boundaries must not intercept native table clicks: \(type(of: target))")
  }
  func testArtworkScrollsAwayWhileColumnsPinAndAppendPreservesPosition() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)
    let tracks = (0..<1000).map {
      Track(
        platform: .wy, songID: String($0), title: "Song \($0)", artist: "Artist", album: "Album")
    }
    var collapsed = false
    func content(_ songs: [Track]) -> some View {
      TracksView(
        tracks: songs, scrollHeader: AnyView(Color.blue.frame(height: 180)),
        headerCollapsed: { collapsed = $0 }
      ).environmentObject(model)
    }
    let root = NSHostingView(rootView: content(Array(tracks.prefix(100))))
    let window = window(root)
    defer { window.close() }
    try await settle(root)
    func find(_ node: NSView) -> NSTableView? {
      if let table = node as? NSTableView { return table }
      return node.subviews.lazy.compactMap(find).first
    }
    let table = try XCTUnwrap(find(root))
    let scroll = try XCTUnwrap(table.enclosingScrollView)
    XCTAssertGreaterThan(try XCTUnwrap(scroll.contentView as? MusicTableClipView).headerHeight, 200)
    XCTAssertLessThan(scroll.contentView.bounds.minY, -200)
    XCTAssertFalse(collapsed)
    XCTAssertNil(table.headerView)
    let scroller = try XCTUnwrap(scroll.verticalScroller)
    XCTAssertEqual(scroller.frame.height, scroll.contentView.frame.height, accuracy: 2)
    let columns = try XCTUnwrap(
      scroll.contentView.subviews.compactMap { $0 as? NSTableHeaderView }.first)
    XCTAssertTrue(columns.tableView === table)
    scroll.contentView.scroll(to: NSPoint(x: 0, y: 300))
    scroll.reflectScrolledClipView(scroll.contentView)
    try await settle(root)
    XCTAssertTrue(collapsed)
    XCTAssertEqual(columns.frame.minY, scroll.contentView.bounds.minY, accuracy: 1)
    let position = scroll.contentView.bounds.minY
    root.rootView = content(tracks)
    try await settle(root)
    XCTAssertEqual(table.numberOfRows, 1000)
    XCTAssertEqual(scroll.contentView.bounds.minY, position, accuracy: 1)
    var count = 0
    table.enumerateAvailableRowViews { _, _ in count += 1 }
    XCTAssertLessThan(count, 50, "A long playlist must continue rendering only visible rows")
    let clip = try XCTUnwrap(scroll.contentView as? MusicTableClipView)
    scroll.contentView.scroll(to: NSPoint(x: 0, y: -clip.headerHeight))
    scroll.reflectScrolledClipView(scroll.contentView)
    try await settle(root)
    XCTAssertFalse(collapsed)
    XCTAssertLessThan(columns.frame.minY, 0)
  }

  private final class GatedCatalogProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var gate: DispatchSemaphore?
    nonisolated(unsafe) static var payload = Data()
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
      let request = self.request
      let client = self.client
      DispatchQueue.global().async { [self] in
        Self.gate?.wait()
        let response = HTTPURLResponse(
          url: request.url!, statusCode: 200, httpVersion: nil,
          headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.payload)
        client?.urlProtocolDidFinishLoading(self)
      }
    }
    override func stopLoading() {}
  }

  func testOpeningPlaylistDoesNotJumpWhenTracksFinishLoading() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let songs = (0..<40).map {
      #"{"id":"\#($0)","name":"Song \#($0)","artist":"Artist","album":"Album","duration":"200"}"#
    }.joined(separator: ",")
    GatedCatalogProtocol.payload = Data(#"{"total":40,"musiclist":[\#(songs)]}"#.utf8)
    let gate = DispatchSemaphore(value: 0)
    GatedCatalogProtocol.gate = gate
    defer { GatedCatalogProtocol.gate = nil }

    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [GatedCatalogProtocol.self]
    let catalog = MusicCatalog(session: URLSession(configuration: config))
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false, catalog: catalog)
    let collection = MusicCollection(
      id: "pl-1", title: "Night Drive Playlist", subtitle: "Curator", platform: .kw)
    let root = NSHostingView(
      rootView: CatalogView(kind: .playlists, initialCollection: collection)
        .frame(width: 820, height: 560)
        .environmentObject(model))
    let window = window(root, width: 820, height: 560)
    defer { window.close() }

    func findTable(_ node: NSView) -> NSTableView? {
      if let table = node as? NSTableView { return table }
      return node.subviews.lazy.compactMap(findTable).first
    }
    func findHeaderHost(in scroll: NSScrollView) -> NSView? {
      scroll.contentView.subviews.first {
        $0 !== scroll.documentView && !($0 is NSTableHeaderView) && !($0 is NSScroller)
          && $0.className.contains("NSHostingView")
      }
    }
    func findPopUpButton(in node: NSView) -> NSView? {
      if node is NSPopUpButton { return node }
      return node.subviews.lazy.compactMap(findPopUpButton).first
    }

    // Even on the very first layout pass before async turns run, the scroll header
    // must be attached and positioned with no native header or top inset flash.
    root.layoutSubtreeIfNeeded()
    let initialTable = try XCTUnwrap(findTable(root), "Table should mount immediately for open playlist")
    let initialScroll = try XCTUnwrap(initialTable.enclosingScrollView)
    let initialClip = try XCTUnwrap(initialScroll.contentView as? MusicTableClipView)
    XCTAssertGreaterThan(initialClip.headerHeight, 200)
    XCTAssertEqual(initialClip.bounds.origin.y, -initialClip.headerHeight, accuracy: 0.5)
    XCTAssertEqual(initialClip.contentInsets.top, 24, accuracy: 0.5)
    XCTAssertNil(initialTable.headerView, "Native table header must never flash on open")

    try await settle(root)

    let tableBefore = try XCTUnwrap(findTable(root))
    let scrollBefore = try XCTUnwrap(tableBefore.enclosingScrollView)
    let headerHostBefore = try XCTUnwrap(
      findHeaderHost(in: scrollBefore), "Scroll header should mount immediately while loading")
    let heroButtonBefore = try XCTUnwrap(
      findPopUpButton(in: headerHostBefore), "Hero header controls should be visible while loading")
    let loadingHeroRect = heroButtonBefore.convert(heroButtonBefore.bounds, to: root)
    let loadingOriginY = scrollBefore.contentView.bounds.origin.y
    let columnsBefore = try XCTUnwrap(
      scrollBefore.contentView.subviews.compactMap { $0 as? NSTableHeaderView }.first)
    XCTAssertTrue(columnsBefore.isHidden, "Column headers should stay hidden while loading")
    XCTAssertNil(tableBefore.headerView, "Native table header must stay hidden while loading")
    XCTAssertEqual(scrollBefore.contentView.contentInsets.top, 24, accuracy: 0.5)
    let heroHitPoint = heroButtonBefore.convert(
      NSPoint(x: heroButtonBefore.bounds.midX, y: heroButtonBefore.bounds.midY), to: root.superview)
    let hitTarget = try XCTUnwrap(root.hitTest(heroHitPoint))
    XCTAssertTrue(
      hitTarget.isDescendant(of: scrollBefore),
      "Loading overlay must not intercept events over the hero card: \(type(of: hitTarget))")

    // Release the playlist tracks response and inspect every immediate layout turn.
    gate.signal()
    var sawMissingHeader = false
    var sawUnpositionedTable = false
    var sawNativeHeader = false
    var sawHeaderHostRecreated = false
    var maxOriginDelta: CGFloat = 0
    var maxHeroDeltaX: CGFloat = 0
    var maxHeroDeltaY: CGFloat = 0
    var firstRowButtonMinX: CGFloat?
    var maxRowDeltaX: CGFloat = 0
    var loaded = false
    for _ in 0..<40 {
      root.layoutSubtreeIfNeeded()
      guard let table = findTable(root), let scroll = table.enclosingScrollView else {
        sawMissingHeader = true
        try await Task.sleep(for: .milliseconds(5))
        continue
      }
      let clip = scroll.contentView
      let originY = clip.bounds.origin.y
      maxOriginDelta = max(maxOriginDelta, abs(originY - loadingOriginY))
      let headerHeight = (clip as? MusicTableClipView)?.headerHeight ?? 0
      if let host = findHeaderHost(in: scroll), let heroButton = findPopUpButton(in: host) {
        if host !== headerHostBefore { sawHeaderHostRecreated = true }
        let heroRect = heroButton.convert(heroButton.bounds, to: root)
        maxHeroDeltaX = max(maxHeroDeltaX, abs(heroRect.minX - loadingHeroRect.minX))
        maxHeroDeltaY = max(maxHeroDeltaY, abs(heroRect.minY - loadingHeroRect.minY))
      } else {
        sawMissingHeader = true
      }
      if table.numberOfRows > 0 {
        loaded = true
        if headerHeight < 100 || originY > -100 {
          sawUnpositionedTable = true
        }
        if let rowButton = findPopUpButton(in: table) {
          let rowX = rowButton.convert(rowButton.bounds, to: root).minX
          if let first = firstRowButtonMinX {
            maxRowDeltaX = max(maxRowDeltaX, abs(rowX - first))
          } else {
            firstRowButtonMinX = rowX
          }
        }
      }
      if table.headerView != nil {
        sawNativeHeader = true
      }
      try await Task.sleep(for: .milliseconds(5))
    }

    XCTAssertTrue(loaded, "Tracks should finish loading")
    XCTAssertFalse(columnsBefore.isHidden, "Column headers should show once tracks load")
    XCTAssertFalse(sawMissingHeader, "Header must never vanish while transitioning to loaded tracks")
    XCTAssertFalse(
      sawHeaderHostRecreated,
      "Scroll header hosting view must stay mounted so artwork and layout do not flash")
    XCTAssertFalse(
      sawUnpositionedTable,
      "Loaded tracks must never render at the top before CollectionScrollHeader positions them")
    XCTAssertFalse(sawNativeHeader, "Native table header must never flash when tracks finish loading")
    XCTAssertLessThanOrEqual(
      maxOriginDelta, 0.5,
      "Scroll origin jumped by \(maxOriginDelta)pt when tracks finished loading")
    XCTAssertLessThanOrEqual(
      maxHeroDeltaX, 0.5,
      "Header horizontal position jumped by \(maxHeroDeltaX)pt when tracks finished loading")
    XCTAssertLessThanOrEqual(
      maxHeroDeltaY, 0.5,
      "Header vertical position jumped by \(maxHeroDeltaY)pt when tracks finished loading")
    XCTAssertLessThanOrEqual(
      maxRowDeltaX, 1,
      "Loaded table columns jumped horizontally by \(maxRowDeltaX)pt after rows appeared")
    let loadedHit = try XCTUnwrap(root.hitTest(heroHitPoint))
    XCTAssertTrue(
      loadedHit === headerHostBefore || loadedHit.isDescendant(of: headerHostBefore),
      "Hero card controls must remain interactive after tracks load: \(type(of: loadedHit))")
  }
}
