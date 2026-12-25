import SwiftUI
import Observation

struct ToolbarEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: String
    /// Missing on older layouts. A private group of one is an explicit split.
    var groupID: UUID?

    var canGroup: Bool { ToolCatalog.def(kind) != nil }
}

/// Keep automatic runs implicit; only a deliberate edit overrides the family.
struct ToolbarRun: Identifiable {
    static let limit = 5
    private enum Family {
        case inspection, paths, transfer, expansion, creation, archives, images

        init?(_ kind: String) {
            switch kind {
            case "hidden", "info", "quickLook": self = .inspection
            case "copyPath", "terminal": self = .paths
            case "copy", "move", "trash": self = .transfer
            case "expandAll", "collapseAll": self = .expansion
            case "newFolder", "projectFolder", "newFile": self = .creation
            case "compress", "decompress": self = .archives
            case "optimize", "stripMeta": self = .images
            default: return nil
            }
        }
    }

    private(set) var entries: [ToolbarEntry]
    var first: ToolbarEntry { entries[0] }
    var id: UUID { first.id }

    /// Determine boundaries before overflow hides spacers or other intervening items.
    static func make(_ entries: [ToolbarEntry]) -> [Self] {
        var runs: [Self] = []
        for entry in entries {
            if let last = runs.last, last.entries.count < limit, last.accepts(entry) {
                runs[runs.count - 1].entries.append(entry)
            } else {
                runs.append(Self(entries: [entry]))
            }
        }
        return runs
    }

    private func accepts(_ entry: ToolbarEntry) -> Bool {
        if let id = first.groupID {
            return id == entry.groupID && first.canGroup && entry.canGroup
        }
        guard entry.groupID == nil, let family = Family(first.kind) else { return false }
        return Family(entry.kind) == family
    }

    mutating func removeTrailingAction() {
        precondition(entries.count > 1)
        entries.removeLast()
    }
}

struct ToolDef: Identifiable {
    let id: String
    let title: String
    let symbol: String
    var needsSelection = false
    var needsDual = false
    var isEnabled: ((AppModel) -> Bool)? = nil
    var isOn: ((AppModel) -> Bool)? = nil
    let run: (AppModel) -> Void
}

enum ToolCatalog {
    /// Items drawn by dedicated views instead of a plain button.
    static let special: [String: (title: String, symbol: String)] = [
        "backfwd": ("Back/Forward", "chevron.left.chevron.right"),
        "title": ("Title", "textformat"),
        "convert": ("Convert", "arrow.triangle.2.circlepath"),
        "search": ("Search", "magnifyingglass"),
        "view": ("View", "list.bullet"),
        "space": ("Space", "rectangle.dashed"),
        "flex": ("Flexible Space", "arrow.left.and.right"),
    ]

    static let buttons: [ToolDef] = [
        ToolDef(id: "sidebar", title: L10n.tr("Sidebar"), symbol: "sidebar.left",
                isOn: { $0.sidebarVisibility != .detailOnly },
                run: { $0.sidebarVisibility = ($0.sidebarVisibility == .detailOnly) ? .all : .detailOnly }),
        ToolDef(id: "expandAll", title: L10n.tr("Expand All"), symbol: "chevron.down.2",
                isEnabled: { $0.active.expandingAll || $0.active.canExpandAll },
                isOn: { $0.active.expandingAll }, run: { $0.active.toggleExpandAll() }),
        ToolDef(id: "collapseAll", title: L10n.tr("Collapse All"), symbol: "chevron.up.2",
                isEnabled: { $0.active.canCollapseAll }, run: { $0.active.collapseAll() }),
        ToolDef(id: "quickLook", title: L10n.tr("Quick Look"), symbol: "eye", needsSelection: true,
                run: { $0.quickLook($0.active.selection) }),
        ToolDef(id: "hidden", title: L10n.tr("Hidden Files"), symbol: "eye.slash",
                isOn: { $0.active.showHidden }, run: { $0.active.toggleHidden() }),
        ToolDef(id: "newFolder", title: L10n.tr("New Folder"), symbol: "folder.badge.plus",
                isEnabled: { $0.active.creationDirectory != nil },
                run: { $0.newFolder() }),
        ToolDef(id: "projectFolder", title: L10n.tr("New Project Folder"), symbol: "folder.badge.gearshape",
                isEnabled: { $0.active.creationDirectory != nil },
                run: { $0.projectDialog = true }),
        ToolDef(id: "newFile", title: L10n.tr("New File"), symbol: "doc.badge.plus",
                isEnabled: { $0.active.creationDirectory != nil },
                run: { $0.newFile() }),
        ToolDef(id: "newTab", title: L10n.tr("New Tab"), symbol: "plus",
                run: { $0.newTab() }),
        ToolDef(id: "open", title: L10n.tr("Open"), symbol: "folder", needsSelection: true,
                run: { $0.openSelection() }),
        ToolDef(id: "rename", title: L10n.tr("Rename"), symbol: "pencil", needsSelection: true,
                isEnabled: { $0.active.canEditSelection }, run: { $0.beginRename($0.active.selection) }),
        ToolDef(id: "duplicate", title: L10n.tr("Duplicate"), symbol: "plus.square.on.square", needsSelection: true,
                isEnabled: { $0.active.canEditSelection }, run: { $0.duplicate($0.active.selection) }),
        ToolDef(id: "copy", title: L10n.tr("Copy"), symbol: "doc.on.doc", needsSelection: true, needsDual: true,
                isEnabled: { $0.canTransferSelection }, run: { $0.transfer($0.active.selection, move: false) }),
        ToolDef(id: "move", title: L10n.tr("Move"), symbol: "arrow.right.doc.on.clipboard", needsSelection: true, needsDual: true,
                isEnabled: { $0.canTransferSelection && !$0.active.containsAppRoot }, run: { $0.transfer($0.active.selection, move: true) }),
        ToolDef(id: "trash", title: L10n.tr("Move to Trash"), symbol: "trash", needsSelection: true,
                isEnabled: { $0.active.canMoveSelectionToTrash }, run: { $0.trash($0.active.selection, from: $0.active) }),
        ToolDef(id: "compress", title: L10n.tr("Compress to ZIP"), symbol: "arrow.down.right.and.arrow.up.left", needsSelection: true,
                isEnabled: { $0.active.canEditSelection }, run: { $0.compress($0.active.selection) }),
        ToolDef(id: "decompress", title: L10n.tr("Extract Here"), symbol: "arrow.up.left.and.arrow.down.right", needsSelection: true,
                isEnabled: { $0.active.canExtractSelection }, run: { $0.decompress($0.active.selection) }),
        ToolDef(id: "optimize", title: L10n.tr("Optimize"), symbol: "photo", needsSelection: true,
                isEnabled: { $0.active.hasImageSelection }, run: { $0.optimizeImages($0.active.selection) }),
        ToolDef(id: "stripMeta", title: L10n.tr("Strip Metadata"), symbol: "eraser", needsSelection: true,
                isEnabled: { $0.active.hasImageSelection }, run: { $0.stripMetadata($0.active.selection) }),
        ToolDef(id: "touch", title: L10n.tr("Touch"), symbol: "clock", needsSelection: true,
                isEnabled: { $0.active.canEditSelection }, run: { $0.touch($0.active.selection) }),
        ToolDef(id: "copyPath", title: L10n.tr("Copy Path"), symbol: "link",
                isEnabled: { $0.active.canCopyPath }, run: { $0.copyPath() }),
        ToolDef(id: "terminal", title: L10n.tr("Terminal"), symbol: "apple.terminal",
                isEnabled: { $0.active.toolDirectory != nil },
                run: { $0.openTerminal() }),
        ToolDef(id: "reload", title: L10n.tr("Reload"), symbol: "arrow.clockwise",
                run: { $0.active.refreshListing() }),
        ToolDef(id: "airdrop", title: L10n.tr("AirDrop"), symbol: "dot.radiowaves.left.and.right",
                run: { $0.airDrop.open() }),
        ToolDef(id: "info", title: L10n.tr("Get Info"), symbol: "info", needsSelection: true,
                run: { $0.getInfo($0.active.selection) }),
        ToolDef(id: "connect", title: L10n.tr("Connect"), symbol: "globe",
                run: { $0.showConnect = true }),
        ToolDef(id: "customize", title: L10n.tr("Settings"), symbol: "gearshape",
                run: { SettingsCenter.shared.show(for: $0) }),
    ]

    static func def(_ id: String) -> ToolDef? { buttons.first { $0.id == id } }

    static func help(_ def: ToolDef, app: AppModel) -> String {
        if def.needsDual && !app.dual { return def.title + L10n.tr(" — Split the pane or show all panes first") }
        if def.needsSelection && app.active.selection.isEmpty { return def.title + L10n.tr(" — Select a file or folder first") }
        switch def.id {
        case "expandAll", "collapseAll":
            if def.id == "expandAll" && app.active.expandingAll { return L10n.tr("Stop Expanding Folders") }
            let title = def.id == "expandAll" ? L10n.tr("Expand All Folders") : L10n.tr("Collapse All Folders")
            if !app.active.treeActive { return title + L10n.tr(" — Use List View without search filters") }
            if def.id == "expandAll" && app.active.loading { return title + L10n.tr(" — Wait for the folder to load") }
            if def.id == "expandAll" && !app.active.canExpandAll { return title + L10n.tr(" — No folders to expand") }
            if def.id == "collapseAll" && !app.active.canCollapseAll { return title + L10n.tr(" — No expanded folders") }
            return title + L10n.tr(" in Active Pane")
        case "sidebar": return app.sidebarVisibility == .detailOnly ? L10n.tr("Show Sidebar") : L10n.tr("Hide Sidebar")
        case "airdrop": return app.active.selection.isEmpty ? L10n.tr("Show Nearby Devices in Finder") : L10n.tr("Share selected items via AirDrop…")
        case "hidden": return app.active.showHidden ? L10n.tr("Hide Hidden Files") : L10n.tr("Show Hidden Files")
        default: return def.title
        }
    }

    static func title(_ kind: String) -> String { special[kind].map { L10n.key($0.title) } ?? def(kind)?.title ?? kind }
    static func symbol(_ kind: String) -> String { special[kind]?.symbol ?? def(kind)?.symbol ?? "questionmark" }

    /// Order of the palette in the Customize sheet.
    static let palette: [String] = [
        "sidebar", "backfwd", "title", "view", "expandAll", "collapseAll",
        "quickLook", "hidden", "newFolder", "projectFolder", "newFile", "newTab",
        "open", "rename", "duplicate", "copy", "move", "trash", "compress",
        "decompress", "convert", "optimize", "stripMeta", "touch", "copyPath", "terminal", "reload",
        "airdrop", "connect", "info", "customize", "search", "space", "flex",
    ]

    static let defaultKinds = ["backfwd", "flex", "newFolder", "view", "search"]
}

@Observable
final class ToolbarModel {
    var entries: [ToolbarEntry]
    var showLabels: Bool

    private let defaults: UserDefaults?
    private struct Snapshot {
        let entries: [ToolbarEntry]
        let labels: Bool
    }
    private var past: [Snapshot] = []
    private var future: [Snapshot] = []
    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }

    private var snapshot: Snapshot { Snapshot(entries: entries, labels: showLabels) }

    func undo() {
        guard let state = past.popLast() else { return }
        future.append(snapshot)
        entries = state.entries
        showLabels = state.labels
    }

    func redo() {
        guard let state = future.popLast() else { return }
        past.append(snapshot)
        entries = state.entries
        showLabels = state.labels
    }

    func replace(_ next: [ToolbarEntry], labels: Bool? = nil) {
        let nextLabels = labels ?? showLabels
        guard next != entries || nextLabels != showLabels else { return }
        if defaults == nil {
            past.append(snapshot)
            future.removeAll()
        }
        entries = next
        showLabels = nextLabels
        save()
    }
    private static let key = "toolbar.entries.v1"
    private static let retiredKinds: Set<String> = ["folderSize", "swap", "enclosing", "dual", "goTo"]
    private static let labelsKey = "toolbar.showLabels.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([ToolbarEntry].self, from: data) {
            let kept = decoded.filter { !Self.retiredKinds.contains($0.kind) }
            entries = kept
            if kept != decoded, let migrated = try? JSONEncoder().encode(kept) {
                defaults.set(migrated, forKey: Self.key)
            }
        } else {
            entries = ToolCatalog.defaultKinds.map { ToolbarEntry(kind: $0) }
        }
        showLabels = defaults.object(forKey: Self.labelsKey) as? Bool ?? true
    }

    /// The editor owns a detached working copy. Dismissing it never writes preferences.
    init(draftOf source: ToolbarModel) {
        defaults = nil
        entries = source.entries
        showLabels = source.showLabels
    }

    func apply(_ draft: ToolbarModel) {
        entries = draft.entries
        showLabels = draft.showLabels
        save()
    }

    func save() {
        guard let defaults else { return }
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: Self.key)
        }
        defaults.set(showLabels, forKey: Self.labelsKey)
    }

    func restoreDefaults() {
        replace(ToolCatalog.defaultKinds.map { ToolbarEntry(kind: $0) }, labels: true)
    }

    func restoreAutomaticGroups() {
        replace(entries.map { ToolbarEntry(id: $0.id, kind: $0.kind) })
    }

    func contains(_ kind: String) -> Bool { entries.contains { $0.kind == kind } }

    func toggle(_ kind: String) {
        guard ToolCatalog.palette.contains(kind) else { return }
        if kind != "space", kind != "flex", let entry = entries.first(where: { $0.kind == kind }) {
            replace(entries.filter { $0.id != entry.id })
        } else {
            replace(entries + [ToolbarEntry(kind: kind)])
        }
    }

}
