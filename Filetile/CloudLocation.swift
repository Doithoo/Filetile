import AppKit
import Observation

/// Finder presents public app document folders alongside the contents of CloudDocs.
/// Their real URLs must survive opening, expanding, searching and dragging into them.
nonisolated struct CloudPaths: Sendable {
    static let current = CloudPaths(library: FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library"))
    let mobile: URL
    let drive: URL
    let storage: URL

    init(library: URL) {
        mobile = library.appending(path: "Mobile Documents", directoryHint: .isDirectory)
        drive = mobile.appending(path: "com~apple~CloudDocs", directoryHint: .isDirectory)
        storage = library.appending(path: "CloudStorage", directoryHint: .isDirectory)
    }

    func isDrive(_ url: URL) -> Bool { url.path == drive.path }

    func appRoot(containing url: URL) -> URL? {
        let path = url.path
        guard path.hasPrefix(mobile.path + "/") else { return nil }
        let parts = path.dropFirst(mobile.path.count + 1).split(separator: "/", maxSplits: 2)
        guard parts.count >= 2, parts[0] != drive.lastPathComponent, parts[0].contains("~"),
              parts[1] == "Documents" else { return nil }
        return mobile.appending(path: "\(parts[0])/Documents", directoryHint: .isDirectory)
    }

    func isAppRoot(_ url: URL) -> Bool {
        url.lastPathComponent == "Documents" && appRoot(containing: url)?.path == url.path
    }

    func parent(of url: URL) -> URL {
        isAppRoot(url) ? drive : url.deletingLastPathComponent()
    }

    func isRoot(_ url: URL) -> Bool {
        isDrive(url) || url.deletingLastPathComponent().path == storage.path
    }

    func includes(_ url: URL) -> Bool {
        url.path.hasPrefix(drive.path + "/") || appRoot(containing: url) != nil
    }

    func standardName(_ url: URL) -> String? {
        switch url.lastPathComponent {
        case "Desktop": return L10n.tr("Desktop")
        case "Documents": return L10n.tr("Documents")
        default: return nil
        }
    }

    func publicFolders() -> [FileItem] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .isHiddenKey, .localizedNameKey]
        // The container's visibility is authoritative. Its Documents child can
        // itself be marked hidden even when the app is visible in Finder.
        guard let containers = try? FileManager.default.contentsOfDirectory(at: mobile,
            includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]) else { return [] }
        return containers.compactMap { container in
            guard !Task.isCancelled, container.lastPathComponent != drive.lastPathComponent, container.lastPathComponent.contains("~"),
                  let v = try? container.resourceValues(forKeys: keys), v.isDirectory == true,
                  v.isSymbolicLink == false, v.isHidden == false else { return nil }
            let documents = container.appending(path: "Documents", directoryHint: .isDirectory)
            guard let d = try? documents.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .ubiquitousItemContainerDisplayNameKey]),
                  d.isDirectory == true, d.isSymbolicLink == false else { return nil }
            let name = d.ubiquitousItemContainerDisplayName ?? v.localizedName ?? container.lastPathComponent
            return FileItem(url: documents, presentedName: name)
        }
    }
}

nonisolated enum CloudSync: Sendable {
    case current, syncing, paused, problem, unknown

    init(uploaded: Bool?, current: Bool, active: Bool, problem: Bool, paused: Bool = false) {
        if problem { self = .problem }
        else if paused { self = .paused }
        else if active { self = .syncing }
        else if uploaded == true && current { self = .current }
        else { self = .unknown }
    }

    static let keys: Set<URLResourceKey> = [.ubiquitousItemIsUploadedKey, .ubiquitousItemDownloadingStatusKey,
        .ubiquitousItemIsUploadingKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemUploadingErrorKey,
        .ubiquitousItemDownloadingErrorKey, .ubiquitousItemHasUnresolvedConflictsKey, .ubiquitousItemIsExcludedFromSyncKey,
        .ubiquitousItemIsSyncPausedKey]

    static func read(_ root: URL) -> Self {
        guard let v = try? root.resourceValues(forKeys: keys), v.ubiquitousItemIsExcludedFromSync != true else { return .unknown }
        return Self(uploaded: v.ubiquitousItemIsUploaded, current: v.ubiquitousItemDownloadingStatus == .current,
                    active: v.ubiquitousItemIsUploading == true || v.ubiquitousItemIsDownloading == true,
                    problem: v.ubiquitousItemUploadingError != nil || v.ubiquitousItemDownloadingError != nil
                        || v.ubiquitousItemHasUnresolvedConflicts == true,
                    paused: v.ubiquitousItemIsSyncPaused == true)
    }

    var badge: (symbol: String, label: String)? {
        switch self {
        case .current: ("checkmark.circle", L10n.tr("Synced with iCloud"))
        case .syncing: ("arrow.triangle.2.circlepath", L10n.tr("iCloud Drive is syncing"))
        case .paused: ("pause.circle", L10n.tr("iCloud sync paused"))
        case .problem: ("exclamationmark.icloud", L10n.tr("iCloud sync issue"))
        case .unknown: nil
        }
    }
}

/// A single snapshot across all windows. Reading File Provider metadata can
/// block, so never do it in a SwiftUI body or while tracking sidebar hover.
@MainActor @Observable
final class CloudSidebar {
    static let shared = CloudSidebar()
    private(set) var locations: [CloudLocation] = []
    /// Time of our root metadata check, not a record of an iCloud transfer.
    private(set) var driveCheckedAt: Date?
    private(set) var hidden: Set<String>
    private let defaults: UserDefaults
    private let paths: CloudPaths
    private static let key = "sidebar.hiddenCloud.v1"
    @ObservationIgnored private var observers = [UUID]()
    @ObservationIgnored private var clients = 0
    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private var pending = false

    init(paths: CloudPaths = .current, defaults: UserDefaults = .standard) {
        self.paths = paths
        self.defaults = defaults
        hidden = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    var visible: [CloudLocation] { locations.filter { !hidden.contains($0.url.path) } }

    func hide(_ url: URL) {
        hidden.insert(url.path)
        defaults.set(hidden.sorted(), forKey: Self.key)
    }

    func restore(_ url: URL) {
        hidden.remove(url.path)
        defaults.set(hidden.sorted(), forKey: Self.key)
    }

    func start() {
        clients += 1
        guard clients == 1 else { return }
        for root in [paths.mobile, paths.storage] {
            let physical = root.resolvingSymlinksInPath().standardizedFileURL.path
            let prefix = physical + "/"
            let cloudPrefix = prefix + paths.drive.lastPathComponent + "/"
            let mobile = root == paths.mobile
            observers.append(DirectoryMonitor.shared.observe(root) { [weak self] changes in
                guard let self, changes.isEmpty || changes.contains(where: {
                    let path = $0.hasPrefix("/private/var/") ? String($0.dropFirst("/private".count)) : $0
                    return path == physical || (mobile && path.hasPrefix(cloudPrefix))
                        || (path.hasPrefix(prefix) && !path.dropFirst(prefix.count).contains("/"))
                }) else { return }
                self.refresh()
            })
        }
        refresh()
    }

    func stop() {
        clients = max(0, clients - 1)
        guard clients == 0 else { return }
        observers.forEach { DirectoryMonitor.shared.remove($0) }
        observers.removeAll()
        worker?.cancel()
        worker = nil
        pending = false
    }

    func refresh() {
        guard clients > 0 else { return }
        guard worker == nil else { pending = true; return }
        worker = Task { [paths] in
            repeat {
                pending = false
                let checkedAt = Date()
                let snapshot = await Task.detached(priority: .utility) { CloudLocation.all(in: paths) }.value
                guard !Task.isCancelled else { return }
                if locations != snapshot { locations = snapshot }
                driveCheckedAt = snapshot.first?.url == paths.drive ? checkedAt : nil
                // Bound metadata reads during a burst of filesystem events.
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                if snapshot.first?.sync == .syncing && !pending {
                    do { try await Task.sleep(for: .seconds(3)) } catch { return }
                    pending = true
                }
            } while pending
            worker = nil
        }
    }
}

nonisolated struct CloudLocation: Equatable, Sendable {
    let name: String
    let icon: String
    let url: URL
    var sync: CloudSync = .unknown

    static func iCloud(_ url: URL) -> Self {
        Self(name: L10n.tr("iCloud Drive"), icon: "icloud", url: url)
    }

    private static func provider(_ url: URL) -> (title: String, icon: String, account: String) {
        let raw = url.lastPathComponent
        let parts = raw.split(separator: "-", maxSplits: 1)
        let account = parts.count == 2 ? String(parts[1]) : ""
        switch parts.first?.lowercased() {
        case "onedrive": return ("OneDrive", "folder", account)
        case "googledrive": return ("Google Drive", "triangle", account)
        case "dropbox": return ("Dropbox", "shippingbox", account)
        case "macdroid": return (raw, "smartphone", "")
        case "box": return ("Box", "cube", account)
        default: return (raw, "externaldrive.connected.to.line.below", "")
        }
    }

    static func all(in paths: CloudPaths = .current) -> [Self] {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .isUbiquitousItemKey]
        var result: [Self] = []
        var seen = Set<String>()
        if (try? paths.drive.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
            var drive = iCloud(paths.drive)
            drive.sync = .read(URL(fileURLWithPath: paths.drive.path, isDirectory: true))
            result.append(drive)
            seen.insert(paths.drive.resolvingSymlinksInPath().path)
        }
        let entries = (try? fm.contentsOfDirectory(at: paths.storage,
            includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])) ?? []
        let dirs = entries.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .filter { url in
                guard let v = try? url.resourceValues(forKeys: keys), v.isDirectory == true,
                      v.isSymbolicLink == false else { return false }
                // A disconnected iCloud File Provider can leave an empty, localized
                // mount stub. Don't hide a live provider or a populated archive.
                let name = url.lastPathComponent.lowercased().replacingOccurrences(of: " ", with: "")
                if !result.isEmpty, name.hasPrefix("icloud"), (name == "iclouddrive" || name.contains("-iclouddrive")),
                   v.isUbiquitousItem != true, let files = try? fm.contentsOfDirectory(at: url,
                       includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]), files.isEmpty { return false }
                return seen.insert(url.resolvingSymlinksInPath().path).inserted
            }
        let accounts = Dictionary(grouping: dirs, by: { provider($0).title })
        for url in dirs {
            let (title, icon, account) = provider(url)
            let multiple = (accounts[title]?.count ?? 0) > 1
            let name = multiple && !account.isEmpty ? "\(title) (\(account))" : title
            result.append(Self(name: name, icon: icon, url: url.standardizedFileURL))
        }
        return result
    }

    @MainActor static func containing(_ url: URL) -> Self? {
        let paths = CloudPaths.current
        if paths.isDrive(url) || paths.includes(url) { return iCloud(paths.drive) }
        guard url.path.hasPrefix(paths.storage.path + "/") else { return nil }
        return CloudSidebar.shared.locations.first { url.path == $0.url.path || url.path.hasPrefix($0.url.path + "/") }
    }

    @MainActor static func title(for url: URL) -> String {
        let paths = CloudPaths.current
        let last = url.lastPathComponent
        if last.isEmpty || last == "/" { return FileManager.default.displayName(atPath: "/") }
        if paths.isRoot(url), let location = containing(url) { return location.name }
        if paths.isDrive(url.deletingLastPathComponent()), let name = paths.standardName(url) { return name }
        if paths.isAppRoot(url) { return FileManager.default.displayName(atPath: url.deletingLastPathComponent().path) }
        return last
    }
}
