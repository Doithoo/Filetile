import SwiftUI
import AppKit

/// Privacy grants belong to the running code identity, not just the displayed app name.
enum FolderAccess {
    /// The system TCC database can only be opened by an app that has Full Disk Access.
    static var hasFullDiskAccess: Bool {
        let fd = open("/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
        if fd >= 0 { close(fd); return true }
        return false
    }

    enum Status { case on, lost, off }

    private static let hadKey = "hadFullDiskAccess"

    /// Call only on lifecycle events. Writing defaults while SwiftUI constructs
    /// the settings form can invalidate its @AppStorage and rebuild it forever.
    static func refreshStatus(granted: Bool = hasFullDiskAccess, defaults: UserDefaults = .standard) -> Status {
        let previouslyGranted = defaults.bool(forKey: hadKey)
        guard granted else { return previouslyGranted ? .lost : .off }
        if !previouslyGranted { defaults.set(true, forKey: hadKey) }
        return .on
    }

    static func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    static func revealCurrentApplication() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    static var trashAccessExplanation: String {
        if hasFullDiskAccess {
            return L10n.tr("macOS denied access to this Trash folder even though the Full Disk Access probe succeeded. Check this disk’s availability and folder permissions, then retry.")
        }
        return L10n.tr("macOS is not applying Full Disk Access to this running copy. If Filetile is already enabled in System Settings, remove that entry and add the current app again, then quit and reopen it. Reveal Current App locates the exact copy to add.")
    }

    /// Written by the actual GUI process, so diagnosis does not confuse a
    /// terminal's permissions with the installed application's privacy grants.
    /// Records no filenames, folder contents, or private TCC database contents.
    static func recordDiagnostics() {
        guard !checking else { return }
        checking = true
        let trash = TrashLocation.home
        Task {
            defer { checking = false }
            let result = await Task.detached(priority: .utility) {
                Result { try probeDirectory(trash) }
            }.value
            var report: [String: Any] = [
                "checkedAt": ISO8601DateFormatter().string(from: Date()),
                "applicationPath": Bundle.main.bundleURL.path,
                "version": ProductInfo.version,
                "pid": ProcessInfo.processInfo.processIdentifier,
                "fullDiskAccessProbe": hasFullDiskAccess
            ]
            switch result {
            case .success: report["homeTrashReadable"] = true
            case .failure(let error):
                let ns = error as NSError
                report["homeTrashReadable"] = false
                report["errorDomain"] = ns.domain
                report["errorCode"] = ns.code
                if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError {
                    report["underlyingDomain"] = underlying.domain
                    report["underlyingCode"] = underlying.code
                }
            }
            let directory = FileManager.default.homeDirectoryForCurrentUser
                .appending(path: "Library/Application Support/Filetile/Diagnostics")
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
                    .write(to: directory.appending(path: "folder-access.json"), options: .atomic)
            } catch { /* Diagnostics must not interrupt browsing. */ }
        }
    }

    private static var checking = false

    /// Request one entry only. An empty directory is readable too; surface any
    /// enumeration error rather than treating a failed read as an empty Trash.
    nonisolated static func probeDirectory(_ url: URL) throws {
        var failure: Error?
        let entries = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [],
            options: [.skipsSubdirectoryDescendants], errorHandler: { _, error in failure = error; return false })
        _ = entries?.nextObject()
        if let failure { throw failure }
        if entries == nil { throw CocoaError(.fileReadUnknown) }
    }

    nonisolated static func isReadDenied(_ error: Error) -> Bool {
        let ns = error as NSError
        return (error as? CocoaError)?.code == .fileReadNoPermission
            || (ns.domain == NSPOSIXErrorDomain && [Int(EACCES), Int(EPERM)].contains(ns.code))
    }

    static var folderAccessExplanation: String {
        L10n.tr("Check Filetile in System Settings → Privacy & Security → Files and Folders. If this location isn’t listed, check the folder’s permissions in Finder.")
    }

    static func openFilesAndFolders() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Status and button, shown in Settings.
struct FolderAccessBox: View {
    @State private var status: FolderAccess.Status = .off

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle().fill(status == .on ? Color.green : Color.orange).frame(width: 8, height: 8)
                Text(title).fontWeight(.medium)
            }
            Text(detail).foregroundStyle(.secondary)
            if let action { Text(action) }
            ViewThatFits(in: .horizontal) {
                HStack { actions }.fixedSize()
                VStack(alignment: .leading) { actions }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh()
        }
    }

    @ViewBuilder private var actions: some View {
        Button(L10n.tr("Open Privacy Settings")) { FolderAccess.openPrivacySettings() }
        Button(L10n.tr("Reveal Current App")) { FolderAccess.revealCurrentApplication() }
    }

    private func refresh() {
        let current = FolderAccess.refreshStatus()
        if status != current { status = current }
    }

    private var title: String {
        switch status {
        case .on: return L10n.tr("Full Disk Access is on")
        case .lost: return L10n.tr("Full Disk Access needs to be set again")
        case .off: return L10n.tr("macOS asks for each folder separately")
        }
    }

    private var detail: String {
        switch status {
        case .on: return L10n.tr("Filetile can open protected locations, including Trash. File permissions still apply.")
        case .lost: return L10n.tr("\(ProductInfo.name) previously had access, but macOS is not applying it to this running copy. Older temporary signatures can leave a stale enabled entry.")
        case .off: return L10n.tr("Full Disk Access allows access to privacy-protected locations, including Trash. It does not override file permissions.")
        }
    }

    private var action: String? {
        switch status {
        case .on: return nil
        case .lost: return L10n.tr("Open Privacy Settings, remove \(ProductInfo.name) from the list, use Reveal Current App to add this exact copy again and restart \(ProductInfo.name).")
        case .off: return L10n.tr("Open Privacy Settings, add this exact copy using Reveal Current App and restart \(ProductInfo.name).")
        }
    }
}
