import SwiftUI

enum NewWindowFolder {
    static let key = "window.startFolderPath"
    static func resolve(defaults: UserDefaults = .standard) -> URL {
        let fm = FileManager.default
        guard let path = defaults.string(forKey: key), path.hasPrefix("/") else { return fm.homeDirectoryForCurrentUser }
        var directory: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &directory), directory.boolValue, fm.isReadableFile(atPath: path)
        else { return fm.homeDirectoryForCurrentUser }
        return URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
    }
}

/// Keep the settings shortcut local even when a workspace has installed its Close Tab command.
private final class SettingsWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if isKeyWindow, attachedSheet == nil, event.type == .keyDown,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers?.lowercased() == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

final class SettingsCenter: NSObject, NSWindowDelegate {
    static let shared = SettingsCenter()
    private(set) var window: NSWindow?
    private weak var workspace: AppModel?
    private weak var sourceWindow: NSWindow?

    func show(for app: AppModel?) {
        if let app {
            workspace = app
            if let key = NSApp.keyWindow, key !== window { sourceWindow = key }
        }
        if window == nil {
            let w = SettingsWindow(contentRect: NSRect(x: 0, y: 0, width: 740, height: 530),
                                   styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            w.title = L10n.tr("Settings")
            w.identifier = .init("filetile-settings")
            w.isReleasedWhenClosed = false
            w.tabbingMode = .disallowed
            w.delegate = self
            w.contentMinSize = NSSize(width: 590, height: 400)
            w.center()
            w.setFrameAutosaveName("FiletileSettings")
            window = w
        }
        if let host = window?.contentView as? NSHostingView<SettingsView> {
            host.rootView = SettingsView(app: workspace)
        } else {
            window?.contentView = NSHostingView(rootView: SettingsView(app: workspace))
        }
        window?.makeKeyAndOrderFront(nil)
    }

    func detach(_ app: AppModel) {
        guard workspace === app else { return }
        workspace = nil
        sourceWindow = nil
        window?.contentView = NSHostingView(rootView: SettingsView(app: nil))
    }

    func customizeToolbar() {
        guard let app = workspace else { return }
        let target = sourceWindow
        window?.performClose(nil)
        target?.makeKeyAndOrderFront(nil)
        app.showCustomize = true
    }

    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
        workspace = nil
        sourceWindow = nil
        window = nil
    }
}
