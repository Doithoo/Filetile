import SwiftUI

/// A single, stable row for each pane, even when only one side has multiple tabs.
struct PaneHeader: View {
    let group: PaneGroup
    let app: AppModel
    @AppStorage("textSize") private var textSize = 1
    @State private var editing = false
    @State private var hoveredTab: UUID?
    @State private var browsing: UUID?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var pane: PaneModel { group.current }
    private var s: CGFloat { UIScale.value(textSize) }
    private var multiple: Bool { group.tabs.count > 1 }
    private var active: Bool { app.activeGroup === group }
    private var closeTitle: String {
        multiple ? L10n.tr("Close Tab") : (app.groups.count > 1 ? L10n.tr("Close Pane") : L10n.tr("Close Window"))
    }
    private var hasPath: Bool {
        pane.currentURL.isFileURL && pane.tagFilter == nil && !pane.combinedTrash
    }

    private var symbol: String {
        if pane.savedSearchID != nil { return "folder.badge.gearshape" }
        if pane.isAllTags || pane.tagFilter != nil { return "tag" }
        if pane.isRecents { return "clock" }
        if pane.combinedTrash { return "trash" }
        if let cloud = CloudLocation.containing(pane.currentURL), cloud.url.path == pane.currentURL.path { return cloud.icon }
        if VaultLibrary.shared.owner(of: pane.currentURL) != nil { return "lock.open" }
        if pane.currentURL.path == "/" { return "internaldrive" }
        if pane.currentURL.deletingLastPathComponent().path == "/Volumes" { return "externaldrive" }
        return "folder"
    }

    var body: some View {
        HStack(spacing: 0) {
            if editing && hasPath {
                AddressBarEditor(pane: pane, app: app, scale: s) { editing = false }
                    .id(pane.id)
            } else {
                Image(systemName: symbol)
                    .symbolVariant(active ? .fill : .none)
                    .foregroundStyle(active ? Color.filetile : Color.secondary)
                    .font(.system(size: 15 * s))
                    .frame(width: 30 * s, height: 30 * s)
                    .overlay {
                        if app.dual { PaneDragHandle(app: app, groupID: group.id) }
                    }
                if multiple {
                    tabs
                } else {
                    tabItem(pane)
                }
                if hasPath {
                    Button(action: editPath) {
                        Color.clear.frame(minWidth: 20, maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .layoutPriority(-1)
                    .accessibilityLabel(L10n.tr("Edit path"))
                    .toolbarHelp(L10n.tr("Click to edit the full path"), identifier: .init("edit-path-" + pane.id.uuidString))
                } else {
                    Spacer(minLength: 0)
                }
                actions
            }
        }
        .padding(.horizontal, editing ? 0 : 8 * s)
        .font(.system(size: 13 * s))
        .frame(height: 40 * s)
        .onChange(of: pane.id) { _, _ in editing = false; browsing = nil }
        .onChange(of: pane.columnLocation) { _, _ in editing = false; browsing = nil }
        .onChange(of: app.active.id) { _, _ in if !active { editing = false; browsing = nil } }
        .onChange(of: app.showGoToFolder) { _, open in if open { editing = false; browsing = nil } }
        .onChange(of: app.globalSearch.isPresented) { _, open in if open { editing = false; browsing = nil } }
        .onChange(of: app.showSearchPopup) { _, open in if open { editing = false; browsing = nil } }
    }

    private var tabs: some View {
        ScrollViewReader { proxy in
            GeometryReader { viewport in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 3) {
                        ForEach(group.tabs) { tab in
                            tabItem(tab)
                                .frame(maxWidth: 184 * s)
                                .draggable(tab.id.uuidString)
                                .dropDestination(for: String.self) { values, _ in
                                    guard let value = values.first, let id = UUID(uuidString: value) else { return false }
                                    group.reorder(id, before: tab.id)
                                    return true
                                }
                                .id(tab.id)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: viewport.size.width, alignment: .leading)
                    .background {
                        // The empty part of a short strip also edits the address.
                        if hasPath {
                            Color.clear.contentShape(Rectangle()).onTapGesture(perform: editPath)
                                .help(L10n.tr("Click to edit the full path"))
                        }
                    }
                }
            }
            .frame(height: 28 * s)
            .onChange(of: pane.id, initial: true) { _, id in proxy.scrollTo(id) }
        }
    }

    private func tabItem(_ tab: PaneModel) -> some View {
        let selected = tab === pane
        let disclosure = selected && hasPath && FolderPath(url: tab.currentURL).hasParent
        let hover = hoveredTab == tab.id
        let name = tab.title
        return HStack(spacing: 0) {
            if multiple { closeSlot(tab) }
            Button {
                if !selected {
                    guard let index = group.tabs.firstIndex(where: { $0 === tab }) else { return }
                    group.selected = index
                    app.activate(tab)
                } else if disclosure {
                    app.showGoToFolder = false
                    app.showSearchPopup = false
                    app.activate(tab)
                    DispatchQueue.main.async {
                        guard app.active === tab else { return }
                        browsing = browsing == tab.id ? nil : tab.id
                    }
                } else { app.activate(tab) }
            } label: {
                HStack(spacing: 0) {
                    Text(name)
                        .fontWeight(multiple ? .medium : .semibold)
                        .foregroundStyle(selected ? Color.primary : Color.secondary)
                        .lineLimit(1).truncationMode(.middle)
                        .toolbarHelp(tab.currentURL.isFileURL && tab.tagFilter == nil ? tab.currentURL.path : name,
                                     identifier: .init("tab-title-" + tab.id.uuidString))
                    if disclosure {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9 * s, weight: .semibold))
                            .foregroundStyle(Color.secondary)
                            .frame(width: 20 * s, height: 26 * s)
                            .toolbarHelp(L10n.tr("Parent folders"),
                                identifier: .init("breadcrumb-" + tab.id.uuidString + ":" + tab.currentURL.path))
                    } else if multiple {
                        Color.clear.frame(width: 20 * s, height: 26 * s)
                    }
                }
                .padding(.leading, multiple ? 0 : 2 * s)
                .frame(height: 28 * s).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .popover(isPresented: Binding(get: { disclosure && browsing == tab.id }, set: {
                if !$0, browsing == tab.id { browsing = nil }
            }), arrowEdge: .bottom) {
                ParentFolderMenu(app: app, pane: tab)
            }
            if !multiple { closeSlot(tab) }
        }
        .padding(.horizontal, multiple ? 4 * s : 0)
        .background(Color.primary.opacity(multiple && selected ? 0.075 : multiple && hover ? 0.04 : 0),
                    in: RoundedRectangle(cornerRadius: 7))
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { hoveredTab = tab.id }
            else if hover { hoveredTab = nil }
        }
        .contextMenu {
            if selected && hasPath {
                Button(L10n.tr("Edit path"), action: editPath)
                FolderActions(app: app, pane: tab, url: tab.currentURL)
                Divider()
            } else if tab.toolDirectory != nil {
                Button(L10n.tr("Open in New Window")) { app.openWindow?(tab.currentURL) }
            }
            Button(closeTitle) { close(tab) }
            Button(L10n.tr("Reopen Closed Tab")) { group.reopen() }.disabled(!group.canReopen)
        }
        .overlay { TabFileHover(app: app, group: group, tab: tab) }
    }

    // The close button and disclosure balance each other. Reserve both slots
    // so hovering or switching tabs never moves a neighboring title.
    private func closeSlot(_ tab: PaneModel) -> some View {
        Color.clear.frame(width: 20 * s, height: 20 * s)
            .overlay {
                if hoveredTab == tab.id || voiceOver {
                    Button { close(tab) } label: {
                        Image(systemName: "xmark").font(.system(size: 9 * s, weight: .medium))
                            .frame(width: 20 * s, height: 20 * s).contentShape(Rectangle())
                    }
                    .buttonStyle(AccessoryButtonStyle())
                    .accessibilityLabel(closeTitle).toolbarHelp(closeTitle)
                }
            }
    }

    @ViewBuilder private var actions: some View {
        if let id = pane.savedSearchID, let rule = SavedSearchStore.shared.item(id) {
            action("slider.horizontal.3", L10n.tr("Edit Smart Folder")) { app.savedSearchDialog = rule }
        } else if pane.tagFilter != nil {
            action("tag", L10n.tr("All Tags")) { pane.navigate(to: PaneModel.allTagsURL) }
        } else if pane.isRecents {
            Menu {
                Button(L10n.tr("Clear History")) { RecentItems.shared.clear() }
                    .disabled(RecentItems.shared.items.isEmpty)
            } label: { Image(systemName: "ellipsis").foregroundStyle(.secondary).frame(width: 26 * s) }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel(L10n.tr("Recents"))
        } else if let vault = VaultLibrary.shared.owner(of: pane.currentURL) {
            action("lock.fill", L10n.tr("Lock Vault")) { app.lockVault(vault) }
                .disabled(VaultLibrary.shared.busy)
        }
        action("magnifyingglass", pane.isAllTags ? L10n.tr("Filter tags by name") : L10n.tr("Search by Criteria…"),
               highlighted: pane.hasSearchFilters) {
            let target = pane
            DispatchQueue.main.async {
                guard app.active === target else { return }
                app.activateSearch()
            }
        }
        action("plus", L10n.tr("New Tab (⌘T)")) { group.newTab() }
    }

    private func action(_ icon: String, _ help: String, highlighted: Bool = false,
                        perform: @escaping () -> Void) -> some View {
        Button {
            app.activate(pane)
            perform()
        } label: {
            Image(systemName: icon)
                .frame(width: 28 * s, height: 28 * s)
                .contentShape(Rectangle())
        }
        .buttonStyle(AccessoryButtonStyle(highlighted: highlighted))
        .accessibilityLabel(help)
        .toolbarHelp(help, identifier: .init(icon + "-" + pane.id.uuidString))
    }

    private func close(_ tab: PaneModel) {
        guard let index = group.tabs.firstIndex(where: { $0 === tab }) else { return }
        app.closeTab(in: group, at: index)
    }

    private func editPath() {
        browsing = nil
        app.showGoToFolder = false
        app.showSearchPopup = false
        let target = pane
        app.activate(target)
        DispatchQueue.main.async {
            guard app.active === target else { return }
            editing = true
        }
    }
}

struct FolderActions: View {
    enum Origin { case path, favorite, cloud, device }
    let app: AppModel
    let pane: PaneModel
    let url: URL
    var origin: Origin = .path
    var body: some View {
        let ownGroup = app.groups.first { g in g.tabs.contains { $0 === pane } }
        if pane.currentURL.path != url.path || pane.tagFilter != nil {
            Button(L10n.tr("Open")) { app.activate(pane); pane.navigate(to: url) }
        }
        if app.dual {
            Button(L10n.tr("Open in Other Pane")) {
                app.chooseOtherPane(from: pane, title: L10n.tr("Open in Other Pane")) { target in
                    app.groups.first { $0.id == target.id }?.current.navigate(to: url)
                }
            }
        }
        if let ownGroup {
            Button(L10n.tr("Open in New Tab")) { ownGroup.newTab(at: url) }
        }
        Button(L10n.tr("Open in New Window")) { app.openWindow?(url) }
        Divider()
        Button(L10n.tr("Copy Path")) { app.copyPath([url]) }
        Button(L10n.tr("Get Info")) { app.getInfo([url]) }
        Button(L10n.tr("Reveal in Finder")) {
            if origin == .cloud, let finder = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.finder") {
                NSWorkspace.shared.open([url], withApplicationAt: finder, configuration: NSWorkspace.OpenConfiguration())
            } else {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        }
        if origin == .path {
            Button(L10n.tr("Open in Terminal")) { app.openTerminal(for: [url]) }
        }
        if origin == .cloud {
            Divider()
            Button(L10n.tr("Remove from Sidebar")) { CloudSidebar.shared.hide(url) }
        } else if origin == .favorite || app.favorites.contains(url) {
            Divider()
            Button(L10n.tr("Remove from Favorites")) { app.favorites.remove(url) }
        } else if VaultLibrary.shared.owner(of: url) == nil {
            Divider()
            Button(L10n.tr("Add to Favorites")) { app.favorites.insert([url], before: nil) }
        }
        if (origin == .device && url.path != "/") || (origin == .path && FolderPath(url: url).volumeRoot?.path == url.path) {
            Divider()
            Button(L10n.tr("Eject")) { app.eject(url) }
                .disabled(VolumeEjection.shared.isPending(url))
        }
    }
}

/// The title menu walks up the path. Only Go to Folder browses directory contents.
private struct ParentFolderMenu: View {
    let app: AppModel
    let pane: PaneModel
    @Environment(\.dismiss) private var dismiss
    @State private var action = FolderNavigationAction()
    @State private var hovered: URL?

    var body: some View {
        let location = FolderPath(url: pane.currentURL)
        let parents = location.crumbs.dropLast().reversed()
        VStack(spacing: 0) {
            Text(L10n.tr("Parent folders"))
                .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8).padding(.vertical, 5)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(parents, id: \.self) { url in
                        row(url, name: url == parents.last ? location.rootName : CloudLocation.title(for: url))
                    }
                }
            }
            .frame(height: CGFloat(min(parents.count, 8)) * 30)
            if let error = action.error {
                Text(error).foregroundStyle(.secondary).lineLimit(3).padding(6)
            }
            if action.opening { ProgressView().controlSize(.small) }
        }
        .font(.system(size: 13))
        .padding(8)
        .frame(width: 260)
        .onDisappear { action.stop() }
        .background { Button("") { dismiss() }.keyboardShortcut(.cancelAction).hidden() }
    }

    private func row(_ url: URL, name: String) -> some View {
        Button {
            action.open(url, app: app, pane: pane) { dismiss() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: url.path == "/" ? "internaldrive" : "folder")
                    .foregroundStyle(.secondary).frame(width: 17)
                Text(name).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).frame(height: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .toolbarHelp(L10n.tr("Open ") + url.path, identifier: .init("folder-open:" + url.path))
        .contextMenu { FolderActions(app: app, pane: pane, url: url) }
        .background(Color.primary.opacity(hovered == url ? 0.065 : 0), in: RoundedRectangle(cornerRadius: 6))
        .onHover { inside in
            if inside { hovered = url }
            else if hovered == url { hovered = nil }
        }
    }
}

private struct FolderPath {
    let url: URL

    // Keep the header cheap: no directory enumeration or volume probes on hover.
    var hasParent: Bool {
        let path = url.standardizedFileURL.path
        let parent = url.deletingLastPathComponent().path
        guard path != "/", parent != "/Volumes" else { return false }
        guard !CloudPaths.current.isRoot(url) else { return false }
        return !VaultLibrary.shared.mounted.values.contains { mounts in
            mounts.contains { $0.path == path }
        }
    }

    /// Mounted volume (under /Volumes) the pane is in, if any. Its crumbs start at the volume, not at the boot disk.
    var volumeRoot: URL? {
        if let entry = VaultLibrary.shared.owner(of: url) {
            return VaultLibrary.shared.mounted[entry.id]?.first { FileOperationSafety.RelativeRoot($0).relative(url) != nil } ?? entry.mount
        }
        let parts = url.standardizedFileURL.pathComponents
        guard parts.count >= 3, parts[1] == "Volumes" else { return nil }
        let v = URL(filePath: "/Volumes/" + parts[2])
        // The boot disk shows up as a symlink in /Volumes; treat it as the normal root.
        if (try? v.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true { return nil }
        return v
    }

    /// Cloud provider folder (iCloud Drive, Google Drive, ...) the pane is in, if any. Its crumbs start at the provider.
    private var cloudRoot: CloudLocation? { CloudLocation.containing(url) }

    var rootName: String {
        if let entry = VaultLibrary.shared.owner(of: url) { return entry.name }
        if let c = cloudRoot { return c.name }
        return volumeRoot?.lastPathComponent ?? FileManager.default.displayName(atPath: "/")
    }

    var crumbs: [URL] {
        let base = cloudRoot?.url ?? volumeRoot ?? URL(filePath: "/")
        if let documents = CloudPaths.current.appRoot(containing: url) {
            var list = [url]
            while let last = list.last, last.path != documents.path {
                list.append(last.deletingLastPathComponent())
            }
            return [base] + list.reversed()
        }
        var list: [URL] = [base]
        var cur = base
        let skip = base.standardizedFileURL.pathComponents.count
        for part in url.standardizedFileURL.pathComponents.dropFirst(skip) {
            cur = cur.appending(path: part)
            list.append(cur)
        }
        return list
    }
}
