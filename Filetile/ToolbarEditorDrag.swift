import AppKit
import SwiftUI

/// AppKit can consume Undo before SwiftUI updates the Edit menu. Scope the
/// shortcuts to this visible editor and its own window, never another scene.
struct ToolbarEditorShortcuts: NSViewRepresentable {
    let app: AppModel

    final class Monitor: NSView {
        var token: Any?
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> Monitor {
        let view = Monitor()
        view.token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak view, weak app] event in
            guard let window = view?.window, event.window === window, window.isKeyWindow,
                  let draft = app?.toolbarDraft, event.charactersIgnoringModifiers?.lowercased() == "z"
            else { return event }
            switch event.modifierFlags.intersection([.command, .control, .option, .shift]) {
            case .command: draft.undo()
            case [.command, .shift]: draft.redo()
            default: return event
            }
            return nil
        }
        return view
    }
    func updateNSView(_ view: Monitor, context: Context) {}
    static func dismantleNSView(_ view: Monitor, coordinator: ()) {
        if let token = view.token { NSEvent.removeMonitor(token) }
    }
}

/// Only the editor owns the hover proposal. The draft changes once, on drop.
@Observable
final class ToolbarDropPreview {
    private(set) var destination: ToolbarPlacement?
    private(set) var entries: [ToolbarEntry]?
    private(set) var full = false

    func update(_ destination: ToolbarPlacement?, item: ToolbarEntry, model: ToolbarModel) {
        guard self.destination != destination else { return }
        self.destination = destination
        entries = destination?.applying(item, to: model.entries)
        if case let .join(target, _) = destination {
            full = ToolbarRun.make(model.entries).contains {
                $0.entries.count == ToolbarRun.limit && !$0.entries.contains(item)
                    && $0.entries.contains { $0.id == target }
            }
        } else { full = false }
    }

    func clear() {
        destination = nil
        entries = nil
        full = false
    }
}

struct ToolbarEditorHitArea: NSViewRepresentable {
    enum Zone {
        case palette(String), member(ToolbarRun, ToolbarEntry, CGFloat), end, remove
    }

    let zone: Zone
    let model: ToolbarModel
    let preview: ToolbarDropPreview

    func makeNSView(context: Context) -> ToolbarEditorHandle { ToolbarEditorHandle() }
    func updateNSView(_ view: ToolbarEditorHandle, context: Context) {
        view.area = self
    }
}

/// Native drag sessions give the palette and the strip a common cancellation
/// path, including Esc and drops outside the panel. No external text is accepted.
final class ToolbarEditorHandle: NSView, NSDraggingSource {
    private static let type = NSPasteboard.PasteboardType("com.doithoo.Filetile.toolbar")
    private var origin: NSPoint?
    private(set) var dragged: ToolbarEntry?
    var area: ToolbarEditorHitArea! {
        didSet {
            guard let kind else { return }
            let title = ToolCatalog.title(kind)
            if toolTip != title { toolTip = title }
            setAccessibilityElement(true)
            setAccessibilityRole(.button)
            setAccessibilityLabel(title)
        }
    }
    var kind: String? {
        switch area.zone {
        case .palette(let kind): return kind
        case .member(_, let item, _): return item.kind
        default: return nil
        }
    }
    override var mouseDownCanMoveWindow: Bool { false }
    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([Self.type])
    }
    required init?(coder: NSCoder) { nil }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        origin = event.locationInWindow
    }

    override func mouseUp(with event: NSEvent) {
        guard origin != nil else { return }
        origin = nil
        if bounds.contains(convert(event.locationInWindow, from: nil)) { activate() }
    }

    override func rightMouseDown(with event: NSEvent) {
        if case .member = area.zone { activate() }
    }

    override func accessibilityPerformPress() -> Bool { activate(); return true }

    private func activate() {
        switch area.zone {
        case .palette(let id): area.model.toggle(id)
        case .member(let run, let item, _):
            let menu = actions(for: item, in: run)
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -2), in: self)
        default: break
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let origin, hypot(event.locationInWindow.x - origin.x, event.locationInWindow.y - origin.y) >= 4 else { return }
        self.origin = nil
        guard let source = startDrag() else { return }
        let payload = NSPasteboardItem()
        payload.setString(source.id.uuidString, forType: Self.type)
        let drag = NSDraggingItem(pasteboardWriter: payload)
        let symbol = ToolCatalog.symbol(source.kind)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "square.dashed", accessibilityDescription: nil)!
        let p = convert(event.locationInWindow, from: nil)
        let w = 24 * image.size.width / max(1, image.size.height)
        drag.setDraggingFrame(NSRect(x: p.x - w / 2, y: p.y - 12, width: w, height: 24), contents: image)
        beginDraggingSession(with: [drag], event: event, source: self).animatesToStartingPositionsOnCancelOrFail = true
    }

    func startDrag() -> ToolbarEntry? {
        switch area.zone {
        case .palette(let kind):
            dragged = area.model.entries.first { $0.kind == kind && kind != "space" && kind != "flex" }
                ?? ToolbarEntry(kind: kind)
        case .member(_, let item, _): dragged = item
        default: return nil
        }
        return dragged
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .move : []
    }
    func ignoreModifierKeys(for session: NSDraggingSession) -> Bool { true }
    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragged = nil
        area.preview.clear()
    }

    private func propose(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let handle = sender.draggingSource as? ToolbarEditorHandle, handle.area.model === area.model,
              let item = handle.dragged else { return [] }
        let target: ToolbarPlacement?
        switch area.zone {
        case .palette, .remove:
            guard case .member = handle.area.zone else { area.preview.clear(); return [] }
            target = .remove
        case .end: target = .end
        case .member(let run, let entry, let edge):
            let x = convert(sender.draggingLocation, from: nil).x
            target = run.destination(for: item, over: entry, x: x, width: bounds.width, edge: edge)
        }
        area.preview.update(target, item: item, model: area.model)
        return area.preview.entries != nil ? .move : []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { propose(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { propose(sender) }
    override func draggingExited(_ sender: NSDraggingInfo?) { area.preview.clear() }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { area.preview.clear() }
        guard propose(sender) == .move, let next = area.preview.entries else { return false }
        area.model.replace(next)
        return true
    }

    func actions(for item: ToolbarEntry, in run: ToolbarRun) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let groups = ToolbarRun.make(area.model.entries)
        guard let i = groups.firstIndex(where: { $0.id == run.id }),
              let j = run.entries.firstIndex(of: item) else { return menu }
        func add(_ title: String, _ symbol: String, _ action: ToolbarPlacement) {
            let option = NSMenuItem(title: title, action: #selector(choose(_:)), keyEquivalent: "")
            option.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            option.representedObject = action
            option.target = self
            option.isEnabled = action.applying(item, to: area.model.entries) != nil
            menu.addItem(option)
        }
        if item.canGroup {
            if i > 0, let left = groups[i - 1].entries.last, left.canGroup {
                add(L10n.tr("Group with Left"), "chevron.left", .join(left.id, before: false))
            }
            if i + 1 < groups.count, groups[i + 1].first.canGroup {
                add(L10n.tr("Group with Right"), "chevron.right", .join(groups[i + 1].id, before: true))
            }
            if run.entries.count > 1 {
                add(L10n.tr("Show Separately"), "circle", .beside(run.id, after: j > 0))
                if run.entries.count > 2 {
                    add(L10n.tr("Ungroup All in Group"), "arrow.left.and.right", .dissolve)
                }
            }
        }
        if menu.items.count > 0 { menu.addItem(.separator()) }
        if j > 0 {
            add(L10n.tr("Move Left"), "arrow.left", .join(run.entries[j - 1].id, before: true))
        } else if i > 0 {
            add(L10n.tr("Move Left"), "arrow.left", .beside(groups[i - 1].id, after: false))
        }
        if j + 1 < run.entries.count {
            add(L10n.tr("Move Right"), "arrow.right", .join(run.entries[j + 1].id, before: false))
        } else if i + 1 < groups.count {
            add(L10n.tr("Move Right"), "arrow.right", .beside(groups[i + 1].id, after: true))
        }
        if menu.items.last?.isSeparatorItem == false { menu.addItem(.separator()) }
        add(L10n.tr("Remove from Toolbar"), "minus.circle", .remove)
        return menu
    }

    @objc private func choose(_ sender: NSMenuItem) {
        guard case .member(_, let item, _) = area.zone,
              let action = sender.representedObject as? ToolbarPlacement,
              let next = action.applying(item, to: area.model.entries) else { return }
        area.model.replace(next)
    }
}
