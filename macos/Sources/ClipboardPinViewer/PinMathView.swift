import AppKit
import WebKit

private final class PinScriptHandler: NSObject, WKScriptMessageHandler {
    weak var owner: PinMathView?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        owner?.receive(message)
    }
}

private final class PinWebView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class PinMathView: NSView, WKNavigationDelegate {
    let webView: WKWebView
    weak var owner: PinContentView?
    var onReady: ((CGFloat) -> Void)?
    private let text: String
    private var initialNavigation = true
    private(set) var renderReport: [String: Any]?
    var copyPasteboard: NSPasteboard = .general
    private var interactiveRects: [NSRect] = []

    init(text: String, frame: NSRect) {
        self.text = text
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let handler = PinScriptHandler()
        configuration.userContentController.add(handler, name: "pin")
        webView = PinWebView(frame: NSRect(origin: .zero, size: frame.size), configuration: configuration)
        super.init(frame: frame)
        handler.owner = self
        webView.autoresizingMask = [.width, .height]
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")
        addSubview(webView)
        if let page = Bundle.module.url(forResource: "index", withExtension: "html", subdirectory: "math") {
            webView.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Ordinary drags move. Option-drag selects; floating action icons keep
        // their clicks and the parent still owns the invisible resize edges.
        let local = convert(point, from: superview)
        if let event = NSApp.currentEvent,
           [.leftMouseDown, .leftMouseDragged, .leftMouseUp].contains(event.type),
           shouldMove(at: local, option: event.modifierFlags.contains(.option)) { return self }
        return super.hitTest(point)
    }
    func isActionArea(_ point: NSPoint) -> Bool {
        (bounds.contains(point) && point.y >= bounds.height - 32 && point.x >= bounds.width - 70)
            || interactiveRects.contains { $0.contains(point) }
    }
    func shouldMove(at point: NSPoint, option: Bool) -> Bool {
        !option && bounds.contains(point) && !isActionArea(point)
    }
    override func mouseDown(with event: NSEvent) { owner?.mouseDown(with: event) }
    override func mouseDragged(with event: NSEvent) { owner?.mouseDragged(with: event) }
    override func mouseUp(with event: NSEvent) { owner?.mouseUp(with: event) }
    override func menu(for event: NSEvent) -> NSMenu? { owner?.menu(for: event) }
    override func rightMouseDown(with event: NSEvent) {
        if let menu = menu(for: event) { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let allowed = initialNavigation && action.request.url?.isFileURL == true
            && action.request.url?.lastPathComponent == "index.html"
        initialNavigation = false
        decisionHandler(allowed ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let data = try? JSONSerialization.data(withJSONObject: [text]),
              let json = String(data: data, encoding: .utf8) else { return }
        webView.evaluateJavaScript("window.pin.setText(\(json)[0]); null")
    }

    fileprivate func receive(_ message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }
        switch type {
        case "regions":
            interactiveRects = (body["regions"] as? [[String: Double]] ?? []).compactMap { region in
                guard let x = region["x"], let y = region["y"], let width = region["width"], let height = region["height"] else { return nil }
                return NSRect(x: x, y: bounds.height - y - height, width: width, height: height)
            }
        case "ready":
            renderReport = body
            if let height = body["height"] as? Double { onReady?(CGFloat(height)) }
        case "close": window?.close()
        case "copy":
            if let text = body["text"] as? String {
                copyPasteboard.clearContents()
                copyPasteboard.setString(text, forType: .string)
            }
        default: break
        }
    }
}
