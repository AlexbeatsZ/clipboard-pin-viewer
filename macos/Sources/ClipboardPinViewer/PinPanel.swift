import AppKit

enum PinGeometry {
    static func textSize(_ text: String, area: NSSize) -> NSSize {
        let maxWidth = max(120, min(max(260, area.width / 3), area.width))
        let maxHeight = max(80, area.height / 3)
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n")
        let lengths = lines.map { $0.unicodeScalars.reduce(0) { $0 + ($1.value > 255 ? 2 : 1) } }
        let width = min(maxWidth, max(min(260, maxWidth), CGFloat(lengths.max() ?? 1) * 8 + 32))
        let count = lengths.reduce(0) { $0 + max(1, ceil(CGFloat($1) * 8 / max(1, width - 32))) }
        return NSSize(width: width, height: min(maxHeight, max(80, count * 24 + 24)))
    }

    static func imageSize(_ size: NSSize, area: NSSize) -> NSSize {
        let scale = min(1, max(1, area.width - 180) / max(1, size.width),
                        max(1, area.height - 180) / max(1, size.height))
        return NSSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
    }

    // Edges are left/right/bottom/top bits, in AppKit screen coordinates.
    static func resized(_ original: NSRect, delta: NSPoint, edges: Int,
                        aspect: CGFloat?) -> NSRect {
        var width = original.width + (edges & 1 != 0 ? -delta.x : edges & 2 != 0 ? delta.x : 0)
        var height = original.height + (edges & 4 != 0 ? -delta.y : edges & 8 != 0 ? delta.y : 0)
        if let ratio = aspect {
            let dw = abs(width / original.width - 1)
            let dh = abs(height / original.height - 1)
            if edges & 3 != 0 && (edges & 12 == 0 || dw >= dh) { height = width / ratio }
            else { width = height * ratio }
            width = max(64, 48 * ratio, width)
            height = width / ratio
        } else { width = max(120, width); height = max(80, height) }
        return NSRect(x: edges & 1 != 0 ? original.maxX - width : original.minX,
                      y: edges & 4 != 0 ? original.maxY - height : original.minY,
                      width: width, height: height)
    }
}

final class PinPanel: NSPanel {
    let item: ClipboardItem
    var onClose: (() -> Void)?
    private var hasClosed = false
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(item: ClipboardItem, screen: NSScreen, index: Int) {
        self.item = item
        let area = screen.visibleFrame
        let size = item.image.map { PinGeometry.imageSize($0.size, area: area.size) }
            ?? PinGeometry.textSize(item.text ?? "", area: area.size)
        let offset = CGFloat(index % 12) * 28
        let frame = NSRect(x: min(area.minX + 80 + offset, area.maxX - size.width),
                           y: max(area.minY, area.maxY - size.height - 80 - offset),
                           width: size.width, height: size.height)
        super.init(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        title = item.image == nil ? "剪贴板文字" : "剪贴板图片"
        isReleasedWhenClosed = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isFloatingPanel = true
        hasShadow = true
        backgroundColor = NSColor(calibratedWhite: 0.10, alpha: 1)
        contentView = PinContentView(item: item, frame: NSRect(origin: .zero, size: size))
        setAccessibilityLabel(title)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { close() } else { super.keyDown(with: event) }
    }

    override func cancelOperation(_ sender: Any?) { close() }

    override func close() {
        guard !hasClosed else { return }
        hasClosed = true
        super.close()
        onClose?()
    }
}

final class PinContentView: NSView {
    let item: ClipboardItem
    private(set) var textView: PinTextView?
    private(set) var scrollView: NSScrollView?
    private(set) var mathView: PinMathView?
    private var dragOrigin: NSPoint?
    private var originalFrame = NSRect.zero
    private var resizeEdges = 0
    private var tracking: NSTrackingArea?

    init(item: ClipboardItem, frame: NSRect) {
        self.item = item
        super.init(frame: frame)
        if let text = item.text {
            let scroll = PinScrollView(frame: bounds.insetBy(dx: 8, dy: 8))
            scroll.autoresizingMask = [.width, .height]
            scroll.hasVerticalScroller = false
            scroll.hasHorizontalScroller = false
            scroll.drawsBackground = false
            let view = PinTextView(frame: NSRect(origin: .zero, size: scroll.contentSize))
            view.owner = self
            view.isEditable = false
            view.isSelectable = true
            view.isRichText = false
            view.drawsBackground = false
            view.textColor = NSColor(calibratedWhite: 0.95, alpha: 1)
            view.font = .systemFont(ofSize: 16)
            view.textContainerInset = NSSize(width: 4, height: 4)
            view.isVerticallyResizable = true
            view.isHorizontallyResizable = false
            view.autoresizingMask = [.width]
            view.minSize = NSSize(width: 0, height: scroll.contentSize.height)
            view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            view.textContainer?.widthTracksTextView = true
            view.textContainer?.containerSize = NSSize(width: scroll.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
            view.string = text
            scroll.documentView = view
            addSubview(scroll)
            view.layoutManager?.ensureLayout(for: view.textContainer!)
            view.sizeToFit()
            scrollView = scroll
            textView = view
            if PinMath.containsCandidate(text) {
                let math = PinMathView(text: text, frame: bounds.insetBy(dx: 8, dy: 8))
                math.owner = self
                math.autoresizingMask = [.width, .height]
                math.isHidden = true
                math.onReady = { [weak self, weak math] height in
                    guard let self, let math, let window = self.window else { return }
                    self.scrollView?.isHidden = true
                    math.isHidden = false
                    let cap = (window.screen?.visibleFrame.height ?? 900) / 3
                    let newHeight = min(cap, max(80, height + 16))
                    var frame = window.frame
                    frame.origin.y += frame.height - newHeight
                    frame.size.height = newHeight
                    window.setFrame(frame, display: true)
                    window.makeFirstResponder(math.webView)
                }
                addSubview(math)
                mathView = math
            }
        }
        toolTip = "拖动以移动 · 边缘缩放 · Shift/Ctrl 拖动选字 · Esc 关闭 · 右键更多操作"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ dirtyRect: NSRect) {
        if let image = item.image {
            image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1,
                       respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        }
    }

    func edges(at point: NSPoint) -> Int {
        var edges = 0
        if point.x < 8 { edges |= 1 }
        else if point.x >= bounds.width - 8 { edges |= 2 }
        if point.y < 8 { edges |= 4 }
        else if point.y >= bounds.height - 8 { edges |= 8 }
        return edges
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        if bounds.contains(local), edges(at: local) != 0 { return self }
        return super.hitTest(point)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        window.makeKeyAndOrderFront(nil)
        let point = convert(event.locationInWindow, from: nil)
        resizeEdges = edges(at: point)
        originalFrame = window.frame
        dragOrigin = window.convertPoint(toScreen: event.locationInWindow)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let origin = dragOrigin else { return }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        let delta = NSPoint(x: point.x - origin.x, y: point.y - origin.y)
        if resizeEdges == 0 {
            window.setFrameOrigin(NSPoint(x: originalFrame.minX + delta.x, y: originalFrame.minY + delta.y))
        } else {
            let aspect = item.image.map { $0.size.width / max(1, $0.size.height) }
            window.setFrame(PinGeometry.resized(originalFrame, delta: delta, edges: resizeEdges,
                                               aspect: aspect), display: true)
        }
    }

    override func mouseUp(with event: NSEvent) { dragOrigin = nil; resizeEdges = 0 }

    override func scrollWheel(with event: NSEvent) {
        if let scrollView { scrollView.scrollWheel(with: event) }
        else { super.scrollWheel(with: event) }
    }

    override func updateTrackingAreas() {
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
        super.updateTrackingAreas()
    }

    override func mouseMoved(with event: NSEvent) {
        let edges = edges(at: convert(event.locationInWindow, from: nil))
        if edges & 3 != 0 { NSCursor.resizeLeftRight.set() }
        else if edges & 12 != 0 { NSCursor.resizeUpDown.set() }
        else { NSCursor.arrow.set() }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        let copy = NSMenuItem(title: "复制内容", action: #selector(copyContent), keyEquivalent: "")
        copy.target = self
        menu.addItem(copy)
        let close = NSMenuItem(title: "关闭贴图 (Esc)", action: #selector(closePin), keyEquivalent: "")
        close.target = self
        menu.addItem(close)
        return menu
    }

    @objc func copyContent() {
        NSPasteboard.general.clearContents()
        if let image = item.image { NSPasteboard.general.writeObjects([image]) }
        else { NSPasteboard.general.setString(item.text ?? "", forType: .string) }
    }
    @objc func closePin() { window?.close() }
}

final class PinTextView: NSTextView {
    weak var owner: PinContentView?
    override func mouseDown(with event: NSEvent) {
        if !event.modifierFlags.intersection([.shift, .control]).isEmpty { super.mouseDown(with: event) }
        else { owner?.mouseDown(with: event) }
    }
    override func mouseDragged(with event: NSEvent) { owner?.mouseDragged(with: event) }
    override func mouseUp(with event: NSEvent) { owner?.mouseUp(with: event) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { window?.close() } else { super.keyDown(with: event) }
    }
    override func menu(for event: NSEvent) -> NSMenu? { owner?.menu(for: event) }
    override func scrollWheel(with event: NSEvent) { owner?.scrollWheel(with: event) }
}

final class PinScrollView: NSScrollView {
    override func scrollWheel(with event: NSEvent) {
        guard let documentView else { return }
        let distance = event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 24)
        let limit = max(0, documentView.frame.height - contentView.bounds.height)
        let y = min(limit, max(0, contentView.bounds.origin.y - distance))
        contentView.scroll(to: NSPoint(x: 0, y: y))
        reflectScrolledClipView(contentView)
    }
}
