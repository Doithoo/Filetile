import SwiftUI

/// One command in the palette.
struct AppCommand: Identifiable {
    let id: String
    let title: String
    var keys = ""
    var isEnabled: @MainActor (AppModel) -> Bool = { _ in true }
    let run: @MainActor (AppModel) -> Void
}

/// Commands offered by the palette (⌘K). Add new commands here.
@MainActor enum CommandCatalog {
    @MainActor private static func hasSelection(_ app: AppModel) -> Bool { !app.active.selection.isEmpty }
    @MainActor private static func hasImage(_ app: AppModel) -> Bool { app.active.hasImageSelection }
    @MainActor private static func hasArchive(_ app: AppModel) -> Bool { app.active.canExtractSelection }

    static let all: [AppCommand] = [
        AppCommand(id: "newFolder", title: L10n.tr("New Folder"), keys: "⇧ ⌘ N", isEnabled: { $0.active.creationDirectory != nil }) { $0.newFolder() },
        AppCommand(id: "projectFolder", title: L10n.tr("New Project Folder…"), isEnabled: { $0.active.creationDirectory != nil }) { $0.projectDialog = true },
        AppCommand(id: "archiveProject", title: L10n.tr("Archive Project…"), isEnabled: { $0.active.projectSelection != nil }) {
            $0.archiveFolder = $0.active.projectSelection
        },
        AppCommand(id: "savedSearch", title: L10n.tr("New Smart Folder…")) { $0.savedSearchDialog = SavedSearch.draft(in: $0.active) },
        AppCommand(id: "rename", title: L10n.tr("Rename…"), keys: "F2", isEnabled: { $0.active.canEditSelection }) { $0.beginRename($0.active.selection) },
        AppCommand(id: "duplicate", title: L10n.tr("Duplicate"), keys: "⌘ D", isEnabled: { $0.active.canEditSelection }) { $0.duplicate($0.active.selection) },
        AppCommand(id: "copyTo", title: L10n.tr("Copy to…"), isEnabled: hasSelection) { $0.chooseFolderAndTransfer($0.active.selection, move: false) },
        AppCommand(id: "moveTo", title: L10n.tr("Move to…"), keys: "⌃ ⌘ M", isEnabled: { $0.active.canEditSelection }) { $0.chooseFolderAndTransfer($0.active.selection, move: true) },
        AppCommand(id: "trash", title: L10n.tr("Move to Trash"), keys: "⌘ ⌫", isEnabled: { $0.active.canMoveSelectionToTrash }) { $0.trash($0.active.selection, from: $0.active) },
        AppCommand(id: "deleteNow", title: L10n.tr("Delete Immediately…"), keys: "⌥ ⌘ ⌫", isEnabled: { $0.active.canEditSelection }) { $0.deleteImmediately($0.active.selection) },
        AppCommand(id: "copyOther", title: L10n.tr("Copy to Other Pane"), keys: "F5", isEnabled: { $0.canTransferSelection }) { $0.transfer($0.active.selection, move: false) },
        AppCommand(id: "moveOther", title: L10n.tr("Move to Other Pane"), keys: "F6", isEnabled: { $0.canTransferSelection && !$0.active.containsAppRoot }) { $0.transfer($0.active.selection, move: true) },
        AppCommand(id: "info", title: L10n.tr("Get Info"), keys: "⌘ I", isEnabled: hasSelection) { $0.getInfo($0.active.selection) },
        AppCommand(id: "compress", title: L10n.tr("Compress to ZIP"), isEnabled: { $0.active.canEditSelection }) { $0.compress($0.active.selection) },
        AppCommand(id: "decompress", title: L10n.tr("Extract Here"), isEnabled: hasArchive) { $0.decompress($0.active.selection) },
        AppCommand(id: "rotL", title: L10n.tr("Rotate Left"), isEnabled: hasImage) { $0.rotateImages($0.active.selection, degrees: 270) },
        AppCommand(id: "rotR", title: L10n.tr("Rotate Right"), isEnabled: hasImage) { $0.rotateImages($0.active.selection, degrees: 90) },
        AppCommand(id: "optimize", title: L10n.tr("Optimize Images…"), isEnabled: hasImage) { $0.optimizeImages($0.active.selection) },
        AppCommand(id: "stripMeta", title: L10n.tr("Strip Metadata"), isEnabled: hasImage) { $0.stripMetadata($0.active.selection) },
        AppCommand(id: "dupes", title: L10n.tr("Find Duplicates…"), isEnabled: { $0.active.toolDirectory != nil }) { $0.findDuplicates() },
        AppCommand(id: "largeFiles", title: L10n.tr("Large Files…"), isEnabled: { $0.active.toolDirectory != nil }) { $0.findLargeFiles() },
        AppCommand(id: "compare", title: L10n.tr("Compare Folders…"), isEnabled: { $0.canCompareFolders }) { $0.compareFolders() },
        AppCommand(id: "sync", title: L10n.tr("Synchronize…"), isEnabled: { $0.canCompareFolders }) { $0.synchronize() },
        AppCommand(id: "connect", title: L10n.tr("Connect to Server…")) { $0.showConnect = true },
        AppCommand(id: "airdrop", title: L10n.tr("AirDrop")) { $0.airDrop.open() },
        AppCommand(id: "copyPath", title: L10n.tr("Copy Path"), keys: "⌥ ⌘ C", isEnabled: { $0.active.canCopyPath }) { $0.copyPath() },
        AppCommand(id: "reload", title: L10n.tr("Reload"), keys: "⌥ ⌘ R") { $0.active.refreshListing() },
        AppCommand(id: "hidden", title: L10n.tr("Show or Hide Hidden Files"), keys: "⇧ ⌘ .") { $0.active.toggleHidden() },
        AppCommand(id: "goToFolder", title: L10n.tr("Go to Folder…"), keys: "⇧ ⌘ G") { $0.activateGoToFolder() },
        AppCommand(id: "globalSearch", title: L10n.tr("Search This Mac"), keys: "⌘ F") { $0.activateGlobalSearch() },
        AppCommand(id: "search", title: L10n.tr("Search by Criteria…"), keys: "⇧ ⌘ F") { $0.activateSearch() },
        AppCommand(id: "newTab", title: L10n.tr("New Tab"), keys: "⌘ T") { $0.newTab() },
        AppCommand(id: "closeTab", title: L10n.tr("Close Tab"), keys: "⌘ W") { $0.closeTab() },
        AppCommand(id: "infoPanel", title: L10n.tr("Show or Hide Info Panel"), keys: "⌥ ⌘ I") { $0.showInfo.toggle() },
        AppCommand(id: "shortcuts", title: L10n.tr("Keyboard Shortcuts"), keys: "⌥ ⌘ K") { $0.showShortcuts.toggle() },
        AppCommand(id: "customize", title: L10n.tr("Customize Toolbar…")) { $0.showCustomize = true },
        AppCommand(id: "settings", title: L10n.tr("Settings…"), keys: "⌘ ,") { SettingsCenter.shared.show(for: $0) },
    ] + PaneViewMode.allCases.map { mode in
        AppCommand(id: "view-\(mode.rawValue)", title: mode.title, keys: "⌘ \(mode.key)",
                   isEnabled: { !$0.active.isAllTags }) { $0.active.mode = mode }
    } + ImageOutputFormat.writable.map { format in
        AppCommand(id: "to" + format.rawValue, title: L10n.tr("Convert Image to \(format.rawValue)"),
                   isEnabled: { ImageOutputFormat.choices(for: $0.active.selection).contains(format) }) {
            $0.convertImages($0.active.selection, to: format)
        }
    }
}

/// Popup with a search field listing all commands (⌘K).
struct CommandPalette: View {
    let app: AppModel
    @State private var query = ""
    @State private var index = 0
    @FocusState private var focused: Bool
    @AppStorage("textSize") private var textSize = 1
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var s: CGFloat { UIScale.value(textSize) }

    private var results: [(cmd: AppCommand, enabled: Bool)] {
        let q = query.trimmingCharacters(in: .whitespaces)
        let matches = CommandCatalog.all.filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) }
        let pairs = matches.map { (cmd: $0, enabled: $0.isEnabled(app)) }
        let prefix = pairs.filter { q.isEmpty || $0.cmd.title.lowercased().hasPrefix(q.lowercased()) }
        let rest = pairs.filter { !(q.isEmpty || $0.cmd.title.lowercased().hasPrefix(q.lowercased())) }
        let ordered = prefix + rest
        return ordered.filter(\.enabled) + ordered.filter { !$0.enabled }
    }

    private func run(_ i: Int) {
        let list = results
        guard list.indices.contains(i), list[i].enabled else { return }
        let cmd = list[i].cmd
        app.showPalette = false
        DispatchQueue.main.async { if cmd.isEnabled(app) { cmd.run(app) } }
    }

    var body: some View {
        let list = results
        ZStack(alignment: .top) {
            Color.black.opacity(0.16)
                .ignoresSafeArea()
                .onTapGesture { app.showPalette = false }
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(L10n.tr("Search actions…"), text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16 * s))
                        .focused($focused)
                        .onSubmit { run(index) }
                        .onKeyPress(.downArrow) { index = min(index + 1, max(list.count - 1, 0)); return .handled }
                        .onKeyPress(.upArrow) { index = max(index - 1, 0); return .handled }
                        .onChange(of: query) { _, _ in index = 0 }
                }
                .padding(.horizontal, 18)
                .frame(height: 54 * s)
                Divider()
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(list.enumerated()), id: \.element.cmd.id) { i, r in
                                row(r.cmd, enabled: r.enabled, selected: i == index)
                                    .id(r.cmd.id)
                                    .onTapGesture { run(i) }
                            }
                            if list.isEmpty {
                                Text(L10n.tr("No matching commands"))
                                    .font(.system(size: 13.5 * s))
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, minHeight: 60 * s)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .frame(maxHeight: 380 * s)
                    .onChange(of: index) { _, new in
                        if list.indices.contains(new) { proxy.scrollTo(list[new].cmd.id) }
                    }
                }
                Divider()
                HStack(spacing: 18) {
                    Text(L10n.tr("↑ ↓ to move"))
                    Text(L10n.tr("Return to run"))
                    Text(L10n.tr("Esc to close"))
                    Spacer(minLength: 0)
                }
                .font(.system(size: 12 * s))
                .foregroundStyle(Color.primary.opacity(0.5))
                .padding(.horizontal, 18)
                .frame(height: 36 * s)
                .background(Color.primary.opacity(0.03))
            }
            .frame(width: 560 * s)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(0.12)))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.3), radius: 24, y: 10)
            .endsEditingOnOutsideClick()
            .scaleEffect(reduceMotion || appeared ? 1 : 0.97, anchor: .top)
            .padding(.top, 92)
        }
        .onAppear {
            focused = true
            withAnimation(.easeOut(duration: 0.16)) { appeared = true }
        }
    }

    private func row(_ cmd: AppCommand, enabled: Bool, selected: Bool) -> some View {
        HStack(spacing: 0) {
            Text(cmd.title)
                .font(.system(size: 14 * s))
                .foregroundStyle(enabled ? Color.primary : Color.primary.opacity(0.35))
            Spacer(minLength: 12)
            if !cmd.keys.isEmpty {
                HStack(spacing: 4) {
                    ForEach(Array(cmd.keys.split(separator: " ").enumerated()), id: \.offset) { _, k in
                        Text(String(k))
                            .font(.system(size: 12 * s))
                            .foregroundStyle(enabled ? Color.primary : Color.primary.opacity(0.35))
                            .frame(minWidth: 24 * s, minHeight: 22 * s)
                            .padding(.horizontal, 2)
                            .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.06)))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.1)))
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 38 * s)
        .background(RoundedRectangle(cornerRadius: 8).fill(selected && enabled ? Color.filetile.opacity(0.14) : Color.clear))
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
    }
}
