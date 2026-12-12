import AppKit
import SwiftUI

extension Regression {
    static func workspacePolishTests(_ root: URL) async throws {
        let directory = try folder(root, "Workspace polish").resolvingSymlinksInPath()
        for index in 0..<65 { _ = try folder(directory, "Folder \(index)") }
        let child = try folder(directory, "Folder 66")
        let nested = try file(child, "file.txt")
        let app = AppModel(), pane = PaneModel(url: directory)
        defer { app.stop(); pane.stop() }
        let original = pane.searchSubfolders
        defer { pane.searchSubfolders = original }
        pane.searchSubfolders = false
        pane.load()
        try await until("navigation fixtures loaded") { !pane.loading }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 340),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: FileListView(pane: pane, app: app))
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil; window.close() }
        func table(_ view: NSView) -> QLTableView? {
            if let t = view as? QLTableView { return t }
            return view.subviews.lazy.compactMap(table).first
        }
        try await until("visible table rows") { !pane.loading && table(host)?.numberOfRows == 66 }
        let list = table(host)!
        pane.expand(child)
        try await until("expanded row before navigation") { list.numberOfRows == 67 }
        list.scrollRowToVisible(65)
        try await until("capture visible scroll anchor") { pane.viewport.y > 500 }
        let previous = pane.viewport.y
        pane.navigate(to: child)
        try await until("inside child") { !pane.loading && list.numberOfRows == 1 }
        pane.goBack()
        try await until("restore previous scroll, selection and expanded rows") {
            !pane.loading && list.numberOfRows == 67 && pane.selection == [child] && abs(list.visibleRect.minY - previous) < 2
        }
        try check(pane.expanded.contains(child) && pane.sortedItems.contains { $0.url == nested },
                  "Back restores the expanded directory and reveals the visited child")
        pane.filter = "66"
        pane.sortOrder = [KeyPathComparator(\FileItem.name, order: .reverse)]
        pane.goForward()
        try await until("forward leaves filter") { !pane.loading && pane.currentURL == child }
        pane.goBack()
        try await until("restore filtered selection") { !pane.loading && pane.selection == [child] }
        try check(pane.filter == "66" && pane.sortOrder.first?.order == .reverse && pane.sortedItems.count == 1,
                  "Forward and Back keep independent filters and sort direction")
        pane.clearSearch()
        pane.searchSubfolders = true
        pane.criteria = SearchCriteria(extensions: "TXT，.png", days: 1)
        try await until("recursive search fixture") { !pane.searching && pane.sortedItems.count == 1 }
        pane.selection = [nested]
        pane.navigateSelecting(nested)
        try await until("reveal recursive result") { !pane.loading && pane.currentURL == child }
        pane.goBack()
        try await until("return to recursive result") { !pane.loading && !pane.searching && pane.selection == [nested] }
        try check(pane.searchActive && pane.sortedItems.first?.url == nested, "recursive results complete before restoring selection")
        pane.clearSearch()
        let session = FileDropSession()
        session.preview(.folder(child), operation: .move, in: pane, spring: true, now: 1)
        session.clear(pane)
        session.preview(.folder(child), operation: .copy, in: pane, spring: true, now: 2)
        try check(pane.currentURL == directory && pane.dropHint != nil, "moving away resets spring navigation")
        session.preview(.folder(child), operation: .copy, in: pane, spring: true, now: 3)
        try check(pane.currentURL == child && pane.dropHint == nil, "holding over a folder opens it without transferring files")
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.writeObjects([directory as NSURL])
        try check(session.resolve(board: board, target: .folder(child), allowed: [.move, .copy], flags: []).operation.isEmpty,
                  "a folder cannot be dragged into a descendant")
        let group = app.activeGroup
        group.newTab(at: directory)
        let destination = group.current
        group.selected = 0
        let fixture = PaneDraggingFixture()
        defer { fixture.draggingPasteboard.releaseGlobally() }
        fixture.draggingPasteboard.writeObjects([nested as NSURL])
        let tab = TabFileHover.Destination()
        tab.tab = TabFileHover(app: app, group: group, tab: destination)
        _ = tab.draggingEntered(fixture)
        try check(group.current !== destination, "passing across a tab does not switch immediately")
        try await Task.sleep(for: .milliseconds(600))
        _ = tab.draggingUpdated(fixture)
        tab.draggingExited(fixture)
        try check(group.current === destination && fm.fileExists(atPath: nested.path), "tab hover switches without moving the original")
        let layout = ListColumnLayout.initial
        if !ListColumnLayout.hasLegacyCustomization {
            try check(layout.fitting(280, showFolder: false).isEmpty && layout.fitting(395, showFolder: false) == ["size"]
                      && layout.fitting(540, showFolder: false) == ["size","modified"] && layout.fitting(900, showFolder: false) == layout.visible,
                      "untouched panes reveal columns progressively")
        }
        var manual = layout
        manual.visible = ["tags"]
        try check(manual.fitting(280, showFolder: false) == ["tags"], "explicit columns survive narrowing")
    }
}
