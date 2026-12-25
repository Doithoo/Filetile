import SwiftUI
import ServiceManagement

/// Standard macOS controls, grouped without changing existing preference identities.
struct SettingsView: View {
    let app: AppModel?
    @State private var query = ""
    static let pageKey = "settings.lastPage"
    static let initialSize = CGSize(width: 770, height: 580)
    @State private var page: Page
    @AppStorage(UsageCounts.preference) private var usageCounts = false
    @AppStorage(NewWindowFolder.key) private var initialPath = ""
    @AppStorage("showInfoPanel") private var defaultInfo = false
    @AppStorage("toolbar.showLabels.v1") private var defaultLabels = true

    init(app: AppModel?, page: Page? = nil) {
        self.app = app
        _page = State(initialValue: page ?? Page.restored(UserDefaults.standard.string(forKey: Self.pageKey)))
    }
    @AppStorage("appearance") private var appearance = 2
    @AppStorage("accent") private var accent = 0
    @AppStorage("textSize") private var textSize = UIScale.defaultIndex
    @AppStorage("listRowHeight") private var listRowHeight = DisplayPreferences.defaultRow
    @AppStorage("gridIconSize") private var gridIconSize = DisplayPreferences.defaultGrid
    @AppStorage("showExtensions") private var showExtensions = true
    @AppStorage("iconPreviews") private var iconPreviews = false
    @AppStorage("striped") private var striped = true
    @AppStorage("foldersFirst") private var foldersFirst = true
    @AppStorage("calculateFolderSizes") private var calcFolderSizes = false
    @AppStorage("statusBar") private var statusBar = true
    @AppStorage("startDual") private var startDual = true
    @AppStorage("showDropStack") private var showDropStack = true
    @AppStorage(AirDropController.sidebarKey) private var showAirDrop = true
    @AppStorage("showSidebar") private var showSidebar = true
    @AppStorage("showHidden") private var showHidden = false
    @State private var language = L10n.selection()
    @State private var loginError: String?
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    static let accents: [Color] = [.blue, .purple, Color(red: 1.0, green: 0.16, blue: 0.67), .red, .orange, .green, .gray]
    private var searching: Bool { query.contains { !$0.isWhitespace } }
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                sidebar
                    .frame(width: min(213, geometry.size.width * 0.32))
                    .background(Color.primary.opacity(0.025))
                Divider().opacity(contrast == .increased ? 1 : 0.6)
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 590, idealWidth: Self.initialSize.width, minHeight: 400, idealHeight: Self.initialSize.height)
        .background(Color.primary.opacity(0.027))
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea(.container, edges: .top)
        .tint(Self.accents[min(max(accent, 0), Self.accents.count - 1)])
        .onChange(of: page) { _, value in UserDefaults.standard.set(value.rawValue, forKey: Self.pageKey) }
        .onAppear { DisplayPreferences.migrate(); ContentView.applyAppearance(appearance) }
        .onChange(of: appearance) { _, value in ContentView.applyAppearance(value) }
        .onChange(of: accent) { _, value in AccentStore.shared.index = value }
        .onChange(of: showHidden) { _, value in app?.setHidden(value) }
        .onChange(of: calcFolderSizes) { _, _ in app?.reloadPanes() }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            WindowDragArea().frame(height: 54)
            SettingsSearchField(query: $query)
                .frame(height: 28)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(Page.allCases) { item in
                        let selected = page == item && !searching
                        Button {
                            query = ""
                            page = item
                            SettingsCenter.shared.window?.makeFirstResponder(nil)
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: item.icon.symbol)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.white)
                                    .frame(width: 22, height: 22)
                                    .background(item.icon.color.gradient, in: RoundedRectangle(cornerRadius: 6))
                                    .accessibilityHidden(true)
                                Text(item.title).lineLimit(1).allowsTightening(true)
                            }
                            .padding(.horizontal, 9)
                            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                            .contentShape(Rectangle())
                            .background { SidebarSelection(selected: selected) }
                        }
                        .buttonStyle(.plain)
                        .toolbarHelp(item.title, identifier: .init("settings-page-" + item.rawValue))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 12)
            }
            Button { HelpCenter.shared.show(.guide) } label: {
                Label(L10n.tr("Filetile Help"), systemImage: "questionmark.circle")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24).padding(.vertical, 20)
        }
    }

    private var detail: some View {
        let groups = searching ? Item.results(for: query) : page.groups
        return VStack(alignment: .leading, spacing: 0) {
            Text(searching ? L10n.tr("Search Results") : page.title)
                .font(.system(size: 20, weight: .bold))
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .frame(height: 62)
                .background(WindowDragArea())
            if groups.isEmpty {
                ContentUnavailableView {
                    Label(L10n.tr("No matching settings"), systemImage: "magnifyingglass")
                } description: {
                    Text(L10n.tr("Try another word or choose a category."))
                } actions: {
                    Button(L10n.tr("Clear Search")) { query = "" }
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        ForEach(groups) { group in settingsGroup(group) }
                    }
                    .frame(maxWidth: 620)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24).padding(.bottom, 24)
                }
                .id(searching ? "search:" + query : page.rawValue)
            }
        }
    }

    private func settingsGroup(_ group: SettingGroup) -> some View {
        let showSizes = group.items.contains { $0 == .text || $0 == .rowHeight || $0 == .iconSize }
        return VStack(alignment: .leading, spacing: 7) {
            if let heading = group.heading {
                HStack {
                    Text(heading).font(.headline).accessibilityAddTraits(.isHeader)
                    if showSizes && !searching {
                        Spacer()
                        Button(L10n.tr("Restore Default Sizes")) {
                            textSize = UIScale.defaultIndex
                            listRowHeight = DisplayPreferences.defaultRow
                            gridIconSize = DisplayPreferences.defaultGrid
                        }
                        .controlSize(.small)
                        .tint(.primary)
                        .toolbarHelp(L10n.tr("Restore Default Sizes"), identifier: .init("settings-reset-sizes"))
                        .disabled(textSize == UIScale.defaultIndex && listRowHeight == DisplayPreferences.defaultRow
                                  && gridIconSize == DisplayPreferences.defaultGrid)
                    }
                }
            }
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(group.items) { item in
                        if item != group.items.first { Divider() }
                        row(item)
                            .frame(maxWidth: .infinity, minHeight: 25, alignment: .leading)
                            .padding(.vertical, 10)
                    }
                }
                if showSizes {
                    SettingsSizePreview(scale: UIScale.value(textSize),
                                        row: DisplayPreferences.rowHeight(listRowHeight),
                                        grid: DisplayPreferences.gridIconSize(gridIconSize),
                                        striped: striped, items: group.items)
                        .frame(minWidth: 136, maxWidth: 184)
                        .padding(.vertical, 12)
                }
            }
            .padding(.horizontal, 14)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(Color.primary.opacity(contrast == .increased ? 0.5 : 0.10), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            if let note = group.note { hint(note) }
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func chooseInitialFolder() {
        guard let window = SettingsCenter.shared.window else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = NewWindowFolder.resolve()
        panel.beginSheetModal(for: window) { response in
            if response == .OK, let url = panel.url { initialPath = url.standardizedFileURL.path }
        }
    }

    @ViewBuilder private func row(_ item: Item) -> some View {
        switch item {
        case .language:
            VStack(alignment: .leading, spacing: 8) {
                valueMenu(item, value: language.title) {
                    Picker(item.title, selection: $language) {
                        ForEach(L10n.Language.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden()
                }
                .onChange(of: language) { _, value in L10n.save(value) }
                if language != L10n.launchSelection {
                    hint(L10n.tr("Quit and reopen Filetile to apply the new language to all windows and menus."))
                    Button(L10n.tr("Quit Filetile")) { NSApp.terminate(nil) }.disabled(AppModel.hasActiveFileOperations)
                }
            }
        case .login:
            VStack(alignment: .leading) {
                settingSwitch(item, Binding(get: { launchAtLogin }, set: setLogin))
                if let loginError { hint(loginError) }
            }
        case .tips:
            @Bindable var guide = GettingStarted.shared
            settingSwitch(item, $guide.tipsEnabled)
        case .folder:
            let name = initialPath.isEmpty ? L10n.tr("Home") : URL(fileURLWithPath: initialPath).lastPathComponent
            valueMenu(item, value: name) {
                Button(L10n.tr("Home")) { initialPath = "" }
                Button(L10n.tr("Choose Folder…")) { chooseInitialFolder() }
            }
            .help(initialPath.isEmpty ? FileManager.default.homeDirectoryForCurrentUser.path : initialPath)
        case .layout:
            SettingsPreviewPicker(label: item.title, choices: [L10n.tr("Single pane"), L10n.tr("Two panes")],
                                  selection: Binding(get: { startDual ? 1 : 0 }, set: { startDual = $0 == 1 }),
                                  isLayout: true)
                .frame(maxWidth: .infinity).padding(.vertical, 6)
        case .theme:
            SettingsPreviewPicker(label: item.title, choices: [L10n.tr("Light"), L10n.tr("Dark"), L10n.tr("Auto")],
                                  selection: $appearance)
                .frame(maxWidth: .infinity).padding(.vertical, 6)
        case .accent:
            settingLine(item) { accentPicker }
        case .text:
            let points = UIScale.textPoints
            sizeControl(item, value: Binding(get: { UIScale.listFont(UIScale.value(textSize)) },
                                             set: { textSize = Int($0.rounded()) - points.lowerBound }),
                        range: Double(points.lowerBound)...Double(points.upperBound), step: 1)
        case .rowHeight:
            let side = Int(DisplayPreferences.iconSize(rowHeight: DisplayPreferences.rowHeight(listRowHeight)))
            sizeControl(item, value: Binding(get: { DisplayPreferences.rowHeight(listRowHeight) }, set: { listRowHeight = $0 }),
                        range: DisplayPreferences.rowRange, step: 1,
                        detail: L10n.tr("List icons: \(side) pt"))
        case .iconSize:
            sizeControl(item, value: Binding(get: { DisplayPreferences.gridIconSize(gridIconSize) }, set: { gridIconSize = $0 }),
                        range: DisplayPreferences.gridRange, step: DisplayPreferences.gridStep,
                        detail: L10n.tr("Only in Icon View (⌘1)."))
        case .stripes: settingSwitch(item, $striped)
        case .hidden: settingSwitch(item, $showHidden)
        case .extensions: settingSwitch(item, $showExtensions)
        case .thumbnails:
            settingSwitch(item, $iconPreviews, hint: L10n.tr("Thumbnails load as files become visible. Space still opens system Quick Look."))
        case .foldersFirst: settingSwitch(item, $foldersFirst)
        case .sizes: settingSwitch(item, $calcFolderSizes, hint: L10n.tr("Larger folders may take longer to measure."))
        case .sidebar: settingSwitch(item, $showSidebar)
        case .stack: settingSwitch(item, $showDropStack)
        case .airDrop: settingSwitch(item, $showAirDrop)
        case .info:
            settingSwitch(item, Binding(get: { app?.showInfo ?? defaultInfo },
                                             set: { defaultInfo = $0; app?.showInfo = $0 }))
        case .status:
            settingSwitch(item, $statusBar, hint: L10n.tr("Show item count, available space and total capacity"))
        case .labels:
            settingSwitch(item, Binding(
                get: { app?.toolbarModel.showLabels ?? defaultLabels },
                set: { defaultLabels = $0; app?.toolbarModel.showLabels = $0; app?.toolbarModel.save() }))
        case .customize:
            Button(item.title) { SettingsCenter.shared.customizeToolbar() }
                .disabled(app == nil)
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .disk: FolderAccessBox()
        case .counts:
            VStack(alignment: .leading, spacing: 8) {
                settingSwitch(item, Binding(get: { usageCounts }, set: { UsageCounts.shared.setEnabled($0) }))
                hint(L10n.tr("Off by default. If enabled, Filetile counts your first opt-in, daily activity and returns on days 7 and 30 via Cloudflare. No file names, paths or device IDs are sent. Turn this off at any time."))
            }
        case .version: versionRow
        case .automatic:
            VStack(alignment: .leading, spacing: 6) {
                settingSwitch(item, Binding(get: { UpdateChecker.shared.automaticallyUpdates },
                                                 set: { UpdateChecker.shared.setAutomaticUpdates($0) }))
                hint(L10n.tr("Updates download in the background and install when you quit. You can also check and install now."))
            }
        case .notes: link(item, .releases)
        case .project: link(item, .project)
        case .review: link(item, .review)
        }
    }

    private func settingLine<Control: View>(_ item: Item, hint detail: String? = nil,
                                             @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                if let detail { hint(detail) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control()
        }
    }

    private func valueMenu<Options: View>(_ item: Item, value: String,
                                          @ViewBuilder options: () -> Options) -> some View {
        settingLine(item) {
            Menu {
                options()
            } label: {
                HStack(spacing: 10) {
                    Text(verbatim: value).lineLimit(1).truncationMode(.middle)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 20, height: 20)
                        .background(Color.primary.opacity(contrast == .increased ? 0.16 : 0.075), in: Circle())
                }
                .foregroundStyle(.primary)
                .frame(minHeight: 24)
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .frame(maxWidth: 180, alignment: .trailing)
            .accessibilityLabel(item.title)
            .accessibilityValue(value)
        }
    }

    private func settingSwitch(_ item: Item, _ binding: Binding<Bool>, hint: String? = nil) -> some View {
        settingLine(item, hint: hint) {
            Toggle(item.title, isOn: binding)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .toolbarHelp(item.title, identifier: .init("settings-switch-" + item.rawValue))
                .accessibilityLabel(item.title)
        }
    }

    private func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private var accentPicker: some View {
        let names = ["Blue", "Purple", "Pink", "Red", "Orange", "Green", "Grey"]
        return HStack(spacing: 5) {
            ForEach(Self.accents.indices, id: \.self) { i in
                Button { accent = i } label: {
                    Circle().fill(Self.accents[i].gradient)
                        .frame(width: 21, height: 21)
                        .overlay {
                            if accent == i {
                                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white).shadow(radius: 1)
                            }
                        }
                        .frame(width: 24, height: 25).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(L10n.key(names[i]))
                .accessibilityLabel(L10n.key(names[i]))
                .accessibilityAddTraits(accent == i ? .isSelected : [])
            }
        }
    }

    private func sizeControl(_ item: Item, value: Binding<Double>, range: ClosedRange<Double>,
                             step: Double, detail: String? = nil) -> some View {
        let label = L10n.tr("\(Int(value.wrappedValue)) pt")
        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(item.title)
                Spacer(minLength: 4)
                Text(label).monospacedDigit().foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)
            if let detail { hint(detail).accessibilityHidden(true) }
            Slider(value: value, in: range, step: step)
                .toolbarHelp(item.title, identifier: .init("settings-size-" + item.rawValue))
                .accessibilityLabel(item.title)
                .accessibilityValue(label)
                .accessibilityHint(detail ?? "")
        }
    }

    private var versionRow: some View {
        let updater = UpdateChecker.shared
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ProductInfo.name).font(.title3.bold())
                    Text(ProductInfo.version).foregroundStyle(.secondary).textSelection(.enabled)
                }
                Spacer(minLength: 0)
                Button(Item.version.title) { updater.check() }.disabled(!updater.canCheck)
            }
            hint(updater.message)
            if let date = updater.lastCheck {
                hint(L10n.tr("Last checked: \(date.formatted(date: .abbreviated, time: .shortened))"))
            }
            if let copyright = Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String {
                hint(copyright)
            }
        }
    }

    private func link(_ item: Item, _ destination: SupportLink) -> some View {
        Link(destination: destination.url) {
            HStack {
                Text(item.title)
                Spacer()
                Image(systemName: "arrow.up.right").font(.callout)
            }.contentShape(Rectangle())
        }
    }
}
