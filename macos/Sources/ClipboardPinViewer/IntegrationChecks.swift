import AppKit
import Carbon

enum IntegrationChecks {
    struct Failure: Error, CustomStringConvertible { let description: String }
    static func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw Failure(description: message) }
    }

    static func run(checkHotkey: Bool = true) throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let delegate = AppDelegate(testing: true, pasteboard: pasteboard)
        defer { delegate.closeAll() }
        let text = (0..<250).map { "第 \($0) 行 · Clipboard Pin Viewer text scrolling" }.joined(separator: "\n")
        pasteboard.setString(text, forType: .string)
        delegate.showNext()
        try require(delegate.panels.count == 1, "current clipboard did not create a native panel")
        let panel = delegate.panels[0]
        try require(panel.isVisible && panel.level == .floating, "pin is not visible/always on top")
        try require(panel.styleMask.contains(.borderless), "panel has chrome")
        let root = panel.contentView as! PinContentView
        let view = root.textView!
        try require(view.string == text, "text payload changed")
        try require(view.selectedRange().length == 0, "new text pin selected all text")
        try require(panel.frame.height <= panel.screen!.visibleFrame.height / 3 + 1, "text size cap failed")
        for point in [NSPoint(x: 3, y: root.bounds.midY), NSPoint(x: root.bounds.maxX - 3, y: 3),
                      NSPoint(x: root.bounds.midX, y: root.bounds.maxY - 3)] {
            try require(root.hitTest(point) === root, "child consumed the resize band")
        }
        let before = panel.frame
        let down = mouse(.leftMouseDown, point: NSPoint(x: 40, y: 40), panel: panel)
        view.mouseDown(with: down)
        view.mouseDragged(with: mouse(.leftMouseDragged, point: NSPoint(x: 75, y: 60), panel: panel))
        view.mouseUp(with: mouse(.leftMouseUp, point: NSPoint(x: 75, y: 60), panel: panel))
        try require(abs(panel.frame.minX - before.minX - 35) < 1, "text drag did not move window")
        let size = panel.frame.size
        root.mouseDown(with: mouse(.leftMouseDown, point: NSPoint(x: root.bounds.width - 3, y: 30), panel: panel))
        root.mouseDragged(with: mouse(.leftMouseDragged, point: NSPoint(x: root.bounds.width + 47, y: 30), panel: panel))
        root.mouseUp(with: mouse(.leftMouseUp, point: NSPoint(x: 30, y: 30), panel: panel))
        try require(panel.frame.width > size.width + 40, "edge resize did not resize the native panel")
        let scroll = root.scrollView!
        let previous = scroll.contentView.bounds.origin.y
        let wheel = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                            wheel1: -180, wheel2: 0, wheel3: 0)!
        scroll.scrollWheel(with: NSEvent(cgEvent: wheel)!)
        try require(scroll.contentView.bounds.origin.y > previous,
                    "native hidden-scroller wheel did not scroll: origin=\(scroll.contentView.bounds.origin), previous=\(previous), document=\(view.frame), viewport=\(scroll.contentView.bounds), delta=\(NSEvent(cgEvent: wheel)!.scrollingDeltaY)")
        try require(!scroll.hasVerticalScroller, "scrollbar is visible")

        let image = NSImage(size: NSSize(width: 320, height: 160))
        image.lockFocus()
        NSColor.systemOrange.setFill()
        NSRect(x: 0, y: 0, width: 320, height: 160).fill()
        image.unlockFocus()
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
        delegate.showNext()
        try require(delegate.panels.count == 2 && delegate.panels[1].item.image != nil, "image clipboard failed")
        let imagePanel = delegate.panels[1]
        let imageView = imagePanel.contentView as! PinContentView
        let imageWidth = imagePanel.frame.width
        imageView.mouseDown(with: mouse(.leftMouseDown, point: NSPoint(x: imageView.bounds.width - 2, y: 2), panel: imagePanel))
        imageView.mouseDragged(with: mouse(.leftMouseDragged, point: NSPoint(x: imageView.bounds.width + 98, y: 2), panel: imagePanel))
        imageView.mouseUp(with: mouse(.leftMouseUp, point: .zero, panel: imagePanel))
        try require(imagePanel.frame.width > imageWidth + 90, "horizontal corner drag was ignored")
        try require(abs(imagePanel.frame.width / imagePanel.frame.height - 2) < 0.01, "image aspect ratio changed")
        let count = delegate.panels.count
        // Both available items are visible; no third duplicate should open.
        delegate.showNext()
        try require(delegate.panels.count == count, "visible clipboard item duplicated")
        let escape = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                      timestamp: 0, windowNumber: imagePanel.windowNumber, context: nil,
                                      characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
                                      isARepeat: false, keyCode: 53)!
        imagePanel.keyDown(with: escape)
        try require(delegate.panels.count == count - 1 && !imagePanel.isVisible, "Escape did not close pin")
        delegate.showNext()
        try require(delegate.panels.count == count, "closed item did not become eligible again")

        if !checkHotkey { return }
        var received = false
        let hotkey = try GlobalHotKey()
        hotkey.onPress = { received = true }
        var event: EventRef?
        CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event)
        guard let event else { throw Failure(description: "could not create hotkey event") }
        defer { ReleaseEvent(event) }
        var id = EventHotKeyID(signature: 0x4350564D, id: 1)
        SetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                          MemoryLayout<EventHotKeyID>.size, &id)
        SendEventToEventTarget(event, GetApplicationEventTarget())
        try require(received, "registered Carbon hotkey did not dispatch")
        withExtendedLifetime(hotkey) {}
    }

    static func mouse(_ type: NSEvent.EventType, point: NSPoint, panel: NSWindow) -> NSEvent {
        NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0,
                           windowNumber: panel.windowNumber, context: nil, eventNumber: 0,
                           clickCount: 1, pressure: 1)!
    }
}
