import AppKit
import SwiftUI

extension Regression {
    /// Opt-in visual fixtures; only the test host overrides accessibility settings.
    static func captureWorkspaceAppearance(app: AppModel, root: URL, window: NSWindow) async throws {
        let inbox = try folder(root, "Inbox"), library = try folder(root, "Library")
        let note = try file(inbox, "Design review — December.md")
        _ = try file(inbox, "Meeting notes.txt")
        _ = try folder(inbox, "Reference")
        _ = try folder(library, "Design")
        _ = try folder(library, "Photography")
        _ = try file(library, "Reading list.txt")
        app.activeIndex = 0
        app.groups[0].current.navigate(to: inbox)
        app.groups[1].current.navigate(to: library)
        app.favorites.insert([inbox, library], before: nil)
        app.toolbarModel.entries = ["sidebar", "backfwd", "flex", "hidden", "newFolder", "quickLook", "view", "search"].map { ToolbarEntry(kind: $0) }
        app.toolbarModel.showLabels = false
        app.sidebarVisibility = .all
        app.showInfo = true
        window.setContentSize(NSSize(width: 1240, height: 680))
        try await until("dual-pane appearance fixture loaded") { app.groups[0].current.items.contains { $0.url == note } }
        app.active.selection = [note]
        // Keep the WindowGroup hosting the test task alive while swapping preview environments.
        let preview = NSWindow(contentRect: window.frame, styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                               backing: .buffered, defer: false)
        preview.isReleasedWhenClosed = false
        preview.titleVisibility = .hidden
        preview.titlebarAppearsTransparent = true
        defer { preview.close() }
        let output = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        for (name, appearance, solid, contrast) in [
            ("light", NSAppearance.Name.aqua, false, ColorSchemeContrast.standard),
            ("labels", .aqua, false, .standard), ("dark", .darkAqua, false, .standard), ("reduced", .aqua, true, .standard),
            ("contrast", .accessibilityHighContrastDarkAqua, false, .increased)
        ] {
            app.toolbarModel.showLabels = name == "labels"
            preview.contentView = NSHostingView(rootView: ContentView(app: app)
                .environment(\._accessibilityReduceTransparency, solid)
                .environment(\._colorSchemeContrast, contrast))
            preview.appearance = NSAppearance(named: appearance)
            preview.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .milliseconds(400))
            let url = output.appendingPathComponent("workspace-glass-" + name + ".png")
            // WindowServer includes composited glass and vibrancy omitted from view.cacheDisplay.
            let capture = Process()
            capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-x", "-o", "-l", String(preview.windowNumber), url.path]
            try capture.run(); capture.waitUntilExit()
            try check(capture.terminationStatus == 0 && NSImage(contentsOf: url) != nil,
                      "captured real workspace in " + name + " appearance")
        }
    }
}
