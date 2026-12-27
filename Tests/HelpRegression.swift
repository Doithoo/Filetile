import SwiftUI
import AppKit

extension Regression {
    static func firstRunScene(app: AppModel, root: URL) async throws {
        let guide = GettingStarted.shared
        NSApp.activate(ignoringOtherApps: true)
        try await until("automatic Quick Start at launch") { guide.window?.isKeyWindow == true }
        guard let tour = guide.window else { throw FileOperationSafety.failure("Tour missing") }
        func key(_ characters: String, _ code: UInt16) {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: tour.windowNumber,
                context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!
            NSApp.sendEvent(event)
        }
        key("\r", 36)
        try await until("Return advances the tour") { guide.page == .panes }
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            try await until("split menu appears before the second pane") {
                guide.tour.frame.overlay == .menu(.vertical, highlighted: false)
            }
            guide.tour.playOrPause()
            try await Task.sleep(for: .milliseconds(950))
            try check(guide.tour.frame.layout == .downloads && guide.tour.index == 1,
                      "paused demo keeps the menu open beyond its normal hold time")
            guide.tour.playOrPause()
            try await until("resume highlights the actual split command") {
                guide.tour.frame.overlay == .menu(.vertical, highlighted: true)
            }
        }
        key("\u{F702}", 123)
        try await until("Left arrow revisits the welcome page") { guide.page == .welcome }
        key("\u{1B}", 53)
        try await until("Esc skips the tour and releases focus") { guide.window == nil && NSApp.keyWindow != nil }
        try check(!tour.isVisible && !guide.welcomePending, "skipping returns to a usable workspace")
        try await until("dual-pane hint") { guide.tip == .split }
        let a = try file(root, "one.jpg"), b = try file(root, "two.jpg")
        try await until("sample files loaded") { app.active.items.contains { $0.url == b } }
        app.active.selection = [a]
        try await until("preview hint") { guide.tip == .preview }
        app.active.selection = [a, b]
        try await until("rename hint") { guide.tip == .rename }
        app.activateGlobalSearch()
        try await until("search hint") { guide.tip == .search }
        app.globalSearch.dismiss()
        app.sidebarVisibility = .all
        app.dropStack = [a]
        try await until("drop stack hint") { guide.tip == .stack }
        let drag = FileDropSession()
        drag.preview(.folder(root), operation: .copy, in: app.active, spring: false)
        try await until("folder drag hint") { guide.tip == .drag }
        drag.clear(app.active)
        try await until("end drag clears tip") { guide.tip == nil }
        try check(contents(a) == "fixture" && contents(b) == "fixture", "all six hints follow the active workspace without changing files")
    }

    static func gettingStartedTests() async throws {
        try tourExamples()
        let suite = "onboarding-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let capture = CommandLine.arguments.contains("--capture-tour")
        if capture {
            let bundle = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appending(path: "Filetile.app")
            if let icon = NSImage(contentsOf: bundle.appending(path: "Contents/Resources/Filetile.icns")) {
                NSApp.applicationIconImage = icon
            }
        }
        let first = GettingStarted(defaults: defaults)
        first.prepareLaunch()
        first.showIfNeeded()
        defer { first.close() }
        guard let window = first.window else { throw FileOperationSafety.failure("Missing welcome window") }
        first.showIfNeeded()
        first.show()
        try check(first.window === window && window.isVisible && window.styleMask.contains(.closable)
                  && first.page == .welcome && first.tipsEnabled, "fresh install shows exactly one closable tour")
        try check(defaults.string(forKey: "sidebarCollapsed") == "Shared",
                  "discovery waits for the first expansion of Shared")
        let a = UUID(), b = UUID()
        first.offer(.split, in: a)
        try check(first.tip == nil, "a welcome window blocks hints without using them up")
        for page in WelcomePage.allCases {
            try check(first.page == page, "welcome advances to " + page.title)
            if capture {
                window.appearance = NSAppearance(named: page.rawValue % 2 == 1 ? .darkAqua : .aqua)
                for index in first.tour.frames.indices {
                    first.tour.seek(index)
                    try await Task.sleep(for: .milliseconds(index == 0 ? 440 : 160))
                    snapshotLocalization(window, name: "tour-\(L10n.language)-\(page.rawValue)-\(index)")
                }
            }
            first.advance()
        }
        try check(!window.isVisible && first.window == nil, "Get Started closes and releases the native tour")
        first.offer(.split, in: a)
        first.offer(.rename, in: b)
        first.dismissTip(in: b)
        try check(first.tip == .split && first.owner == a, "an inactive window cannot replace or dismiss a visible tip")
        first.dismissTip(in: a)
        first.offer(.rename, in: b)
        try check(first.tip == .rename, "a previously blocked suggestion remains available")
        first.learned(.rename)
        first.learned(.preview)
        let again = GettingStarted(defaults: defaults)
        again.prepareLaunch()
        again.showIfNeeded()
        try check(again.window == nil && again.tipsEnabled, "normal launches and updates do not replay the tour")
        for tip in [WorkspaceTip.preview, .split, .rename] {
            again.offer(tip, in: b)
            try check(again.tip == nil, "learned and displayed topics stay silent: \(tip.rawValue)")
        }
        again.offer(.search, in: b)
        again.tipsEnabled = false
        try check(again.tip == nil && !GettingStarted(defaults: defaults).tipsEnabled, "turning off tips takes effect immediately and persists")
        again.show()
        again.window?.performClose(nil)
        again.showIfNeeded()
        try check(again.window == nil && !again.tipsEnabled, "replay and skip do not reset preferences or schedule another tour")
        for key in ["workspace.last", "actionsHintShown", "folderAccessAsked", "hadFullDiskAccess", "session"] {
            defaults.removePersistentDomain(forName: suite)
            defaults.set(true, forKey: key)
            let existing = GettingStarted(defaults: defaults)
            existing.prepareLaunch()
            try check(!existing.welcomePending && !existing.tipsEnabled && defaults.object(forKey: "sidebarCollapsed") == nil,
                      "upgrade preserves sidebar and skips teaching when \(key) already exists")
        }
        try check(FolderAccess.isReadDenied(CocoaError(.fileReadNoPermission))
                  && FolderAccess.isReadDenied(POSIXError(.EPERM))
                  && !FolderAccess.isReadDenied(CocoaError(.fileReadNoSuchFile)), "only genuine read denials offer privacy settings")
    }

    private static func tourExamples() throws {
        let copy = TourFrame.story(.copy)
        let stack = TourFrame.story(.stack)
        for frames in [copy, stack] {
            guard let drop = frames.firstIndex(where: { $0.pointer == .destination && !$0.drag.isEmpty }),
                  drop + 1 < frames.count else { throw FileOperationSafety.failure("Missing drop") }
            let drag = frames[drop], after = frames[drop + 1]
            try check(drag.key == "⌥" && FileDrop.operation(sameVolume: true, flags: .option, allowed: [.copy, .move]) == .copy
                      && Set(after.album) == Set(drag.album + drag.drag) && after.source == drag.source,
                      "Option-drag adds the indicated photos without removing the source")
        }
        try check(stack.first?.album == copy.last?.album && stack.last?.album == TourFrame.story(.preview).first?.album
                  && stack.last?.collected.count == 2 && stack.contains { $0.layout == .pictures && $0.collected.count == 1 },
                  "Drop Stack joins two folders and continues the copy example")
        let preview = WelcomePlayback(.preview)
        preview.seek(1)
        try check(preview.paused && preview.frame.overlay == .preview && preview.frame.selected == ["Lake.jpg"],
                  "manual step shows the selected photo")
        preview.seek(2)
        try check(preview.frame.overlay == nil && preview.frame.key == L10n.tr("Space bar"),
                  "the second Space closes Quick Look")
        preview.seek(preview.frames.count - 1)
        preview.playOrPause()
        try check(!preview.paused && preview.index == 0 && preview.frame.overlay == nil,
                  "replay returns to the original selection")
        let dir = try folder(fm.temporaryDirectory, UUID().uuidString)
        defer { try? fm.removeItem(at: dir) }
        let sources = try TourFrame.photos.map { try file(dir, $0) }
        var rules = BatchRenameRules()
        rules.name = "Trip-[C]"
        let result = try rules.preview(RenameSession(sources))
        try check(result.canApply && result.rows.map(\.name) == TourFrame.story(.rename).last?.album
                  && result.rows.map(\.name) == TourFrame.story(.search).last?.source,
                  "rename demo and search result match the real batch rename preview")
    }

    static func helpTests() async throws {
        try await gettingStartedTests()
        let suite = "counts-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var requests: [URLRequest] = []
        let counts = UsageCounts(defaults: defaults) { requests.append($0) }
        let now = Date(timeIntervalSince1970: 19000 * 86400)
        counts.recordActivation(now: now)
        try check(requests.isEmpty, "usage reporting requires consent")
        counts.setEnabled(true, now: now)
        counts.setEnabled(false)
        counts.recordActivation(now: now.addingTimeInterval(86400))
        try check(requests.count == 1, "opting out stops reporting")
        counts.setEnabled(true, now: now)
        let reopened = UsageCounts(defaults: defaults) { requests.append($0) }
        for day in [0, 2, 7, 7, 8, 30, 31] {
            reopened.recordActivation(now: now.addingTimeInterval(Double(day * 86400)))
        }
        try check(requests.map { $0.url?.lastPathComponent.split(separator: "-")[2] } == ["first","active","return7","active","return30","active"]
                  && requests.allSatisfy { $0.httpMethod == "POST" && $0.url?.scheme == "https"
                      && $0.url?.query == nil && $0.httpBody == nil },
                  "daily requests contain only fixed events and survive app restarts")
        let state = HelpState()
        state.query = "  EXPAND  "
        try check(state.topics.contains { $0.title == "Expand folders in place" }, "offline help search ignores case and surrounding spaces")
        state.query = "Full Disk Access"
        try check(state.topics.count == 1 && state.topics[0].title == "Trash and folder access", "help search finds access troubleshooting within topic text")
        state.query = "no-such-help-topic-123"
        try check(state.topics.isEmpty && state.shortcutGroups.isEmpty, "help search exposes an empty result instead of unrelated content")
        state.query = ""
        try check(state.shortcutGroups.flatMap(\.entries).count == Shortcuts.groups.flatMap(\.entries).count,
                  "help includes every existing shortcut without the compact panel's row limit")
        state.query = "Quick Look"
        try check(state.shortcutGroups.count == 1 && state.shortcutGroups[0].entries.first?.keys == "Space", "shortcut search reuses the production shortcut reference")
        for link in SupportLink.allCases {
            var opened: URL?
            let success = link.open { opened = $0; return true }
            guard let url = opened, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw FileOperationSafety.failure("Support action did not open a URL")
            }
            if link == .review {
                try check(success && url.scheme == "https" && url.host == "doithoo.github.io"
                          && url.path.hasPrefix("/Filetile") && url.fragment == "feedback", "review opens the website form")
                continue
            }
            try check(success && url.scheme == "https" && url.host == "github.com" && components.path.hasPrefix("/Doithoo/Filetile"),
                      "\(link.title) opens this product's independent HTTPS repository")
            if link == .issue || link == .suggestion {
                let body = components.queryItems?.first { $0.name == "body" }?.value ?? ""
                try check(components.path.hasSuffix("/issues/new") && body.contains(SupportLink.appInformation)
                          && body.contains("\n") && !body.contains(NSHomeDirectory()) && !body.contains(rootPathForHelpTest),
                          "feedback action creates an editable draft with versions and no private paths")
            }
        }
        try check(!SupportLink.issue.open { _ in false }, "failure to launch a browser is reported to the caller")
        let center = HelpCenter.shared
        defer { center.window?.close() }
        center.show()
        guard let window = center.window else { throw FileOperationSafety.failure("Help window missing") }
        try await Task.sleep(for: .milliseconds(200))
        try check(window.isVisible && window.styleMask.contains(.titled) && window.styleMask.contains(.resizable), "help opens in a native titled resizable window without a workspace")
        center.state.query = "stale search"
        center.show(.shortcuts)
        try check(center.window === window && center.state.page == .shortcuts && center.state.query.isEmpty, "shortcuts reuses the help window and clears an old search")
        window.close()
        center.show(.guide)
        try check(center.window === window && window.isVisible && center.state.page == .guide, "closing and reopening help restores the same usable window")
        try await Task.sleep(for: .milliseconds(150))
        snapshotHelp(window, name: "help-guide")
        center.show(.shortcuts)
        try await Task.sleep(for: .milliseconds(100))
        snapshotHelp(window, name: "help-shortcuts")
        center.state.query = "no-such-help-topic-123"
        try await Task.sleep(for: .milliseconds(100))
        snapshotHelp(window, name: "help-no-results")
    }

    private static let rootPathForHelpTest = "/Applications/Filetile.app"

    static func helpMenuTests(workspace: NSWindow) async throws {
        guard let menu = NSApp.mainMenu?.items.first(where: { $0.title == "Help" })?.submenu else {
            throw FileOperationSafety.failure("Missing native Help menu")
        }
        menu.update()
        let titles = menu.items.map(\.title)
        let expected = ["Quick Start…", "Filetile Help", "Keyboard Shortcuts"] + SupportLink.allCases.map(\.title)
        try check(expected.allSatisfy(titles.contains), "native Help menu contains guide, shortcuts, feedback, suggestions, release notes and project links")
        try check(menu.items.filter { $0.title == "Filetile Help" }.count == 1
                  && !menu.items.contains { $0.action == NSSelectorFromString("showHelp:") },
                  "custom help replaces the unavailable system Help Book action")
        guard let index = menu.items.firstIndex(where: { $0.title == "Filetile Help" }) else {
            throw FileOperationSafety.failure("Missing guide action")
        }
        menu.performActionForItem(at: index)
        try await until("Help menu opens window") { HelpCenter.shared.window?.isVisible == true }
        try check(HelpCenter.shared.state.page == .guide && NSApp.modalWindow == nil, "real menu action opens the offline guide without an unavailable-help alert")
        if let shortcuts = menu.items.firstIndex(where: { $0.title == "Keyboard Shortcuts" }) {
            menu.performActionForItem(at: shortcuts)
        }
        try await until("Help shortcuts action") { HelpCenter.shared.state.page == .shortcuts }
        try check(HelpCenter.shared.window?.isVisible == true, "Help shortcuts action works while the help window has focus")
        HelpCenter.shared.window?.close()
        workspace.orderOut(nil)
        defer { HelpCenter.shared.window?.close(); workspace.makeKeyAndOrderFront(nil) }
        try await Task.sleep(for: .milliseconds(100))
        menu.update()
        menu.performActionForItem(at: index)
        try await until("Help without workspace") { HelpCenter.shared.window?.isVisible == true }
        try check(!workspace.isVisible && HelpCenter.shared.state.page == .guide, "Help menu remains functional without a visible workspace")
        if let replay = menu.items.firstIndex(where: { $0.title == "Quick Start…" }) {
            menu.performActionForItem(at: replay)
            try await until("Quick Start from Help") { GettingStarted.shared.window?.isVisible == true }
            GettingStarted.shared.close()
        }
    }

    private static func snapshotHelp(_ window: NSWindow, name: String) {
        guard let view = window.contentView else { return }
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let url = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appending(path: name + ".png")
        try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
