import SwiftUI

/// AppKit keeps standard selection/copy/paste and lets the input method handle
/// marked text before Return, Tab, Escape or arrows become navigation commands.
struct CompletionTextField: NSViewRepresentable {
    let identifier: String
    let label: String
    var placeholder: String? = nil
    var focusRequest = 0
    let text: String
    let scale: CGFloat
    let edit: (String) -> Void
    let submit: () -> Void
    let cancel: () -> Void
    let move: (Int) -> Void
    var complete: (() -> Void)? = nil
    let endEditing: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = CompletionInput()
        field.identifier = NSUserInterfaceItemIdentifier(identifier)
        field.setAccessibilityLabel(label)
        field.placeholderString = placeholder
        field.isBordered = false; field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        let refocus = context.coordinator.parent.focusRequest != focusRequest
        context.coordinator.parent = self
        field.font = .systemFont(ofSize: 13 * scale)
        // Never replace the field editor's marked Chinese/Japanese composition.
        guard (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
        if field.stringValue != text {
            field.stringValue = text
            field.currentEditor()?.selectedRange = NSRange(location: (text as NSString).length, length: 0)
        }
        if refocus { field.selectText(nil) }
    }

    static func dismantleNSView(_ field: NSTextField, coordinator: Coordinator) {
        coordinator.active = false
        field.delegate = nil
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: CompletionTextField
        var active = true
        init(_ parent: CompletionTextField) { self.parent = parent }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField,
                  (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
            parent.edit(field.stringValue)
        }
        func controlTextDidEndEditing(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            let request = parent.focusRequest
            // AppKit may end and restart editing while installing its field editor.
            // Also let a suggestion's mouse-up finish before dismissing on blur.
            DispatchQueue.main.async { [weak self, weak field] in
                guard let self, self.active, request == self.parent.focusRequest, let field, field.window != nil,
                      field.currentEditor() == nil else { return }
                self.parent.endEditing()
            }
        }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard !textView.hasMarkedText() else { return false }
            switch selector {
            case #selector(NSResponder.insertNewline(_:)): parent.submit()
            case #selector(NSResponder.cancelOperation(_:)): parent.cancel()
            case #selector(NSResponder.moveDown(_:)): parent.move(1)
            case #selector(NSResponder.moveUp(_:)): parent.move(-1)
            case #selector(NSResponder.insertTab(_:)):
                guard let complete = parent.complete else { return false }
                complete()
            default: return false
            }
            return true
        }
    }
}

private final class CompletionInput: NSTextField {
    private var initiallyFocused = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, !initiallyFocused else { return }
        // SwiftUI can create the representable several run-loop turns before
        // attaching it. Request focus only after AppKit installs it in a window.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.window != nil, !self.initiallyFocused else { return }
            self.initiallyFocused = true
            self.selectText(nil)
        }
    }
}
