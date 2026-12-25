import AppKit
import SwiftUI

/// One drag advertises one operation. An unknown or mixed source volume never
/// implicitly authorizes removing originals.
enum FileDrop {
    static func device(_ url: URL, followLink: Bool) -> dev_t? {
        var value = stat()
        let status = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return followLink ? stat(path, &value) : lstat(path, &value)
        }
        return status == 0 ? value.st_dev : nil
    }

    static func sameVolume(_ sources: [URL], _ destination: URL) -> Bool {
        guard let volume = device(destination, followLink: true), !sources.isEmpty else { return false }
        return sources.allSatisfy { device($0, followLink: false) == volume }
    }

    static func operation(sameVolume: Bool, flags: NSEvent.ModifierFlags,
                          allowed: NSDragOperation) -> NSDragOperation {
        if flags.contains(.option) { return allowed.intersection(.copy) }
        if flags.contains(.command) { return allowed.intersection(.move) }
        if sameVolume && allowed.contains(.move) { return .move }
        return allowed.intersection(.copy)
    }
}

enum FileDropTarget: Hashable {
    case folder(URL), archive(URL), unsupported(URL)

    init?(_ item: FileItem) {
        if item.isDirectory && !item.isPackage { self = .folder(item.url) }
        else if !item.isDirectory, ArchiveAddition.format(item.url) != nil {
            self = item.isSymbolicLink ? .unsupported(item.url) : .archive(item.url)
        } else if !item.isDirectory, ArchiveOperations.format(item.url) != nil ||
                    ["rar", "xz", "001"].contains(item.url.pathExtension.lowercased()) {
            self = .unsupported(item.url)
        } else { return nil }
    }

    var url: URL {
        switch self { case .folder(let url), .archive(let url), .unsupported(let url): url }
    }
    func perform(_ urls: [URL], operation: NSDragOperation, sourceAllowsMove: Bool, app: AppModel, pane: PaneModel) {
        switch self {
        case .folder(let url): app.transferFiles(urls, into: url, move: operation == .move, offerMove: sourceAllowsMove)
        case .archive(let url):
            let boundary = VaultTransfer.boundary(urls.map { ($0, url.deletingLastPathComponent()) })
            if VaultTransfer.confirm(boundary, move: false, allowMove: false) != nil {
                app.addFiles(urls, toArchive: url, in: pane)
            }
        case .unsupported: break
        }
    }
}

/// AppKit asks for cursor updates repeatedly without changing the files.
final class FileDropSession {
    private var key: (board: NSPasteboard.Name, change: Int, target: FileDropTarget)?
    private var urls = [URL]()
    private var sameVolume = false
    private var acceptsArchive = false
    private var invalidTarget = false
    private var hover: (url: URL, origin: URL, start: TimeInterval)?
    private var lastScroll: TimeInterval = 0

    func clear(_ pane: PaneModel?) {
        hover = nil
        pane?.dropHint = nil
    }

    // AppKit sends periodic updates even while the pointer rests. Avoid timers
    // that can outlive the destination or fire after a cancelled drag.
    func preview(_ target: FileDropTarget?, operation: NSDragOperation, in pane: PaneModel,
                 spring: Bool, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard let target, !operation.isEmpty else {
            hover = nil
            pane.dropHint = .init(message: L10n.tr("Cannot drop here"), transfer: false)
            return
        }
        let name = target.url.lastPathComponent
        let hint: PaneModel.DropHint
        if case .archive = target {
            hint = .init(message: L10n.tr("Add to \(name)"), transfer: false)
        } else {
            hint = .init(message: operation == .move ? L10n.tr("Move to \(name)") : L10n.tr("Copy to \(name)"),
                         transfer: true)
        }
        if pane.dropHint != hint { pane.dropHint = hint }
        guard spring, case .folder(let folder) = target, !pane.loading, pane.currentURL != folder else {
            hover = nil
            return
        }
        guard let candidate = hover, candidate.url == folder, candidate.origin == pane.currentURL else {
            hover = (folder, pane.currentURL, now)
            return
        }
        if now - candidate.start >= 0.75 {
            clear(pane)
            pane.navigate(to: folder)
        }
    }

    func edgeScroll(at y: CGFloat, height: CGFloat, scroll: (CGFloat) -> Void) -> Bool {
        guard height > 60, y >= 0, y <= height, y < 24 || y > height - 24 else { return false }
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastScroll > 0.045 {
            lastScroll = now
            scroll(y < 24 ? -18 : 18)
        }
        return true
    }

    func resolve(board: NSPasteboard, target: FileDropTarget, allowed: NSDragOperation,
                 flags: NSEvent.ModifierFlags, recheck: Bool = false) -> (urls: [URL], operation: NSDragOperation) {
        guard target.url.isFileURL, !TrashLocation.isCombined(target.url) else { return ([], []) }
        if recheck || key?.board != board.name || key?.change != board.changeCount || key?.target != target {
            urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
            let path = target.url.standardizedFileURL.path
            invalidTarget = urls.contains {
                let source = $0.standardizedFileURL.path
                return source == path || source == "/" || path.hasPrefix(source + "/")
            }
            switch target {
            case .folder(let folder): sameVolume = FileDrop.sameVolume(urls, folder)
            case .archive(let archive):
                acceptsArchive = !urls.contains { $0.standardizedFileURL.path == archive.standardizedFileURL.path }
            case .unsupported: break
            }
            key = (board.name, board.changeCount, target)
        }
        guard !urls.isEmpty, !invalidTarget else { return ([], []) }
        if case .unsupported = target { return ([], []) }
        if case .archive = target { return (urls, acceptsArchive ? allowed.intersection(.copy) : []) }
        let operation = FileDrop.operation(sameVolume: sameVolume, flags: flags, allowed: allowed)
        if flags.contains(.option), operation == .copy { GettingStarted.shared.learned(.drag) }
        if operation == .move && urls.allSatisfy({ $0.deletingLastPathComponent().standardizedFileURL.path == target.url.standardizedFileURL.path }) {
            return ([], [])
        }
        return (urls, operation)
    }
}

struct FileDropFrames: PreferenceKey {
    static let defaultValue: [FileItem: Anchor<CGRect>] = [:]
    static func reduce(value: inout [FileItem: Anchor<CGRect>], nextValue: () -> [FileItem: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, newer in newer }
    }
}

/// AppKit negotiates the same operation as the list. Normal mouse events pass
/// through to SwiftUI for selection, opening files, starting drags and menus.
struct IconFileDropSurface: NSViewRepresentable {
    let app: AppModel
    let pane: PaneModel
    let frames: [FileItem: CGRect]
    var scrollBy: (CGFloat) -> Void = { _ in }

    func makeNSView(context: Context) -> IconFileDropView { IconFileDropView() }
    func updateNSView(_ view: IconFileDropView, context: Context) {
        view.app = app
        view.pane = pane
        view.scrollBy = scrollBy
        view.menuFrames = frames
        view.targets = Dictionary(uniqueKeysWithValues: frames.compactMap { item, frame in
            FileDropTarget(item).map { ($0, frame) }
        })
    }
}

final class IconFileDropView: NSView {
    weak var app: AppModel?
    weak var pane: PaneModel?
    var scrollBy: (CGFloat) -> Void = { _ in }
    var targets = [FileDropTarget: CGRect]()
    private let drag = FileDropSession()
    private var highlight: CGRect? { didSet { if oldValue != highlight { needsDisplay = true } } }
    override var isFlipped: Bool { true }
    var menuFrames = [FileItem: CGRect]()
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let event = NSApp.currentEvent, event.type == .rightMouseDown ||
                (event.type == .leftMouseDown && event.modifierFlags.contains(.control)) else { return nil }
        return super.hitTest(point)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let app, let pane else { return nil }
        let location = convert(event.locationInWindow, from: nil)
        let item = menuFrames.first(where: { $0.value.contains(location) })?.key
        return FileItemMenu(pane: pane, app: app).menu(for: item)
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func drop(_ info: NSDraggingInfo, perform: Bool = false) -> NSDragOperation {
        let point = convert(info.draggingLocation, from: nil)
        let hit = targets.first { $0.value.contains(point) }
        guard let pane, let app else { return [] }
        guard let target = hit?.key ?? pane.displayedDirectory.map(FileDropTarget.folder) else {
            highlight = nil
            drag.preview(nil, operation: [], in: pane, spring: false)
            return []
        }
        let decision = drag.resolve(board: info.draggingPasteboard, target: target,
                                    allowed: info.draggingSourceOperationMask, flags: NSEvent.modifierFlags,
                                    recheck: perform)
        highlight = decision.operation.isEmpty || perform ? nil : hit?.value
        if !perform {
            let scrolling = drag.edgeScroll(at: point.y, height: bounds.height, scroll: scrollBy)
            drag.preview(target, operation: decision.operation, in: pane, spring: hit != nil && !scrolling)
        }
        if perform, !decision.operation.isEmpty {
            target.perform(decision.urls, operation: decision.operation, sourceAllowsMove: info.draggingSourceOperationMask.contains(.move), app: app, pane: pane)
        }
        return decision.operation
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { drop(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { drop(sender) }
    override func wantsPeriodicDraggingUpdates() -> Bool { true }
    override func draggingExited(_ sender: NSDraggingInfo?) { highlight = nil; drag.clear(pane) }
    override func draggingEnded(_ sender: NSDraggingInfo) { highlight = nil; drag.clear(pane) }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { drag.clear(pane) }
        return !drop(sender, perform: true).isEmpty
    }
    override func draw(_ dirtyRect: NSRect) {
        guard let highlight else { return }
        NSColor.controlAccentColor.setStroke()
        NSBezierPath(roundedRect: highlight.insetBy(dx: 1, dy: 1), xRadius: 8, yRadius: 8).stroke()
    }
}

/// A URL-only destination leaves text-based tab reordering to SwiftUI.
struct TabFileHover: NSViewRepresentable {
    let app: AppModel
    let group: PaneGroup
    let tab: PaneModel

    func makeNSView(context: Context) -> Destination { Destination() }
    func updateNSView(_ view: Destination, context: Context) { view.tab = self }

    final class Destination: NSView {
        var tab: TabFileHover?
        private var entered: TimeInterval?
        private let session = FileDropSession()
        override init(frame: NSRect) {
            super.init(frame: frame)
            registerForDraggedTypes([.fileURL])
        }
        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func wantsPeriodicDraggingUpdates() -> Bool { true }
        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            entered = ProcessInfo.processInfo.systemUptime
            return draggingUpdated(sender)
        }
        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
            guard let tab, let i = tab.group.tabs.firstIndex(where: { $0 === tab.tab }) else { return [] }
            if let entered, ProcessInfo.processInfo.systemUptime - entered >= 0.55 {
                self.entered = nil
                tab.group.selected = i
                tab.app.activate(tab.tab)
            }
            guard let dir = tab.tab.displayedDirectory else { return [] }
            return session.resolve(board: sender.draggingPasteboard, target: .folder(dir),
                                   allowed: sender.draggingSourceOperationMask, flags: NSEvent.modifierFlags).operation
        }
        override func draggingExited(_ sender: NSDraggingInfo?) { entered = nil }
        override func draggingEnded(_ sender: NSDraggingInfo) { entered = nil }
        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            entered = nil
            guard let tab, let dir = tab.tab.displayedDirectory else { return false }
            let result = session.resolve(board: sender.draggingPasteboard, target: .folder(dir),
                                         allowed: sender.draggingSourceOperationMask, flags: NSEvent.modifierFlags, recheck: true)
            guard !result.operation.isEmpty else { return false }
            FileDropTarget.folder(dir).perform(result.urls, operation: result.operation,
                sourceAllowsMove: sender.draggingSourceOperationMask.contains(.move), app: tab.app, pane: tab.tab)
            return true
        }
    }
}
