import SwiftUI
import AppKit

extension Regression {
    static func toolbarSceneTests(app: AppModel, window: NSWindow) async throws {
        let original = app.toolbarModel.entries
        defer { app.showCustomize = false; app.toolbarModel.replace(original) }
        app.showCustomize = true
        guard let draft = app.toolbarDraft, let info = original.first(where: { $0.kind == "info" }),
              let path = original.first(where: { $0.kind == "copyPath" }),
              let next = ToolbarPlacement.join(info.id, before: false).applying(path, to: original) else {
            throw FileOperationSafety.failure("Missing toolbar editor fixture")
        }
        draft.replace(next)
        try await Task.sleep(for: .milliseconds(300))
        func shortcut(_ redo: Bool) {
            let key = redo ? "Z" : "z"
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: redo ? [.command, .shift] : .command,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 6)!
            NSApp.sendEvent(event)
        }
        shortcut(false)
        try check(draft.entries == original, "Command-Z reaches the toolbar editor")
        try await until("editor undo without changing the workspace") { draft.entries == original && draft.canRedo }
        try await Task.sleep(for: .milliseconds(120))
        shortcut(true)
        try check(draft.entries == next, "Shift-Command-Z reaches the toolbar editor")
        try await until("editor redo") { draft.entries == next && app.toolbarModel.entries == original }
        try clickToolbarItem("toolbar-editor-done", in: window, byID: true)
        try await until("commit toolbar layout") { !app.showCustomize && app.toolbarModel.entries == next }
        try await Task.sleep(for: .milliseconds(180))
        app.showCustomize = true
        try check(app.toolbarDraft?.entries == next && app.toolbarDraft?.canUndo == false,
                  "Done saves the new group and reopening starts fresh history")
    }

    static func toolbarGroupingTests() throws {
        let suite = "Filetile.Toolbar." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let old = ["hidden", "info", "copyPath", "terminal", "move", "trash", "customize", "view", "search"]
            .map { ToolbarEntry(kind: $0) }
        defaults.set(try JSONEncoder().encode(old), forKey: "toolbar.entries.v1")
        defaults.set(false, forKey: "toolbar.showLabels.v1")
        let model = ToolbarModel(defaults: defaults)
        let draft = ToolbarModel(draftOf: model)
        func runs() -> [[String]] { ToolbarRun.make(draft.entries).map { $0.entries.map(\.kind) } }
        func place(_ source: String, _ action: ToolbarPlacement) throws {
            guard let item = draft.entries.first(where: { $0.kind == source }),
                  let next = action.applying(item, to: draft.entries) else {
                throw FileOperationSafety.failure("Failed to place \(source)")
            }
            draft.replace(next)
        }
        try check(runs().prefix(3) == [["hidden", "info"], ["copyPath", "terminal"], ["move", "trash"]],
                  "existing toolbar preferences group automatically")
        try place("copyPath", .join(old[1].id, before: false))
        try place("trash", .beside(old[4].id, after: true))
        try check(runs().prefix(4) == [["hidden", "info", "copyPath"], ["terminal"], ["move"], ["trash"]]
                  && draft.entries.map(\.id) == old.map(\.id), "combine unrelated buttons and split adjacent relatives without a spacer")
        draft.undo()
        try check(runs()[2] == ["move", "trash"] && draft.canRedo, "undo restores the original group")
        draft.redo()
        draft.replace(draft.entries, labels: true)
        try check(ToolbarModel(defaults: defaults).entries == old && !model.showLabels,
                  "customization, preview, undo and redo never write the live layout")
        model.apply(draft)
        let saved = ToolbarModel(defaults: defaults)
        try check(saved.entries == draft.entries && saved.showLabels, "manual overrides and caption preference survive relaunch")
        let next = ToolbarModel(draftOf: saved)
        next.replace(next.entries, labels: false)
        try check(ToolbarRun.make(next.entries).map { $0.entries.map(\.kind) } == runs(), "icon-only restores the saved groups")
        try place("copyPath", .join(old[0].id, before: true))
        try check(runs()[0] == ["copyPath", "hidden", "info"], "move within a custom group without losing members")
        try place("info", .join(old[6].id, before: true))
        try check(runs().first == ["copyPath", "hidden"] && runs()[4] == ["info", "customize"],
                  "moving a member leaves the other members together")
        try place("move", .join(old[6].id, before: false))
        try place("trash", .join(old[4].id, before: false))
        try place("terminal", .join(old[5].id, before: false))
        let five = ToolbarRun.make(draft.entries)[1]
        try check(five.entries.count == 5 && ToolbarPlacement.join(five.id, before: true)
            .applying(draft.entries[0], to: draft.entries) == nil, "a sixth button cannot enter a group")
        try place("terminal", .join(five.id, before: true))
        try check(runs()[1] == ["terminal", "info", "customize", "move", "trash"], "a full group remains reorderable")
        for kind in ToolCatalog.special.keys {
            let target = ToolbarEntry(kind: kind)
            let join = ToolbarPlacement.join(target.id, before: true)
            try check(join.applying(old[0], to: [old[0], target]) == nil &&
                      ToolbarPlacement.join(old[0].id, before: true).applying(target, to: [old[0], target]) == nil,
                      "dedicated control never joins an action group: " + kind)
        }

        for labels in [true, false] {
            for scale in UIScale.factors {
                let metrics = ToolbarMetrics(scale: scale, showsLabels: labels)
                let small = ToolbarLayout(entries: draft.entries, metrics: metrics, available: 420 * scale, expanded: true)
                let large = ToolbarLayout(entries: draft.entries, metrics: metrics, available: 900 * scale, expanded: false)
                let all = small.visible.flatMap(\.entries) + small.hidden
                try check(Set(all) == Set(draft.entries) && all.count == draft.entries.count &&
                          large.visible.map { $0.entries.map(\.kind) } == runs(),
                          "narrow search and resizing preserve manual overrides, captions \(labels), scale \(scale)")
            }
        }
        try place("move", .dissolve)
        try check(runs().dropFirst().allSatisfy { $0.count == 1 }, "dissolving one group keeps even related members apart")
        let order = draft.entries.map(\.id)
        draft.restoreAutomaticGroups()
        try check(draft.entries.map(\.id) == order && runs().contains(["move", "trash"]) && draft.showLabels,
                  "resetting automatic groups preserves the edited order and captions")
    }

    static func toolbarEditorTests() async throws {
        let app = AppModel()
        defer { app.stop() }
        app.toolbarModel.entries = ["backfwd", "flex", "hidden", "info", "copyPath", "terminal", "move", "trash", "customize", "view", "search"]
            .map { ToolbarEntry(kind: $0) }
        app.toolbarModel.showLabels = false
        let original = app.toolbarModel.entries
        app.showCustomize = true
        guard let draft = app.toolbarDraft else { throw FileOperationSafety.failure("Editor did not open") }
        let window = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 880, height: 650),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: CustomizeSheet(app: app, model: draft)
            .background(Color(nsColor: .windowBackgroundColor)))
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .milliseconds(200))
        func handles(_ view: NSView) -> [ToolbarEditorHandle] {
            if let handle = view as? ToolbarEditorHandle { return [handle] }
            return view.subviews.flatMap(handles)
        }

        func member(_ kind: String) throws -> ToolbarEditorHandle {
            host.layoutSubtreeIfNeeded()
            guard let handle = handles(host).first(where: {
                if case .member = $0.area.zone { return $0.kind == kind && !$0.visibleRect.isEmpty }
                return false
            }) else { throw FileOperationSafety.failure("Missing editor button: \(kind)") }
            return handle
        }
        let source = try member("copyPath"), target = try member("info")
        let center = target.convert(NSPoint(x: target.bounds.midX, y: target.bounds.midY), to: nil)
        try check(host.hitTest(center) === target, "the visible icon accepts pointer events")
        let info = PaneDraggingFixture()
        info.draggingSource = source
        info.draggingLocation = center
        _ = source.startDrag()
        try check(target.draggingEntered(info) == .move && target.area.preview.entries != nil && draft.entries == original,
                  "hovering over an action previews without committing the change")
        target.draggingExited(info)
        try check(target.area.preview.entries == nil && draft.entries == original, "leaving the target cancels preview")
        try check(target.performDragOperation(info) && ToolbarRun.make(draft.entries)[2].entries.count == 3,
                  "the native drop handler forms a three-button group")
        try await Task.sleep(for: .milliseconds(220))
        let middle = try member("info")
        guard case let .member(run, item, _) = middle.area.zone else {
            throw FileOperationSafety.failure("Missing group menu")
        }
        let menu = middle.actions(for: item, in: run)
        let index = menu.indexOfItem(withTitle: L10n.tr("Show Separately"))
        try check(index >= 0 && menu.items[index].isEnabled, "a grouped button exposes a split action")
        menu.performActionForItem(at: index)
        try check(ToolbarRun.make(draft.entries)[2].entries.map(\.kind) == ["hidden", "copyPath"],
                  "using the menu on a middle button leaves its neighbors together")
        draft.undo()
        if CommandLine.arguments.contains("--toolbar-groups-only") {
            snapshotLocalization(window, name: "toolbar-groups")
            window.appearance = NSAppearance(named: .darkAqua)
            window.setContentSize(NSSize(width: 640, height: 510))
            try await Task.sleep(for: .milliseconds(200))
            snapshotLocalization(window, name: "toolbar-groups-dark")
        }
        let trash = try member("trash")
        info.draggingSource = trash
        _ = trash.startDrag()
        info.draggingLocation = trash.convert(NSPoint(x: trash.bounds.maxX - 3, y: trash.bounds.midY), to: nil)
        try check(trash.performDragOperation(info) && ToolbarRun.make(draft.entries)[4].entries.count == 1,
                  "dropping on an outer gap detaches a button even when the order is unchanged")
        app.showCustomize = false
        app.showCustomize = true
        try check(app.toolbarDraft?.entries == original && app.toolbarDraft?.canUndo == false,
                  "closing the editor discards staged changes and its history")
    }
}
