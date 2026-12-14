import AppKit
import MusicCore
import SwiftUI
import XCTest

@testable import MyMusic

@MainActor final class TrackSelectionTests: XCTestCase {
  func testArrowKeysKeepDurationColumnAndHorizontalOriginStable() async throws {
    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)
    let tracks = (0..<80).map {
      Track(
        platform: .wy, songID: "\($0)", title: String(repeating: "█", count: 24) + " \($0)",
        artist: $0.isMultiple(of: 2) ? "Artist" : "Pimmie、PARTYNEXTDOOR、Drake", album: "Album",
        duration: Double(180 + $0))
    }
    let host = NSHostingView(
      rootView: TracksView(tracks: tracks, scrollHeader: AnyView(Color.clear.frame(height: 220)))
        .environmentObject(model))
    let window = NSWindow(
      contentRect: NSRect(x: -5000, y: -5000, width: 670, height: 450), styleMask: [.titled],
      backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    for _ in 0..<20 {
      host.layoutSubtreeIfNeeded()
      try await Task.sleep(for: .milliseconds(10))
    }
    func find(_ node: NSView) -> NSTableView? {
      if let table = node as? NSTableView { return table }
      return node.subviews.lazy.compactMap(find).first
    }
    let table = try XCTUnwrap(find(host))
    let clip = try XCTUnwrap(table.enclosingScrollView?.contentView)
    table.selectRowIndexes([2], byExtendingSelection: false)
    window.makeFirstResponder(table)
    let widths = table.tableColumns.map(\.width)
    let durationColumn = try XCTUnwrap(
      table.tableColumns.firstIndex { $0.title == L10n.text("时长") })
    let albumColumn = try XCTUnwrap(table.tableColumns.first { $0.title == L10n.text("专辑") })
    var visibleAlbums = 0
    let albumObserver = albumColumn.observe(\.isHidden, options: [.new]) { column, _ in
      // Inspect the first main-queue opportunity to draw, before a deferred
      // appearance adapter can repair an incorrectly unhidden native column.
      DispatchQueue.main.async { if !column.isHidden { visibleAlbums += 1 } }
    }
    defer { withExtendedLifetime(albumObserver) {} }
    func checkDurationPixels() throws {
      let rect = clip.convert(
        table.frameOfCell(atColumn: durationColumn, row: table.selectedRow), from: table)
      guard clip.bounds.contains(rect) else { return }
      let bitmap = try XCTUnwrap(clip.bitmapImageRepForCachingDisplay(in: rect))
      clip.cacheDisplay(in: rect, to: bitmap)
      let background = try XCTUnwrap(bitmap.colorAt(x: 0, y: 0)?.usingColorSpace(.sRGB))
      var ink = 0
      var total = 0
      for y in (bitmap.pixelsHigh / 5)..<(bitmap.pixelsHigh * 4 / 5) {
        for x in 0..<bitmap.pixelsWide {
          let pixel = try XCTUnwrap(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
          let difference = max(
            abs(pixel.redComponent - background.redComponent),
            abs(pixel.greenComponent - background.greenComponent),
            abs(pixel.blueComponent - background.blueComponent))
          if pixel.alphaComponent > 0.3 && (background.alphaComponent < 0.1 || difference > 0.2) {
            ink += 1
          }
          total += 1
        }
      }
      XCTAssertLessThan(
        Double(ink) / Double(max(1, total)), 0.40,
        "The duration area must contain sparse time digits, never a solid song-title pattern")
    }
    let origin = clip.bounds.minX
    var observedOrigins: [CGFloat] = []
    clip.postsBoundsChangedNotifications = true
    let observer = NotificationCenter.default.addObserver(
      forName: NSView.boundsDidChangeNotification, object: clip, queue: .main
    ) { _ in observedOrigins.append(clip.bounds.minX) }
    defer { NotificationCenter.default.removeObserver(observer) }
    var cells = Set<ObjectIdentifier>()
    var cellObservers: [NSObjectProtocol] = []
    defer { cellObservers.forEach { NotificationCenter.default.removeObserver($0) } }
    func observeSongCells() {
      table.enumerateAvailableRowViews { row, _ in
        guard let cell = row.view(atColumn: 0) as? NSView,
          cells.insert(ObjectIdentifier(cell)).inserted
        else { return }
        cell.postsFrameChangedNotifications = true
        cellObservers.append(
          NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification, object: cell, queue: .main
          ) { _ in
            guard cell.isDescendant(of: table) else { return }
            let actual = table.convert(cell.bounds, from: cell)
            XCTAssertLessThanOrEqual(
              actual.maxX, table.rect(ofColumn: 0).maxX + 1,
              "Song hosting cells must not move into other columns, even transiently")
          })
      }
    }
    observeSongCells()
    for direction in [1, -1] {
      for _ in 0..<25 {
        let oldSelection = table.selectedRow
        let event = try XCTUnwrap(
          NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil,
            characters: direction == 1 ? "\u{F701}" : "\u{F700}",
            charactersIgnoringModifiers: direction == 1 ? "\u{F701}" : "\u{F700}", isARepeat: false,
            keyCode: direction == 1 ? 125 : 126))
        table.keyDown(with: event)
        XCTAssertEqual(
          table.selectedRow, oldSelection + direction, "Exercise real native arrow navigation")
        for _ in 0..<6 {
          try checkDurationPixels()
          host.layoutSubtreeIfNeeded()
          observeSongCells()
          XCTAssertEqual(
            clip.bounds.minX, origin, accuracy: 0.5,
            "Arrow selection must not pan the song/duration columns horizontally")
          for (actual, expected) in zip(table.tableColumns.map(\.width), widths) {
            XCTAssertEqual(actual, expected, accuracy: 0.5)
          }
          try await Task.sleep(for: .milliseconds(2))
        }
      }
    }
    for value in observedOrigins {
      XCTAssertEqual(
        value, origin, accuracy: 0.5, "No transient horizontal scroll during keyboard navigation")
    }
    XCTAssertEqual(
      visibleAlbums, 0,
      "Keyboard selection must not briefly reveal album contents in the duration area")
  }

  func testSelectingMixedMetadataDoesNotMoveArtistOrAlbumColumns() async throws {
    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)
    let artists = [
      "周杰伦", "坂本龍一、Jaques Morelenbaum、Judy Kang", "The Mamas & the Papas", "July",
      "卢律铭、林孝亲、林思妤、保卜 巴督路 Baobu Badulu",
    ]
    let tracks = (0..<60).map {
      Track(
        platform: .wy, songID: "\($0)", title: "Song \($0)", artist: artists[$0 % artists.count],
        album: "Long album title \($0)")
    }
    let host = NSHostingView(
      rootView: TracksView(tracks: tracks, scrollHeader: AnyView(Color.clear.frame(height: 220)))
        .environmentObject(model))
    let window = NSWindow(
      contentRect: NSRect(x: -5000, y: -5000, width: 734, height: 500), styleMask: [.borderless],
      backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    func settle() async throws {
      for _ in 0..<15 {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(10))
      }
    }
    func find(_ node: NSView) -> NSTableView? {
      if let table = node as? NSTableView { return table }
      return node.subviews.lazy.compactMap(find).first
    }
    try await settle()
    let table = try XCTUnwrap(find(host))
    let scroll = try XCTUnwrap(table.enclosingScrollView)
    scroll.contentView.scroll(to: NSPoint(x: 0, y: table.rect(ofRow: 20).minY))
    scroll.reflectScrolledClipView(scroll.contentView)
    for appearance in [NSAppearance.Name.aqua, .darkAqua] {
      window.appearance = NSAppearance(named: appearance)
      for width in [734.0, 1039, 660, 390, 850] {
        window.setContentSize(NSSize(width: width, height: 500))
        try await settle()
        let lastColumn = try XCTUnwrap(
          table.tableColumns.indices.last { !table.tableColumns[$0].isHidden })
        let lastCell = scroll.contentView.convert(table.rect(ofColumn: lastColumn), from: table)
        XCTAssertLessThanOrEqual(
          lastCell.maxX, scroll.contentView.bounds.maxX + 1,
          "The last column must fit without a horizontal scroll")
        let baseline = table.tableColumns.map(\.width)
        var changes: [(Int, CGFloat)] = []
        let observations = table.tableColumns.enumerated().map { index, column in
          column.observe(\.width, options: [.new]) { column, _ in
            changes.append((index, column.width))
          }
        }
        for row in [21, 22, 23, 24, 21] {
          table.selectRowIndexes([row], byExtendingSelection: false)
          for _ in 0..<12 {
            for (actual, expected) in zip(table.tableColumns.map(\.width), baseline) {
              XCTAssertEqual(
                actual, expected, accuracy: 0.5, "Selection must not move columns at width \(width)"
              )
            }
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(2))
          }
        }
        for (index, width) in changes {
          XCTAssertEqual(
            width, baseline[index], accuracy: 0.5,
            "Even transient native column resizing must not occur on selection")
        }
        withExtendedLifetime(observations) {}
      }
    }
  }

  func testHistorySelectionKeepsRedBackgroundAfterSwiftUIUpdatesCells() async throws {
    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)
    let tracks = (0..<8).map {
      Track(platform: .wy, songID: "\($0)", title: "Song \($0)", artist: "Artist", album: "Album")
    }
    for appearance in [NSAppearance.Name.aqua, .darkAqua] {
      let host = NSHostingView(rootView: TrackLibraryView(tracks: tracks).environmentObject(model))
      let window = NSWindow(
        contentRect: NSRect(x: -5000, y: -5000, width: 850, height: 400),
        styleMask: [.borderless], backing: .buffered, defer: false)
      window.isReleasedWhenClosed = false
      window.appearance = NSAppearance(named: appearance)
      window.contentView = host
      defer { window.close() }
      func settle() async throws {
        for _ in 0..<12 {
          host.layoutSubtreeIfNeeded()
          try await Task.sleep(for: .milliseconds(20))
        }
      }
      func find(_ view: NSView) -> NSTableView? {
        if let table = view as? NSTableView { return table }
        return view.subviews.lazy.compactMap(find).first
      }
      try await settle()
      let table = try XCTUnwrap(find(host))
      func pixel(_ index: Int) throws -> NSColor {
        let row = try XCTUnwrap(table.rowView(atRow: index, makeIfNecessary: true))
        let clip = try XCTUnwrap(table.enclosingScrollView?.contentView)
        let rect = clip.convert(row.bounds, from: row)
        let bitmap = try XCTUnwrap(clip.bitmapImageRepForCachingDisplay(in: rect))
        clip.cacheDisplay(in: rect, to: bitmap)
        return try XCTUnwrap(
          bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.sRGB)
        )
      }
      func matchesSelection(_ color: NSColor) -> Bool {
        var expected = NSColor.clear
        NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
          expected = TrackTableAppearance.selectionColor.usingColorSpace(.sRGB) ?? .clear
        }
        return abs(color.redComponent - expected.redComponent) < 0.12
          && abs(color.greenComponent - expected.greenComponent) < 0.12
          && abs(color.blueComponent - expected.blueComponent) < 0.12
      }
      for indexes: IndexSet in [[1], [2], [0], [0, 2], []] {
        table.selectRowIndexes(indexes, byExtendingSelection: false)
        try await settle()
        for index in 0..<3 {
          let color = try pixel(index)
          if indexes.contains(index) {
            XCTAssertTrue(matchesSelection(color), "Selected row \(index) in \(appearance) got \(color)")
          } else {
            XCTAssertFalse(matchesSelection(color), "Unselected row \(index) in \(appearance) got \(color)")
          }
        }
      }
      table.selectRowIndexes([1], byExtendingSelection: false)
      try await settle()
      host.rootView = TrackLibraryView(
        tracks: [Track(platform: .wy, songID: "new", title: "New history song", artist: "Artist")]
          + tracks
      ).environmentObject(model)
      try await settle()
      XCTAssertEqual(
        table.selectedRowIndexes, [2], "Prepending history must keep the selected song")
      let moved = try pixel(2)
      XCTAssertTrue(matchesSelection(moved), "Moved selected row in \(appearance) got \(moved)")
    }
  }
  func testSelectingPlaylistRowsNeverRetilesTheScrollViewport() async throws {
    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)
    let tracks = (0..<100).map {
      Track(platform: .wy, songID: "\($0)", title: "Song \($0)", artist: "Artist", album: "Album")
    }
    let host = NSHostingView(
      rootView: TracksView(
        tracks: tracks,
        scrollHeader: AnyView(
          HStack {
            Color.blue.frame(width: 180, height: 180)
            VStack {
              Text("Playlist").font(.title)
              Button("Play") {}
            }
          }.padding(.vertical, 24))
      ).environmentObject(model))
    let window = NSWindow(
      contentRect: NSRect(x: -5000, y: -5000, width: 850, height: 450), styleMask: [.borderless],
      backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    func settle() async throws {
      for _ in 0..<16 {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(10))
      }
    }
    func find(_ view: NSView) -> NSTableView? {
      if let table = view as? NSTableView { return table }
      return view.subviews.lazy.compactMap(find).first
    }
    try await settle()
    let table = try XCTUnwrap(find(host))
    let clip = try XCTUnwrap(table.enclosingScrollView?.contentView)
    clip.postsFrameChangedNotifications = true
    var frames = [clip.frame]
    let observer = NotificationCenter.default.addObserver(
      forName: NSView.frameDidChangeNotification, object: clip, queue: .main
    ) { _ in frames.append(clip.frame) }
    defer { NotificationCenter.default.removeObserver(observer) }
    for appearance in [NSAppearance.Name.aqua, .darkAqua] {
      window.appearance = NSAppearance(named: appearance)
      try await settle()
      for index in [1, 2, 0, 3] {
        table.selectRowIndexes([index], byExtendingSelection: false)
        for frame in 0..<12 {
          host.layoutSubtreeIfNeeded()
          let row = try XCTUnwrap(table.rowView(atRow: index, makeIfNecessary: true))
          let clip = try XCTUnwrap(table.enclosingScrollView?.contentView)
          let rect = clip.convert(row.bounds, from: row)
          let bitmap = try XCTUnwrap(clip.bitmapImageRepForCachingDisplay(in: rect))
          clip.cacheDisplay(in: rect, to: bitmap)
          let color = try XCTUnwrap(
            bitmap.colorAt(x: bitmap.pixelsWide - 40, y: bitmap.pixelsHigh / 2)?.usingColorSpace(
              .sRGB))
          var expected = NSColor.clear
          NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
            expected = TrackTableAppearance.selectionColor.usingColorSpace(.sRGB) ?? .clear
          }
          XCTAssertEqual(
            color.redComponent, expected.redComponent, accuracy: 0.12,
            "The selected row must stay Lunar-selected through frame \(frame), rather than flash while SwiftUI recreates it"
          )
          XCTAssertEqual(color.greenComponent, expected.greenComponent, accuracy: 0.12)
          XCTAssertEqual(color.blueComponent, expected.blueComponent, accuracy: 0.12)
          try await Task.sleep(for: .milliseconds(2))
        }
        try await settle()
      }
    }
    let heights = frames.map(\.height)
    XCTAssertLessThanOrEqual(
      (heights.max() ?? 0) - (heights.min() ?? 0), 1,
      "Selection must not briefly insert a native column header and re-tile the entire playlist: \(frames)"
    )
  }
  func testScrolledPlaylistSelectionKeepsUnselectedRowsAndColumnsUnchanged() async throws {
    _ = NSApplication.shared
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let model = AppModel(
      store: LibraryStore(url: directory.appendingPathComponent("library.json")),
      startServices: false)
    let tracks = (0..<100).map {
      Track(platform: .wy, songID: "\($0)", title: "Song \($0)", artist: "Artist", album: "Album")
    }
    let host = NSHostingView(
      rootView: TracksView(
        tracks: tracks,
        scrollHeader: AnyView(
          HStack {
            Color.blue.frame(width: 180, height: 180)
            VStack {
              Text("Playlist").font(.title)
              Button("Play") {}
            }
          }.padding(.vertical, 24))
      ).environmentObject(model))
    let window = NSWindow(
      contentRect: NSRect(x: -5000, y: -5000, width: 850, height: 450), styleMask: [.borderless],
      backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    func settle() async throws {
      for _ in 0..<16 {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(10))
      }
    }
    func find(_ view: NSView) -> NSTableView? {
      if let table = view as? NSTableView { return table }
      return view.subviews.lazy.compactMap(find).first
    }
    try await settle()
    let table = try XCTUnwrap(find(host))
    let clip = try XCTUnwrap(table.enclosingScrollView?.contentView)
    let scroll = try XCTUnwrap(table.enclosingScrollView)
    clip.scroll(to: NSPoint(x: 0, y: table.rect(ofRow: 20).minY + 4))
    scroll.reflectScrolledClipView(clip)
    try await settle()
    func pixels(_ index: Int) throws -> [NSColor] {
      let rect = clip.convert(table.rect(ofRow: index), from: table)
      let bitmap = try XCTUnwrap(clip.bitmapImageRepForCachingDisplay(in: rect))
      clip.cacheDisplay(in: rect, to: bitmap)
      return try [12, 40, bitmap.pixelsWide / 2, bitmap.pixelsWide - 60].map {
        try XCTUnwrap(bitmap.colorAt(x: $0, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.sRGB))
      }
    }
    for appearance in [NSAppearance.Name.aqua, .darkAqua] {
      window.appearance = NSAppearance(named: appearance)
      try await settle()
      let baseline = try [24, 25, 26].flatMap(pixels)
      let widths = table.tableColumns.map(\.width)
      let origin = clip.bounds.origin
      let viewport = clip.frame
      for index in [21, 22, 23, 21] {
        table.selectRowIndexes([index], byExtendingSelection: false)
        for frame in 0..<12 {
          host.layoutSubtreeIfNeeded()
          XCTAssertFalse(
            table.usesAlternatingRowBackgroundColors, "Striping must not reappear during selection")
          XCTAssertNil(
            table.headerView, "Native headers must not briefly reappear during selection")
          XCTAssertEqual(clip.bounds.origin.y, origin.y, accuracy: 1)
          XCTAssertEqual(clip.frame.minY, viewport.minY, accuracy: 1)
          XCTAssertEqual(clip.frame.height, viewport.height, accuracy: 1)
          for (actual, expected) in zip(table.tableColumns.map(\.width), widths) {
            XCTAssertEqual(actual, expected, accuracy: 1, "Selection must not reset column widths")
          }
          for (actual, expected) in zip(try [24, 25, 26].flatMap(pixels), baseline) {
            XCTAssertEqual(
              actual.redComponent, expected.redComponent, accuracy: 0.02,
              "Unselected rows changed in frame \(frame)")
            XCTAssertEqual(
              actual.greenComponent, expected.greenComponent, accuracy: 0.02,
              "Unselected rows changed in frame \(frame)")
            XCTAssertEqual(
              actual.blueComponent, expected.blueComponent, accuracy: 0.02,
              "Unselected rows changed in frame \(frame)")
          }
          try await Task.sleep(for: .milliseconds(2))
        }
        try await settle()
      }
    }
  }
  private final class Rows: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int { 4 }
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int)
      -> NSView?
    {
      NSTextField(labelWithString: "Song \(row)")
    }
  }
  func testSelectionStaysRedInBothAppearancesAndClearsWhenItMoves() throws {
    _ = NSApplication.shared
    for appearance in [NSAppearance.Name.aqua, .darkAqua] {
      let window = NSWindow(
        contentRect: NSRect(x: -5000, y: -5000, width: 300, height: 200),
        styleMask: [.borderless], backing: .buffered, defer: false)
      window.isReleasedWhenClosed = false
      window.appearance = NSAppearance(named: appearance)
      defer { window.close() }
      let table = NSTableView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
      let column = NSTableColumn(identifier: .init("song"))
      column.width = 280
      table.addTableColumn(column)
      table.rowHeight = 32
      let rows = Rows()
      table.dataSource = rows
      table.delegate = rows
      let scroll = NSScrollView(frame: table.frame)
      scroll.documentView = table
      window.contentView = scroll
      table.reloadData()
      scroll.layoutSubtreeIfNeeded()
      table.layoutSubtreeIfNeeded()
      for index in 0..<4 { _ = table.rowView(atRow: index, makeIfNecessary: true) }
      func pixel(_ index: Int) throws -> NSColor {
        let row = try XCTUnwrap(table.rowView(atRow: index, makeIfNecessary: true))
        row.layoutSubtreeIfNeeded()
        let clip = try XCTUnwrap(table.enclosingScrollView?.contentView)
        let rect = clip.convert(row.bounds, from: row)
        let bitmap = try XCTUnwrap(clip.bitmapImageRepForCachingDisplay(in: rect))
        clip.cacheDisplay(in: rect, to: bitmap)
        return try XCTUnwrap(
          bitmap.colorAt(x: bitmap.pixelsWide - 30, y: bitmap.pixelsHigh / 2)?.usingColorSpace(
            .sRGB))
      }
      func matchesSelection(_ color: NSColor) -> Bool {
        var expected = NSColor.clear
        NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
          expected = TrackTableAppearance.selectionColor.usingColorSpace(.sRGB) ?? .clear
        }
        return abs(color.redComponent - expected.redComponent) < 0.12
          && abs(color.greenComponent - expected.greenComponent) < 0.12
          && abs(color.blueComponent - expected.blueComponent) < 0.12
      }
      for index in [0, 2] {
        table.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        table.layoutSubtreeIfNeeded()
        TrackTableAppearance.updateSelection(in: table)
        let selected = try pixel(index)
        XCTAssertTrue(matchesSelection(selected), "Selected row \(index) in \(appearance) got \(selected)")
        if index == 2 {
          let old = try pixel(0)
          XCTAssertFalse(
            matchesSelection(old),
            "A reused row must not retain the old selection")
        }
      }
      table.deselectAll(nil)
      TrackTableAppearance.updateSelection(in: table)
      let cleared = try pixel(2)
      XCTAssertFalse(matchesSelection(cleared))
      withExtendedLifetime(rows) {}
    }
  }
}
