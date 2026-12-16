import SwiftUI
import ServiceManagement

/// Standard macOS controls, grouped without changing existing preference identities.
struct SettingsView: View {
    let app: AppModel?
    enum Page: String, CaseIterable, Identifiable {
        case general = "General", appearance = "Appearance", browsing = "Browsing"
        case window = "Window & Toolbar", updates = "Updates", access = "Folder Access", about = "About"
        var id: Self { self }
        var symbol: String {
            switch self {
            case .general: "gearshape"
            case .appearance: "paintpalette"
            case .browsing: "list.bullet"
            case .window: "macwindow"
            case .updates: "arrow.down.circle"
            case .access: "folder.badge.gearshape"
            case .about: "info.circle"
            }
        }
    }
    static let pageKey = "settings.lastPage"
    @State private var page: Page
    @AppStorage(UsageCounts.preference) private var usageCounts = false
    @AppStorage(NewWindowFolder.key) private var initialPath = ""
    @AppStorage("showInfoPanel") private var defaultInfo = false
    @AppStorage("toolbar.showLabels.v1") private var defaultLabels = true

    init(app: AppModel?, page: Page? = nil) {
        self.app = app
        _page = State(initialValue: page ?? UserDefaults.standard.string(forKey: Self.pageKey).flatMap(Page.init(rawValue:)) ?? .general)
    }
    @AppStorage("appearance") private var appearance = 2
    @AppStorage("accent") private var accent = 0
    @AppStorage("textSize") private var textSize = 1
    @AppStorage("listRowHeight") private var listRowHeight = 25.0
    @AppStorage("gridIconSize") private var gridIconSize = 52.0
    @AppStorage("showExtensions") private var showExtensions = true
    @AppStorage("iconPreviews") private var iconPreviews = false
    @AppStorage("striped") private var striped = true
    @AppStorage("foldersFirst") private var foldersFirst = true
    @AppStorage("calculateFolderSizes") private var calcFolderSizes = false
    @AppStorage("statusBar") private var statusBar = true
    @AppStorage("startDual") private var startDual = true
    @AppStorage("showDropStack") private var showDropStack = true
    @AppStorage("showSidebar") private var showSidebar = true
    @AppStorage("showHidden") private var showHidden = false
    @State private var language = L10n.selection()
    @State private var loginError: String?
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    static let accents: [Color] = [.blue, .purple, Color(red: 1.0, green: 0.16, blue: 0.67), .red, .orange, .green, .gray]
    static let sizeNames = ["S", "M", "L", "XL", "Turbo"]
    private var s: CGFloat { UIScale.value(textSize) }

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Page.allCases) { item in
                            Button { page = item } label: {
                                Label(L10n.key(item.rawValue), systemImage: item.symbol)
                                    .font(.system(size: 13, weight: page == item ? .semibold : .regular))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 10).padding(.vertical, 9)
                                    .contentShape(Rectangle())
                                    .background(page == item ? Color.accentColor.opacity(0.16) : Color.clear,
                                                in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(page == item ? .isSelected : [])
                        }
                    }.padding(8)
                }
                .frame(width: min(190, geometry.size.width * 0.32))
                .background(Color(nsColor: .controlBackgroundColor))
                Divider()
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.key(page.rawValue)).font(.title2.bold())
                    Form { pageContent }
                        .formStyle(.grouped)
                }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 590, idealWidth: 740, minHeight: 400, idealHeight: 530)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(Self.accents[min(max(accent, 0), Self.accents.count - 1)])
        .onChange(of: page) { _, value in UserDefaults.standard.set(value.rawValue, forKey: Self.pageKey) }
        .onAppear { DisplayPreferences.migrate(); ContentView.applyAppearance(appearance) }
        .onChange(of: appearance) { _, value in ContentView.applyAppearance(value) }
        .onChange(of: showHidden) { _, value in app?.setHidden(value) }
        .onChange(of: calcFolderSizes) { _, _ in app?.reloadPanes() }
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

    @ViewBuilder private var pageContent: some View {
        switch page {
        case .general:
            Section(L10n.tr("Language")) {
                Picker(L10n.tr("Interface language"), selection: $language) {
                    ForEach(L10n.Language.allCases) { Text($0.title).tag($0) }
                }
                .onChange(of: language) { _, value in L10n.save(value) }
                if language != L10n.launchSelection {
                    Text(L10n.tr("Quit and reopen Filetile to apply the new language to all windows and menus."))
                        .font(.callout).foregroundStyle(.secondary)
                    Button(L10n.tr("Quit Filetile")) { NSApp.terminate(nil) }
                        .disabled(AppModel.hasActiveFileOperations)
                }
            }
            Section(L10n.tr("Startup")) {
                Toggle(L10n.tr("Launch at login"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do {
                            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                            loginError = nil
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                            loginError = error.localizedDescription
                        }
                    }
                if let loginError { Text(loginError).foregroundStyle(.secondary) }
            }
        case .appearance:
            Section {
                Picker(L10n.tr("Appearance"), selection: $appearance) {
                    Text(L10n.tr("Light")).tag(0); Text(L10n.tr("Dark")).tag(1); Text(L10n.tr("Auto")).tag(2)
                }
                Picker(L10n.tr("Accent colour"), selection: $accent) {
                    ForEach(Array(["Blue", "Purple", "Pink", "Red", "Orange", "Green", "Grey"].enumerated()), id: \.offset) { i, title in
                        Text(L10n.key(title)).tag(i)
                    }
                }.onChange(of: accent) { _, value in AccentStore.shared.index = value }
                Picker(L10n.tr("Text size"), selection: $textSize) {
                    ForEach(Array(Self.sizeNames.enumerated()), id: \.offset) { i, name in Text(L10n.key(name)).tag(i) }
                }
            }
        case .browsing:
            Section(L10n.tr("Size")) {
                Slider(value: $listRowHeight, in: 20...56, step: 1) {
                    Text(L10n.tr("List row height: \(Int(listRowHeight))"))
                }
                Slider(value: $gridIconSize, in: 32...128, step: 4) {
                    Text(L10n.tr("Grid icon size: \(Int(gridIconSize))"))
                }
            }
            Section(L10n.tr("Files")) {
                Toggle(L10n.tr("Show hidden files"), isOn: $showHidden)
                Toggle(L10n.tr("Show file extensions"), isOn: $showExtensions)
                Toggle(L10n.tr("Show file thumbnails"), isOn: $iconPreviews)
                Text(L10n.tr("Thumbnails load as files become visible. Space still opens system Quick Look."))
                    .font(.caption).foregroundStyle(.secondary)
                Toggle(L10n.tr("Alternating row colours"), isOn: $striped)
                Toggle(L10n.tr("Keep folders on top"), isOn: $foldersFirst)
                Toggle(L10n.tr("Calculate all folder sizes"), isOn: $calcFolderSizes)
            }
        case .window:
            Section(L10n.tr("New windows")) {
                LabeledContent(L10n.tr("Starting folder")) {
                    Menu {
                        Button(L10n.tr("Home")) { initialPath = "" }
                        Button(L10n.tr("Choose Folder…")) { chooseInitialFolder() }
                    } label: {
                        Text(initialPath.isEmpty ? L10n.tr("Home") : URL(fileURLWithPath: initialPath).lastPathComponent)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .help(initialPath.isEmpty ? FileManager.default.homeDirectoryForCurrentUser.path : initialPath)
                }
                Toggle(L10n.tr("Open new windows with two panes"), isOn: $startDual)
                Text(L10n.tr("These defaults apply to new windows. Restored windows keep their folders and pane layout."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Toggle(L10n.tr("Show item count, available space and total capacity"), isOn: $statusBar)
                Toggle(L10n.tr("Show sidebar"), isOn: $showSidebar)
                Toggle(L10n.tr("Show Drop Stack in sidebar"), isOn: $showDropStack)
                Toggle(L10n.tr("Show info panel"), isOn: Binding(get: { app?.showInfo ?? defaultInfo }, set: { defaultInfo = $0; app?.showInfo = $0 }))
            }
            Section(L10n.tr("Toolbar")) {
                Toggle(L10n.tr("Show labels"), isOn: Binding(
                    get: { app?.toolbarModel.showLabels ?? defaultLabels },
                    set: { defaultLabels = $0; app?.toolbarModel.showLabels = $0; app?.toolbarModel.save() }))
                Button(L10n.tr("Customize Toolbar…")) {
                    SettingsCenter.shared.customizeToolbar()
                }.disabled(app == nil)
            }
        case .updates:
            Section {
                Toggle(L10n.tr("Automatically check for and install updates"), isOn: Binding(
                    get: { UpdateChecker.shared.automaticallyUpdates }, set: { UpdateChecker.shared.setAutomaticUpdates($0) }))
                Text(L10n.tr("Updates download in the background and install when you quit. You can also check and install now."))
                    .font(.callout).foregroundStyle(.secondary)
                Button(L10n.tr("Check for updates…")) { UpdateChecker.shared.check() }.disabled(!UpdateChecker.shared.canCheck)
                Text(UpdateChecker.shared.message).foregroundStyle(.secondary)
                if let date = UpdateChecker.shared.lastCheck {
                    Text(L10n.tr("Last checked: \(date.formatted(date: .abbreviated, time: .shortened))"))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        case .access:
            Section { FolderAccessBox(scale: min(s, 1.2)) }
        case .about:
            Section {
                Text("\(ProductInfo.name) \(ProductInfo.version)").font(.headline)
                Text(Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String ?? "")
                    .font(.caption).foregroundStyle(.secondary)
                Link(L10n.tr("Project on GitHub"), destination: URL(string: "https://github.com/\(UpdateChecker.repo)")!)
                Link(L10n.tr("Release notes"), destination: URL(string: "https://github.com/\(UpdateChecker.repo)/releases")!)
                Link(SupportLink.review.title, destination: SupportLink.review.url)
            }
            Section {
                Toggle(L10n.tr("Share anonymous usage counts"), isOn: Binding(
                    get: { usageCounts }, set: { UsageCounts.shared.setEnabled($0) }))
                Text(L10n.tr("Off by default. If enabled, Filetile counts your first opt-in, daily activity and returns on days 7 and 30 via Cloudflare. No file names, paths or device IDs are sent. Turn this off at any time."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}
