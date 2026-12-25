import AppKit

/// Finder owns discovery and receiving. For outgoing items the system picker
/// asks the user to choose a recipient; Filetile never initiates a file move.
@MainActor
final class AirDropController: NSObject, NSSharingServiceDelegate {
    static let sidebarKey = "showAirDrop"
    private weak var owner: AppModel?
    private let openFinder: @MainActor () -> Bool
    private let makeService: @MainActor () -> NSSharingService?
    private weak var sourceWindow: NSWindow?
    // A remote AirDrop window can close without calling either delegate
    // method. Keep the latest service alive, but never lock out a new share
    // while waiting for a completion callback that might not arrive.
    private var service: NSSharingService?
    private var preparation: Task<[URL], Error>?

    init(owner: AppModel,
         openFinder: @escaping @MainActor () -> Bool = { finderLauncher.map { NSWorkspace.shared.open($0) } ?? false },
         makeService: @escaping @MainActor () -> NSSharingService? = { NSSharingService(named: .sendViaAirDrop) }) {
        self.owner = owner
        self.openFinder = openFinder
        self.makeService = makeService
    }

    // Finder's nested launcher isn't always registered with Launch Services.
    static var finderLauncher: URL? {
        guard let finder = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.finder") else { return nil }
        let launcher = finder.appending(path: "Contents/Applications/AirDrop.app", directoryHint: .isDirectory)
        guard Bundle(url: launcher)?.bundleIdentifier == "com.apple.finder.Open-AirDrop" else { return nil }
        return launcher
    }

    func showNearbyDevices() {
        guard openFinder() else {
            owner?.alert = L10n.tr("Couldn’t open AirDrop. In Finder, choose Go → AirDrop.")
            return
        }
    }

    func stop() {
        preparation?.cancel()
        preparation = nil
        service?.delegate = nil
        service = nil
    }

    func chooseItems() {
        guard let window = NSApp.mainWindow ?? NSApp.keyWindow else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.resolvesAliases = false
        panel.directoryURL = owner?.active.toolDirectory
        panel.message = L10n.tr("Choose files or folders to share with AirDrop.")
        panel.prompt = L10n.tr("Choose")
        panel.beginSheetModal(for: window) { [weak self] result in
            if result == .OK { self?.send(panel.urls) }
        }
    }

    func open() {
        guard let owner else { return }
        let selection = owner.active.selection
        if selection.isEmpty { showNearbyDevices() }
        else { send(Array(selection)) }
    }

    nonisolated static func prepare(_ urls: [URL]) throws -> [URL] {
        guard !urls.isEmpty else { return [] }
        for url in urls {
            try Task.checkCancellation()
            guard url.isFileURL, url.standardizedFileURL.path != "/", !TrashLocation.isRoot(url) else {
                throw FileOperationSafety.failure(L10n.tr("Choose files or folders to share with AirDrop."))
            }
            guard !CloudPaths.current.isAppRoot(url) else {
                throw FileOperationSafety.failure(L10n.tr("Open the app folder and select its contents instead."))
            }
            guard FileOperationSafety.exists(url) else {
                throw FileOperationSafety.failure(L10n.tr("“\(url.lastPathComponent)” is no longer available. Check its location and try again."))
            }
        }
        return FileOperationSafety.topLevel(urls)
    }

    func send(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard preparation == nil else {
            owner?.notice = .init(text: L10n.tr("AirDrop is already in progress."))
            return
        }
        sourceWindow = NSApp.mainWindow ?? NSApp.keyWindow
        let work = Task.detached(priority: .userInitiated) { try Self.prepare(urls) }
        preparation = work
        Task { [weak self] in
            let result = await work.result
            guard !work.isCancelled, let self, let owner = self.owner else { return }
            self.preparation = nil
            switch result {
            case .failure(let error): owner.alert = error.localizedDescription
            case .success(let items):
                guard let picker = self.makeService(), picker.canPerform(withItems: items) else {
                    owner.alert = L10n.tr("AirDrop can’t share these items. Check Wi-Fi and Bluetooth, then try again.")
                    return
                }
                self.service?.delegate = nil
                self.service = picker
                picker.delegate = self
                picker.perform(withItems: items)
            }
        }
    }

    func sharingService(_ sharingService: NSSharingService, sourceWindowForShareItems items: [Any],
                        sharingContentScope: UnsafeMutablePointer<NSSharingService.SharingContentScope>) -> NSWindow? {
        sourceWindow
    }

    func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) {
        guard sharingService === service else { return }
        service = nil
    }

    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        guard sharingService === service else { return }
        service = nil
        let failure = error as NSError
        if failure.domain == NSCocoaErrorDomain && failure.code == NSUserCancelledError { return }
        owner?.alert = L10n.tr("AirDrop failed: \(error.localizedDescription)")
    }
}
