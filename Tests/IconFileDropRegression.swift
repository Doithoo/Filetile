import AppKit
import SwiftUI

final class FileDragTestSource: NSView, NSDraggingSource {
    var file: URL!
    var started = false
    var result: NSDragOperation?
    override func mouseDown(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {
        guard !started else { return }
        started = true
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        item.setDraggingFrame(bounds, contents: NSImage(systemSymbolName: "doc", accessibilityDescription: nil)!)
        beginDraggingSession(with: [item], event: event, source: self)
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        [.move, .copy]
    }
    func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) {
        result = operation
    }
}

extension Regression {
    static func dragFile(_ source: FileDragTestSource, in window: NSWindow, to target: NSPoint,
                         isTargeted: @escaping @MainActor () -> Bool) async throws {
        let origin = source.convert(NSPoint(x: source.bounds.midX, y: source.bounds.midY), to: nil)
        func event(_ type: NSEvent.EventType, _ point: NSPoint) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                               windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)!
        }
        func warp(_ screen: NSPoint) {
            CGWarpMouseCursorPosition(CGPoint(x: screen.x, y: NSScreen.screens[0].frame.maxY - screen.y))
        }
        let previous = NSEvent.mouseLocation
        defer { warp(previous) }
        // A busy run loop can deliver two fixed timers together. Drive the
        // pointer until AppKit has actually negotiated the drop before release.
        var entered = false, attempts = 0, approaching = true
        let motion = Timer(timeInterval: 0.08, repeats: true) { timer in
            MainActor.assumeIsolated {
                attempts += 1
                let ready = isTargeted()
                if attempts >= 30 || ready && entered {
                    timer.invalidate()
                    NSApp.postEvent(event(.leftMouseUp, target), atStart: true)
                    return
                }
                entered = ready
                guard source.started else { return }
                // Approach along the target row instead of jumping straight
                // into a nested drop destination as the session starts.
                let point = NSPoint(x: approaching ? origin.x : target.x + (attempts.isMultiple(of: 2) ? 1 : 0), y: target.y)
                approaching = false
                warp(window.convertPoint(toScreen: point))
                NSApp.postEvent(event(.leftMouseDragged, point), atStart: true)
            }
        }
        RunLoop.main.add(motion, forMode: .common)
        defer { motion.invalidate() }
        warp(window.convertPoint(toScreen: origin))
        // Route the initiating events through NSApplication too, so the drag
        // session starts with a current mouse event, not a stale activation event.
        NSApp.postEvent(event(.leftMouseDown, origin), atStart: false)
        NSApp.postEvent(event(.leftMouseDragged, NSPoint(x: origin.x + 10, y: origin.y)), atStart: false)
        try await until("native drag session finishes") { source.result != nil && !motion.isValid }
        try check(entered, "native drag reached its intended destination")
    }

    static func iconFileDropTest(_ root: URL) async throws {
        let dir = try folder(root, "icon-target").resolvingSymlinksInPath()
        let images = try folder(dir, "Images")
        let app = AppModel(), pane = app.active
        defer { app.stop() }
        var sounds = 0
        app.transfers.playTransferSound = { sounds += 1 }
        pane.navigate(to: dir)
        try await until("icon drop rows ready") { !pane.loading }
        let frame = NSRect(x: 200, y: 200, width: 500, height: 250)
        let window = NSWindow(contentRect: frame, styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        let content = NSView(frame: NSRect(origin: .zero, size: frame.size))
        let source = FileDragTestSource(frame: NSRect(x: 10, y: 90, width: 50, height: 50))
        source.file = try file(root, "drag.txt", "grid")
        let host = NSHostingView(rootView: IconGridView(pane: pane, app: app, scale: 1))
        host.frame = NSRect(x: 100, y: 0, width: 400, height: 250)
        content.addSubview(source); content.addSubview(host); window.contentView = content
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil; window.close() }
        func surface(_ view: NSView) -> IconFileDropView? {
            if let view = view as? IconFileDropView { return view }
            return view.subviews.lazy.compactMap(surface).first
        }
        func folderCenter() -> NSPoint? {
            guard let view = surface(host),
                  let rect = view.targets.first(where: { $0.key.url.path == images.path })?.value,
                  !rect.isEmpty else { return nil }
            return view.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
        }
        // A key window can still be sliding into place in Stage Manager.
        // Wait for WindowServer to route the drop point to the fixture itself.
        try await until("icon target visible on screen") {
            guard window.isKeyWindow, let point = folderCenter() else { return false }
            return NSWindow.windowNumber(at: window.convertPoint(toScreen: point),
                                         belowWindowWithWindowNumber: 0) == window.windowNumber
        }
        // The window can be key before the activation transition has settled.
        try await Task.sleep(for: .milliseconds(350))
        try await dragFile(source, in: window, to: folderCenter()!) { pane.dropHint != nil }
        try await until("native drop finishes") {
            contents(images.appending(path: "drag.txt")) == "grid" && !app.transfers.hasActive
        }
        try check(sounds == 1, "the native icon drop emits one completion sound")
        try check(!FileOperationSafety.exists(source.file), "native drag onto a folder icon moves the file on the same volume")
    }
}
