import SwiftUI

extension NSWindow {
    /// Blank space does not take keyboard focus. Resign only the active field
    /// editor, before the original click reaches its destination.
    func endFieldEditingIfOutside(_ event: NSEvent, in form: NSView? = nil) {
        guard event.type == .leftMouseDown || event.type == .rightMouseDown,
              event.window === self, attachedSheet == nil,
              let editor = firstResponder as? NSTextView,
              let field = editor.delegate as? NSTextField, field.currentEditor() === editor,
              !field.bounds.contains(field.convert(event.locationInWindow, from: nil)) else { return }
        if let form {
            // Floating panels share the workspace window with inline renames.
            let center = NSPoint(x: field.bounds.midX, y: field.bounds.midY)
            guard form.bounds.contains(form.convert(center, from: field)) else { return }
        }
        makeFirstResponder(nil)
    }
}

private struct FieldAccessories: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value += nextValue()
    }
}

extension View {
    /// An attached control may need the current selection until its action runs.
    func fieldAccessory() -> some View {
        anchorPreference(key: FieldAccessories.self, value: .bounds) { [$0] }
    }

    func endsEditingOnOutsideClick() -> some View {
        overlayPreferenceValue(FieldAccessories.self) { anchors in
            GeometryReader { geometry in
                let accessories = anchors.map { geometry[$0] }
                WindowMouseDown { form, window, event in
                    let point = form.convert(event.locationInWindow, from: nil)
                    guard !accessories.contains(where: { $0.contains(point) }) else { return }
                    window.endFieldEditingIfOutside(event, in: form)
                }
            }.allowsHitTesting(false)
        }
    }
}

/// Observe only while the view is mounted. No gesture competes with controls,
/// selections, drags or context menus, and the original event always continues.
struct WindowMouseDown: NSViewRepresentable {
    let action: (NSView, NSWindow, NSEvent) -> Void

    final class Monitor: NSView {
        override var isFlipped: Bool { true }
        var action: ((NSView, NSWindow, NSEvent) -> Void)?
        var token: Any?
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> Monitor {
        let view = Monitor()
        view.token = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak view] event in
            if let view, let window = view.window, event.window === window {
                view.action?(view, window, event)
            }
            return event
        }
        return view
    }

    func updateNSView(_ view: Monitor, context: Context) { view.action = action }
    static func dismantleNSView(_ view: Monitor, coordinator: ()) {
        if let token = view.token { NSEvent.removeMonitor(token) }
        view.action = nil
    }
}
