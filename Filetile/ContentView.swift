import SwiftUI

struct ContentView: View {
    let app: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("appearance") private var appearance = 2
    @AppStorage("accent") private var accent = 0
    @AppStorage("showSidebar") private var showSidebar = true
    @AppStorage("textSize") private var textSize = 1

    /// Sets the appearance on the whole app. `preferredColorScheme(nil)` does not reset the window after Light or Dark was chosen.
    static func applyAppearance(_ value: Int) {
        NSApp.appearance = value == 0 ? NSAppearance(named: .aqua) : (value == 1 ? NSAppearance(named: .darkAqua) : nil)
    }

    var body: some View {
        @Bindable var model = app
        let pane = app.active

        NavigationSplitView(columnVisibility: $model.sidebarVisibility) {
            SidebarView(app: app)
                .navigationSplitViewColumnWidth(min: 160, ideal: 200 * UIScale.value(textSize), max: 420)
                .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 34) }
                .background { SidebarSurface().ignoresSafeArea() }
        } detail: {
            VStack(spacing: 0) {
                CustomToolbar(app: app)
                    .padding(.leading, app.sidebarVisibility == .detailOnly && !app.toolbarModel.contains("sidebar") ? 36 * UIScale.value(textSize) : 0)
                    .padding(.top, app.sidebarVisibility == .detailOnly ? 16 : 0)
                    .overlay(alignment: .leading) {
                        if app.sidebarVisibility == .detailOnly && !app.toolbarModel.contains("sidebar") {
                            Button { app.sidebarVisibility = .all } label: {
                                Image(systemName: "sidebar.left")
                                    .font(.system(size: 16 * UIScale.value(textSize), weight: .light))
                                    .foregroundStyle(Color.primary.opacity(0.6))
                                    .frame(width: 32 * UIScale.value(textSize))
                                    .toolbarFace(scale: UIScale.value(textSize), showsLabels: app.toolbarModel.showLabels)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(L10n.tr("Show Sidebar"))
                            .padding(.leading, 10)
                            .padding(.top, 16)
                        }
                    }
                Divider()
                HStack(spacing: 0) {
                    DualPaneView(app: app)
                    if app.showInfo {
                        Divider()
                        InfoPanel(app: app)
                    }
                }
                    .alert(ProductInfo.name, isPresented: Binding(
                        get: { app.alert != nil },
                        set: { if !$0 { app.alert = nil } }
                    )) {
                        Button(L10n.tr("OK")) {}
                    } message: {
                        Text(app.alert ?? "")
                    }
            }
            .ignoresSafeArea(.container, edges: .top)
        }
        .overlay(alignment: .bottom) {
            if app.showShortcuts {
                ShortcutsPanel(app: app).transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(app.showShortcuts ? .easeOut(duration: 0.16) : .easeIn(duration: 0.10), value: app.showShortcuts)
        .overlay(alignment: .bottom) {
            if let notice = app.notice {
                OperationNotice(app: app, notice: notice).id(notice.id).padding(.bottom, 44)
            } else {
                ActionsHint(app: app).padding(.bottom, 52)
            }
        }
        .overlay {
            ZStack {
                if app.showPalette { CommandPalette(app: app).transition(.opacity) }
            }
            .animation(app.showPalette ? .easeOut(duration: 0.16) : .easeIn(duration: 0.10), value: app.showPalette)
        }
        .onAppear {
            Self.applyAppearance(appearance)
            FolderAccess.askOnFirstLaunch(app)
        }
        .onChange(of: appearance) { _, v in Self.applyAppearance(v) }
        .tint(SettingsView.accents[min(max(accent, 0), SettingsView.accents.count - 1)])
        .navigationTitle(pane.title)
        .toolbar(removing: .sidebarToggle)
        // Preserve the toolbar host while native popovers are open. Replacing
        // NSToolbar during presentation immediately dismisses those popovers.
        .toolbarVisibility(.hidden, for: .automatic)
        .background {
            // Keyboard shortcuts (the toolbar buttons are drawn by CustomToolbar).
            Group {
                Button(L10n.tr("Back")) { app.active.goBack() }.keyboardShortcut(.leftArrow, modifiers: .command)
                Button(L10n.tr("Forward")) { app.active.goForward() }.keyboardShortcut(.rightArrow, modifiers: .command)
                Button(L10n.tr("Hidden")) { app.active.toggleHidden() }.keyboardShortcut(".", modifiers: [.command, .shift])
                Button(L10n.tr("Reload")) { app.active.load() }.keyboardShortcut(FileMenuCommand.refresh.shortcut)
                if app.showPalette {
                    Button(L10n.tr("Close Palette")) { app.showPalette = false }.keyboardShortcut(.escape, modifiers: [])
                } else if app.showShortcuts {
                    Button(L10n.tr("Close Shortcuts")) { app.showShortcuts = false }.keyboardShortcut(.escape, modifiers: [])
                }
            }
            .opacity(0)
            .allowsHitTesting(false)
        }
        .sheet(item: Binding(
            get: { app.transfers.pending },
            set: { _ in }
        )) { request in
            ConflictSheet(request: request, manager: app.transfers)
        }
        .modifier(AppAlerts(app: app))
        .task {
            app.network.onError = { app.alert = $0 }
            app.network.onMounted = { app.active.navigate(to: $0) }
            app.network.start()
        }
        .modifier(ToolPanels(app: app))
        .sheet(item: $model.encryptedCopyRequest) { EncryptedCopySheet(app: app, request: $0) }
        .sheet(item: $model.vaultPrompt) { VaultSheet(prompt: $0) }
        .sheet(isPresented: $model.showConnect) {
            ConnectSheet(app: app)
        }
        .floatingPanel(isPresented: $model.showSearchPopup) {
            SearchPopup(app: app, pane: app.active)
        }
        .floatingPanel(isPresented: $model.showFolderAccess) {
            FolderAccessPrompt()
        }
        .floatingPanel(isPresented: Binding(get: { model.report != nil }, set: { if !$0 { model.report = nil } })) {
            ReportPanel(app: app)
        }
        .floatingPanel(isPresented: Binding(get: { model.largeFiles != nil }, set: { if !$0 { model.largeFiles = nil } })) {
            LargeFilesPanel(app: app)
        }
        .floatingPanel(isPresented: Binding(get: { model.sync != nil }, set: { if !$0 { model.sync = nil } })) {
            SyncPanel(app: app)
        }
        .floatingPanel(isPresented: Binding(get: { app.pendingPaneChoice != nil }, set: { if !$0 { app.pendingPaneChoice = nil } })) {
            if let choice = app.pendingPaneChoice { PaneChoiceView(choice: choice, app: app) }
        }
        .floatingPanel(isPresented: $model.showCustomize) {
            CustomizeSheet(app: app)
        }
        .transaction { if reduceMotion { $0.disablesAnimations = true; $0.animation = nil } }
        .onChange(of: showSidebar) { _, v in app.sidebarVisibility = v ? .all : .detailOnly }
        .onChange(of: pane.selection) { _, _ in app.refreshQuickLook() }
        .onChange(of: pane.id) { _, _ in app.refreshQuickLook() }
        .onChange(of: pane.currentURL) { _, _ in app.refreshQuickLook() }
        .onChange(of: app.sidebarVisibility) { _, v in showSidebar = (v != .detailOnly) }
    }
}

private struct OperationNotice: View {
    let app: AppModel
    let notice: AppModel.Notice
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var hovered = false

    var body: some View {
        HStack(spacing: 12) {
            Text(notice.text).lineLimit(1).truncationMode(.middle)
            if let id = notice.undoID, id == app.undoSteps.last?.id {
                Button(L10n.tr("Undo")) {
                    app.notice = nil
                    app.undoFileOperation(ifCurrent: id)
                }.disabled(!app.canUndoFileOperation)
            } else if let url = notice.output {
                Button(L10n.tr("Show")) {
                    app.notice = nil
                    app.active.navigateSelecting(url)
                }
            }
        }
        .font(.callout).buttonStyle(.link)
        .padding(.vertical, 8).padding(.horizontal, 16)
        .background(.regularMaterial, in: Capsule()).shadow(color: .black.opacity(0.10), radius: 4, y: 2)
        .onHover { hovered = $0 }
        .task(id: hovered) {
            guard !hovered else { return }
            do { try await Task.sleep(for: .seconds(voiceOver ? 8 : 3)) } catch { return }
            if app.notice?.id == notice.id { app.notice = nil }
        }
    }
}

struct PaneContainer: View {
    let app: AppModel
    let group: PaneGroup

    init(app: AppModel, group: PaneGroup) { self.app = app; self.group = group }
    init(app: AppModel, index: Int) { self.init(app: app, group: app.groups[index]) }

    var body: some View {
        VStack(spacing: 0) {
            TabStrip(group: group, app: app)
            FileListView(pane: group.current, app: app).id(group.current.id)
        }
        .frame(minWidth: 280)
        .overlay {
            if app.paneDrag != nil { PaneDropSurface(app: app, groupID: group.id) }
        }
        .simultaneousGesture(TapGesture().onEnded { app.activate(group.current) })
    }
}

struct TabStrip: View {
    let group: PaneGroup
    let app: AppModel
    @AppStorage("textSize") private var textSize = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredTab: UUID?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    private var closeTitle: String {
        group.tabs.count > 1 ? L10n.tr("Close Tab") : (app.groups.count > 1 ? L10n.tr("Close Pane") : L10n.tr("Close Window"))
    }

    var body: some View {
        HStack(spacing: 0) {
            if app.dual {
                PaneDragHandle(app: app, groupID: group.id)
                    .frame(width: 24 * UIScale.value(textSize), height: 28 * UIScale.value(textSize))
                    .padding(.leading, 3)
            }
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(group.tabs.enumerated()), id: \.element.id) { i, tab in
                            let name = tab.title
                            let active = i == group.selected && app.activeGroup.id == group.id
                            HStack(spacing: 6) {
                                Text(name).fontWeight(active ? .semibold : .regular).lineLimit(1)
                                    .toolbarHelp(tab.currentURL.isFileURL ? tab.currentURL.path : name, identifier: .init("tab-title-" + tab.id.uuidString))
                                // Reserve the close slot so hovering never shifts adjacent tabs.
                                Color.clear.frame(width: 20, height: 20)
                                    .overlay {
                                        if hoveredTab == tab.id || voiceOverEnabled {
                                            Button { app.closeTab(in: group, at: i) } label: {
                                                Image(systemName: "xmark").font(.caption2)
                                                    .frame(width: 20, height: 20)
                                                    .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel(closeTitle)
                                            .toolbarHelp(closeTitle)
                                        }
                                    }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .frame(maxWidth: 170)
                            .background(active ? Color.filetile.opacity(0.14) : (i == group.selected ? Color.primary.opacity(0.09) : Color.clear),
                                        in: RoundedRectangle(cornerRadius: 6))
                            .overlay(alignment: .bottom) {
                                if active {
                                    Capsule().fill(Color.filetile).frame(width: 18, height: 2)
                                        .allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: hoveredTab == tab.id)
                            .contentShape(Rectangle())
                            .onHover { inside in
                                if inside { hoveredTab = tab.id }
                                else if hoveredTab == tab.id { hoveredTab = nil }
                            }
                            .onTapGesture { group.selected = i; app.activate(tab) }
                            .draggable(tab.id.uuidString)
                            .dropDestination(for: String.self) { values, _ in
                                guard let value = values.first, let id = UUID(uuidString: value) else { return false }
                                group.reorder(id, before: tab.id)
                                return true
                            }
                            .contextMenu {
                                Button(L10n.tr("Open in New Window")) { app.openWindow?(tab.currentURL) }
                                Button(closeTitle) { app.closeTab(in: group, at: i) }
                                Button(L10n.tr("Reopen Closed Tab")) { group.reopen() }.disabled(!group.canReopen)
                            }
                            .overlay { TabFileHover(app: app, group: group, tab: tab) }
                            .id(tab.id)
                        }
                    }
                    .padding(.leading, 8)
                    .padding(.vertical, 4)
                }
                .onChange(of: group.current.id, initial: true) { _, id in
                    proxy.scrollTo(id)
                }
            }
            // Keep the only New Tab button reachable even when the strip overflows.
            Button {
                group.newTab()
                app.activate(group.current)
            } label: {
                Image(systemName: "plus")
                    .frame(width: 30 * UIScale.value(textSize), height: 26 * UIScale.value(textSize))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tr("New Tab"))
            .help(L10n.tr("New Tab (⌘T)"))
        }
        .font(.system(size: 12 * UIScale.value(textSize)))
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

/// Retains the existing view name while rendering an arbitrary split tree.
struct DualPaneView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let app: AppModel
    var body: some View {
        GeometryReader { geometry in
            let tree = app.focusedPaneID.map { PaneLayout.pane($0) } ?? app.layout
            let minimum = tree.minimumSize
            ScrollView([.horizontal, .vertical]) {
                PaneLayoutView(app: app, node: tree)
                    .frame(width: max(geometry.size.width, minimum.width),
                           height: max(geometry.size.height, minimum.height))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: app.groups.count)
            }
        }
    }
}

struct PaneLayoutView: View {
    let app: AppModel
    let node: PaneLayout

    var body: some View {
        switch node {
        case .pane(let id):
            if let group = app.groups.first(where: { $0.id == id }) { PaneContainer(app: app, group: group) }
        case .split(let id, let axis, let ratio, let first, let second):
            GeometryReader { geometry in
                let vertical = axis == .vertical
                let available = max((vertical ? geometry.size.width : geometry.size.height) - 7, 1)
                let lo = (vertical ? first.minimumSize.width : first.minimumSize.height) / available
                let hi = 1 - (vertical ? second.minimumSize.width : second.minimumSize.height) / available
                let fraction = min(max(ratio, lo), max(lo, hi))
                let stack = vertical ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                stack {
                    AnyView(PaneLayoutView(app: app, node: first))
                        .frame(width: vertical ? available * fraction : nil, height: vertical ? nil : available * fraction)
                    PaneDivider(axis: axis, fraction: fraction, available: available,
                                onResize: { value in
                                    app.layout = app.layout.resizing(id, ratio: min(max(value, lo), max(lo, hi)))
                                }, onFinish: { app.saveSession() }, onBalance: {
                                    app.layout = app.layout.resizing(id, ratio: 0.5)
                                    app.saveSession()
                                })
                        .frame(width: vertical ? 7 : nil, height: vertical ? nil : 7)
                    AnyView(PaneLayoutView(app: app, node: second))
                        .frame(width: vertical ? available * (1 - fraction) : nil, height: vertical ? nil : available * (1 - fraction))
                }
            }
        }
    }
}

/// The alerts live in their own modifier so the main view body stays quick to type-check.
struct AppAlerts: ViewModifier {
    let app: AppModel

    func body(content: Content) -> some View {
        content
            .alert(L10n.tr("Delete Immediately?"), isPresented: Binding(
            get: { app.pendingDelete != nil },
            set: { if !$0 { app.pendingDelete = nil } }
        )) {
            Button(L10n.tr("Delete"), role: .destructive) { app.confirmDelete() }
            Button(L10n.tr("Cancel"), role: .cancel) { app.pendingDelete = nil }.keyboardShortcut(.defaultAction)
        } message: {
            let urls = app.pendingDelete ?? []
            Text(urls.count == 1
                 ? L10n.tr("\"\(urls[0].lastPathComponent)\" will be deleted right away. You can't undo this.")
                 : L10n.tr("\(urls.count) items will be deleted right away. You can't undo this."))
        }
        .alert(L10n.tr("Delete Tag?"), isPresented: Binding(
            get: { app.pendingTagDeletion != nil }, set: { if !$0 { app.pendingTagDeletion = nil } }
        ), presenting: app.pendingTagDeletion) { name in
            Button(L10n.tr("Delete Tag"), role: .destructive) { app.deleteTag(name) }
            Button(L10n.tr("Cancel"), role: .cancel) {}.keyboardShortcut(.defaultAction)
        } message: { name in
            Text(L10n.tr("Remove “\(name)” from files and folders and from Filetile? Files and other tags are kept. Items on offline or unindexed disks are updated when Filetile finds them."))
        }
        .alert(app.pendingTrashDeletion?.title ?? L10n.tr("Empty Trash?"), isPresented: Binding(
            get: { app.pendingTrashDeletion != nil },
            set: { if !$0 { app.pendingTrashDeletion = nil } }
        )) {
            Button(app.pendingTrashDeletion?.emptying == true ? L10n.tr("Empty Trash") : L10n.tr("Delete Permanently"), role: .destructive) {
                app.confirmTrashDeletion()
            }
            Button(L10n.tr("Cancel"), role: .cancel) { app.pendingTrashDeletion = nil }
                .keyboardShortcut(.defaultAction)
        } message: {
            Text(app.pendingTrashDeletion?.message ?? "")
        }
    }
}

/// Dialogs for image tools, batch rename and project folders, kept out of ContentView.body for the same reason.
private struct ToolPanels: ViewModifier {
    let app: AppModel

    func body(content: Content) -> some View {
        content
        .sheet(isPresented: Binding(get: { app.newTagTargets != nil }, set: { if !$0 { app.newTagTargets = nil } })) {
            if let targets = app.newTagTargets {
                NewSidebarTagSheet { name in app.applyNamedTag(name, to: targets) }
            }
        }
        .sheet(isPresented: Binding(get: { app.cropURL != nil }, set: { if !$0 { app.cropURL = nil } })) {
            if let url = app.cropURL { CropResizeSheet(url: url, app: app) }
        }
        .floatingPanel(isPresented: Binding(get: { app.projectDialog }, set: { app.projectDialog = $0 })) {
            ProjectFolderSheet(app: app)
        }
        .floatingPanel(isPresented: Binding(get: { app.savedSearchDialog != nil }, set: { if !$0 { app.savedSearchDialog = nil } })) {
            if let search = app.savedSearchDialog { SavedSearchSheet(app: app, initial: search) }
        }
        .floatingPanel(isPresented: Binding(get: { app.archiveFolder != nil }, set: { if !$0 { app.archiveFolder = nil } })) {
            if let folder = app.archiveFolder { ArchiveSheet(app: app, folder: folder) }
        }
        .floatingPanel(isPresented: Binding(get: { app.optimizeURLs != nil }, set: { if !$0 { app.optimizeURLs = nil } })) {
            if let urls = app.optimizeURLs { OptimizeSheet(app: app, urls: urls) }
        }
        .sheet(isPresented: Binding(get: { app.managedArchive != nil }, set: { if !$0 { app.managedArchive = nil } })) {
            if let url = app.managedArchive { ArchiveContentsSheet(archive: url, app: app) }
        }
        .sheet(isPresented: Binding(get: { app.batchRename != nil }, set: { if !$0 { app.batchRename = nil } })) {
            if let urls = app.batchRename { BatchRenameSheet(app: app, urls: urls) }
        }
    }
}
