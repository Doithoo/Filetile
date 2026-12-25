import AppKit
import SwiftUI

/// Record the payload instead of discovering recipients or sending anything.
private final class TestAirDropService: NSSharingService {
    var requests: [[URL]] = []
    var available = true
    override func canPerform(withItems items: [Any]?) -> Bool { available }
    override func perform(withItems items: [Any]) { requests.append(items as? [URL] ?? []) }
}

extension Regression {
    /// Local opt-in only. Cancel the system picker using its own Cancel button.
    static func localAirDropTest(_ root: URL) async throws {
        let app = AppModel()
        defer { app.stop() }
        let file = try file(root, "Filetile-AirDrop.txt")
        let pane = app.active
        pane.navigate(to: root)
        let window = NSWindow(contentRect: NSRect(x: 110, y: 120, width: 820, height: 640),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: HStack(spacing: 0) {
            SidebarView(app: app).frame(width: 212)
            FileListView(pane: pane, app: app)
        }.background(Color(nsColor: .windowBackgroundColor)))
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil; window.close() }
        try await until("AirDrop test window") { window.isKeyWindow && !pane.loading }
        try check(AirDropController.finderLauncher != nil, "Finder has an AirDrop launcher")
        try check(NSSharingService(named: .sendViaAirDrop)?.canPerform(withItems: [file]) == true,
                  "system AirDrop service accepts a local file")
        pane.selection = [file]
        try await Task.sleep(for: .milliseconds(300))
        let initial = Set(NSApp.windows.filter(\.isVisible).map(\.windowNumber))
        func sheet() -> NSWindow? {
            window.attachedSheet ?? NSApp.windows.first { $0.isVisible && !initial.contains($0.windowNumber) && $0.canBecomeKey }
        }
        for attempt in 1...2 {
            try clickToolbarItem("sidebar-airdrop", in: window, byID: true)
            try await until("macOS AirDrop window opens") { sheet() != nil || app.alert != nil }
            guard let chooser = sheet(), app.alert == nil else { throw FileOperationSafety.failure(app.alert ?? "Missing AirDrop window") }
            print("Click Cancel in the AirDrop picker (\(attempt)/2).")
            for _ in 0..<800 {
                if !chooser.isVisible { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            try check(!chooser.isVisible, "system picker dismissed")
            try await Task.sleep(for: .milliseconds(450))
            try check(app.alert == nil && pane.selection == [file] && contents(file) == "fixture",
                      "cancelling the real AirDrop picker keeps the file and shows no error")
        }
    }

    static func airDropTests(_ root: URL) async throws {
        let dir = try folder(root, "AirDrop")
        let album = try folder(dir, "Album")
        let photo = try file(album, "Seaside.jpg")
        let notes = try file(dir, "Release Notes.txt")
        let app = AppModel()
        defer { app.stop() }
        let picker = TestAirDropService(title: "Fixture", image: NSImage(), alternateImage: nil, handler: {})
        var launches = 0
        app.airDrop = AirDropController(owner: app, openFinder: { launches += 1; return true }, makeService: { picker })
        let pane = app.active
        pane.navigate(to: dir)
        let defaults = UserDefaults.standard
        let collapsed = defaults.string(forKey: "sidebarCollapsed")
        let previous = defaults.object(forKey: AirDropController.sidebarKey)
        defaults.set("Devices,Cloud,Shared,Searches,Tags", forKey: "sidebarCollapsed")
        defaults.removeObject(forKey: AirDropController.sidebarKey)
        defer {
            defaults.set(collapsed, forKey: "sidebarCollapsed")
            defaults.set(previous, forKey: AirDropController.sidebarKey)
        }
        let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 332, height: 620),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        let host = NSHostingView(rootView: SidebarView(app: app).background(Color(nsColor: .windowBackgroundColor)))
        let source = FileDragTestSource(frame: NSRect(x: 242, y: 380, width: 50, height: 50))
        source.file = album
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 332, height: 620))
        host.frame = NSRect(x: 0, y: 0, width: 216, height: 620)
        content.addSubview(host)
        content.addSubview(source)
        window.contentView = content
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil; window.close() }
        func button() -> ToolbarHelpView? { try? toolbarItem("sidebar-airdrop", in: window, byID: true) }
        func target(_ view: NSView) -> AirDropDestination.Destination? {
            if let destination = view as? AirDropDestination.Destination { return destination }
            for child in view.subviews {
                if let destination = target(child) { return destination }
            }
            return nil
        }
        try await until("AirDrop available without network discovery") { window.isKeyWindow && button() != nil && !pane.loading }
        pane.selection = []
        try clickToolbarItem("sidebar-airdrop", in: window, byID: true)
        try await until("empty AirDrop opens nearby devices") { launches == 1 }
        try check(picker.requests.isEmpty && pane.currentURL == dir, "browsing devices leaves the active location alone")
        pane.selection = [notes, album, photo]
        try clickToolbarItem("sidebar-airdrop", in: window, byID: true)
        pane.selection = [notes]
        try await until("system picker receives selected items") { picker.requests.count == 1 }
        try check(Set(picker.requests[0]) == [notes, album] && launches == 1,
                  "AirDrop snapshots the selection and a selected folder covers its contents")
        // The native remote picker sometimes closes without a delegate call.
        guard let drop = target(host) else { throw FileOperationSafety.failure("Missing AirDrop destination") }
        let drag = PaneDraggingFixture()
        defer { drag.draggingPasteboard.releaseGlobally() }
        let favorites = app.favorites.urls
        drag.draggingPasteboard.writeObjects([photo, album] as [NSURL])
        try check(drop.draggingEntered(drag).isEmpty && !drop.performDragOperation(drag),
                  "AirDrop never accepts a move-only drag")
        drag.draggingSourceOperationMask = [.copy, .move]
        try check(drop.draggingEntered(drag) == .copy, "AirDrop requests a copy even on the same volume")
        if ProcessInfo.processInfo.environment["FILETILE_CAPTURE_SCREENSHOTS"] == "1" {
            try await Task.sleep(for: .milliseconds(280))
            snapshotLocalization(window, name: "airdrop-target-\(L10n.language)")
        }
        drop.draggingExited(drag)
        // As in the icon grid, Stage Manager can still be moving a key window.
        // Wait for the live row to receive screen events before starting a drag.
        func dropPoint() -> NSPoint? {
            guard let row = target(host) else { return nil }
            // SwiftUI can report the entire scroll viewport as the visible rect.
            let area = row.bounds.intersection(row.visibleRect)
            guard !area.isEmpty else { return nil }
            return row.convert(NSPoint(x: area.midX, y: area.midY), to: nil)
        }
        try await until("AirDrop target visible on screen") {
            guard window.isKeyWindow, let point = dropPoint() else { return false }
            return NSWindow.windowNumber(at: window.convertPoint(toScreen: point),
                                         belowWindowWithWindowNumber: 0) == window.windowNumber
        }
        try await Task.sleep(for: .milliseconds(350))
        guard let point = dropPoint() else { throw FileOperationSafety.failure("AirDrop row disappeared") }
        try await dragFile(source, in: window, to: point) { target(host)?.destination?.targeted == true }
        try await until("second share after cancelling") { picker.requests.count == 2 }
        try check(source.result == .copy && picker.requests.last == [album] && app.alert == nil && pane.selection == [notes]
                  && app.favorites.urls == favorites && contents(photo) == "fixture" && !app.transfers.hasActive,
                  "drop uses only the drag payload, preserves originals and selection, and never adds a favorite")
        picker.delegate?.sharingService?(picker, didFailToShareItems: [], error: CocoaError(.userCancelled))
        try check(app.alert == nil, "explicit cancellation is silent too")
        picker.available = false
        ToolCatalog.def("airdrop")?.run(app)
        try await until("unavailable service feedback") { app.alert != nil }
        try check(picker.requests.count == 2, "unsupported selections are not passed to the picker")
        app.alert = nil
        picker.available = true
        app.airDrop.send([notes, dir.appending(path: "Missing")])
        try await until("missing file feedback") { app.alert?.contains("Missing") == true }
        try check(picker.requests.count == 2, "missing items stop the entire batch")
        app.alert = nil
        app.airDrop.chooseItems()
        try await until("AirDrop file chooser") { window.attachedSheet is NSOpenPanel }
        let panel = window.attachedSheet as! NSOpenPanel
        try check(panel.canChooseDirectories && panel.canChooseFiles && panel.allowsMultipleSelection,
                  "AirDrop chooser accepts files and folders together")
        panel.cancel(nil)
        try await until("AirDrop chooser closed") { window.attachedSheet == nil }
        try check(picker.requests.count == 2 && pane.selection == [notes], "cancelling the file chooser keeps the original selection")
        defaults.set(false, forKey: AirDropController.sidebarKey)
        try await until("AirDrop hidden") { button() == nil }
        defaults.set(true, forKey: AirDropController.sidebarKey)
        try await until("AirDrop restored") { button() != nil }
        try check(SettingsView.Item.results(for: "AirDrop").flatMap(\.items) == [.airDrop]
                  && SettingsView.Item.results(for: "隔空投送").flatMap(\.items) == [.airDrop],
                  "AirDrop can be restored from both languages in Settings")
    }
}
