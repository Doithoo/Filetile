import AppKit

extension Regression {
    static func galleryTests(window: NSWindow, app: AppModel, root: URL) async throws {
        window.makeKeyAndOrderFront(nil)
        let pane = app.active, other = app.groups.last!.current
        let directory = try folder(root, "Landscapes")
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "docs/images")
        let names = ["alpine", "daylight", "sky", "night", "daylight-fold", "midnight", "midnight-fold"]
        let photos = try names.enumerated().map { index, name in
            let dest = directory.appending(path: "0\(index + 1)  \(name.capitalized).webp")
            try fm.copyItem(at: sources.appending(path: "\(name).webp"), to: dest)
            return dest
        }
        let note = try file(directory, "Readme.txt")
        let original = pane.currentURL
        pane.navigate(to: directory)
        try await until("photos loaded") { !pane.loading && pane.items.count == photos.count + 1 }
        pane.selection = [photos[0]]
        func switchMode(_ key: String, _ code: UInt16, _ mode: PaneViewMode) async throws {
            try await Task.sleep(for: .milliseconds(160))
            let menus = NSApp.mainMenu?.items.compactMap(\.submenu) ?? []
            guard let command = menus.compactMap({ $0.item(withTitle: mode.title) }).first else {
                throw FileOperationSafety.failure("Missing View command: " + mode.title)
            }
            try check(command.keyEquivalent == key, "View command assigned: " + command.title)
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)!
            NSApp.sendEvent(event)
            try await until("switch via shortcut to " + mode.title) { pane.mode == mode }
            try check(other.mode == .list && other.selection.isEmpty, "view command stays in the active pane")
        }
        try await switchMode("1", 18, .icons)
        app.activate(other)
        try await Task.sleep(for: .milliseconds(180))
        let next = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: "1", charactersIgnoringModifiers: "1", isARepeat: false, keyCode: 18)!
        NSApp.sendEvent(next)
        try await until("shortcut tracks the newly active pane") { other.mode == .icons }
        other.mode = .list
        app.activate(pane)
        try await switchMode("4", 21, .gallery)
        try await Task.sleep(for: .milliseconds(420))
        try check(pane.selection == [photos[0]], "switching views keeps the selected photo")
        func arrow(_ right: Bool, extend: Bool = false) {
            let character = right ? "\u{f703}" : "\u{f702}"
            window.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: extend ? [.shift] : [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: character, charactersIgnoringModifiers: character, isARepeat: false, keyCode: right ? 124 : 123)!)
        }
        arrow(true)
        try await until("right arrow after switching views") { pane.selection == [photos[1]] }
        arrow(true, extend: true)
        try await until("shift-right selects a range") { pane.selection == [photos[1], photos[2]] }
        arrow(false, extend: true)
        try await until("shift-left contracts a range") { pane.selection == [photos[1]] }
        func strip(_ view: NSView) -> IconFileDropView? {
            if let surface = view as? IconFileDropView, surface.menuFrames.count > 1 { return surface }
            return view.subviews.lazy.compactMap(strip).first
        }
        func clickPhoto(_ url: URL, flags: NSEvent.ModifierFlags = []) throws {
            guard let host = window.contentView, let strip = strip(host),
                  let rect = strip.menuFrames.first(where: { $0.key.url == url })?.value else {
                throw FileOperationSafety.failure("Missing gallery thumbnail")
            }
            let point = strip.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                NSApp.sendEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: flags,
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!)
            }
        }
        try clickPhoto(photos[2])
        try await until("click a thumbnail") { pane.selection == [photos[2]] }
        try clickPhoto(photos[0], flags: .command)
        try await Task.sleep(for: .milliseconds(350))
        try check(pane.selection == [photos[0], photos[2]], "Command-click selection: " + pane.selection.map(\.lastPathComponent).sorted().joined(separator: ", "))
        try clickPhoto(photos[2], flags: .command)
        try await until("Command-click removes just one photo") { pane.selection == [photos[0]] }
        if CommandLine.arguments.contains("--capture-gallery") {
            pane.selection = [photos[0]]
            app.showInfo = false
            app.toolbarModel.restoreDefaults()
            app.toolbarModel.showLabels = false
            other.navigate(to: directory)
            app.layout = app.layout.resizing(app.layout.id, ratio: 0.62)
            window.setContentSize(NSSize(width: 1220, height: 690))
            for (style, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
                NSApp.appearance = NSAppearance(named: style)
                window.appearance = NSAppearance(named: style)
                try await Task.sleep(for: .milliseconds(850))
                let out = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
                let capture = Process()
                capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                capture.arguments = ["-x", "-o", "-l", String(window.windowNumber), out.appending(path: "gallery-" + suffix + ".png").path]
                try capture.run(); capture.waitUntilExit()
                try check(capture.terminationStatus == 0, "capture gallery " + suffix)
            }
            return
        }
        pane.selection = [note]
        try await Task.sleep(for: .milliseconds(150))
        arrow(true)
        try check(pane.selection == [note], "right arrow stops at the last item")
        arrow(false)
        try await until("move back from a document") { pane.selection == [photos.last!] }
        pane.navigate(to: original)
        try await until("new folder starts in list") { !pane.loading && pane.mode == .list }
        pane.goBack()
        try await until("gallery history restores exact selection") { !pane.loading && pane.mode == .gallery && pane.selection == [photos.last!] }
        let restored = try JSONDecoder().decode(PaneSnapshot.self, from: JSONEncoder().encode(PaneSnapshot(pane))).makePane()
        defer { restored.stop() }
        try check(restored.mode == .gallery, "session restores gallery")
        restored.navigate(to: original)
        restored.mode = .icons
        restored.navigate(to: directory)
        try check(restored.mode == .gallery, "remember two different folder modes")
        let tabs = PaneGroup(tabs: [PaneModel(url: original), restored])
        tabs.close(at: 1)
        tabs.reopen()
        defer { tabs.tabs.forEach { $0.stop() } }
        try check(tabs.current.mode == .gallery, "reopening a closed tab restores its gallery")
        tabs.current.navigate(to: original)
        try check(tabs.current.mode == .icons, "reopened tab remembers its other folders too")
        try await switchMode("2", 19, .list)
        try check(restored.mode == .gallery && pane.viewModes.isEmpty, "reset to list only clears this tab's override")
        pane.navigate(to: original)
        try await until("restore navigation fixture") { !pane.loading }
    }
}
