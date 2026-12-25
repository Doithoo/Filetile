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

/// Keep search focus and shortcuts local to Settings, even with a workspace open.
private final class SettingsWindow: NSWindow {
    weak var search: NSSearchField?

    override func sendEvent(_ event: NSEvent) {
        endFieldEditingIfOutside(event)
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if isKeyWindow, attachedSheet == nil, event.type == .keyDown,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "w": performClose(nil); return true
            case "f":
                guard let search else { break }
                makeFirstResponder(search)
                search.selectText(nil)
                return true
            default: break
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

struct SettingsSearchField: NSViewRepresentable {
    @Binding var query: String

    final class Field: NSSearchField {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            (window as? SettingsWindow)?.search = self
        }
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        let query: Binding<String>
        init(_ query: Binding<String>) { self.query = query }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField,
                  (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
            query.wrappedValue = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard commandSelector == #selector(NSResponder.cancelOperation(_:)), !textView.hasMarkedText() else { return false }
            query.wrappedValue = ""
            control.window?.makeFirstResponder(nil)
            return true
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator($query) }

    func makeNSView(context: Context) -> Field {
        let field = Field()
        let title = L10n.tr("Search Settings")
        field.placeholderString = title
        field.setAccessibilityLabel(title)
        field.toolTip = title + " (⌘F)"
        field.delegate = context.coordinator
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: Field, context: Context) {
        if field.stringValue != query, (field.currentEditor() as? NSTextView)?.hasMarkedText() != true {
            field.stringValue = query
        }
    }
}

final class SettingsCenter: NSObject, NSWindowDelegate {
    static let shared = SettingsCenter()
    private(set) var window: NSWindow?
    private weak var workspace: AppModel?
    private weak var sourceWindow: NSWindow?

    func show(for app: AppModel?, page: SettingsView.Page? = nil) {
        if let app {
            workspace = app
            if let key = NSApp.keyWindow, key !== window { sourceWindow = key }
        }
        if window == nil {
            let w = SettingsWindow(contentRect: NSRect(origin: .zero, size: SettingsView.initialSize),
                                   styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.title = L10n.tr("Settings")
            w.titleVisibility = .hidden
            w.toolbarStyle = .unified
            w.toolbar = NSToolbar(identifier: "filetile.settings.titlebar")
            w.titlebarSeparatorStyle = .none
            w.titlebarAppearsTransparent = true
            w.identifier = .init("filetile-settings")
            w.isReleasedWhenClosed = false
            w.tabbingMode = .disallowed
            w.delegate = self
            w.contentMinSize = NSSize(width: 590, height: 400)
            w.center()
            w.setFrameAutosaveName("FiletileSettings")
            window = w
        }
        if page == nil, let host = window?.contentView as? NSHostingView<SettingsView> {
            host.rootView = SettingsView(app: workspace)
            window?.makeKeyAndOrderFront(nil)
        } else {
            window?.contentView = NSHostingView(rootView: SettingsView(app: workspace, page: page))
            window?.makeKeyAndOrderFront(nil)
            window?.makeFirstResponder(nil)
        }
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
