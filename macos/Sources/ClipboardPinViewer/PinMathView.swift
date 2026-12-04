import AppKit
import WebKit

enum PinMath {
    // This is only a routing hint. KaTeX's shared delimiter parser does the rendering.
    static func containsCandidate(_ text: String) -> Bool {
        text.range(of: #"(?s)\$\$.+?\$\$|\$[^\r\n$]+\$|\\{1,2}\(.+?\\{1,2}\)|\\{1,2}\[.+?\\{1,2}\]"#,
                   options: .regularExpression) != nil
    }
}

private final class PinScriptHandler: NSObject, WKScriptMessageHandler {
    weak var owner: PinMathView?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        owner?.receive(message)
    }
}

final class PinMathView: NSView, WKNavigationDelegate {
    let webView: WKWebView
    weak var owner: PinContentView?
    var onReady: ((CGFloat) -> Void)?
    private let text: String
    private var initialNavigation = true
    private(set) var renderReport: [String: Any]?

    init(text: String, frame: NSRect) {
        self.text = text
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let handler = PinScriptHandler()
        configuration.userContentController.add(handler, name: "pin")
        webView = WKWebView(frame: NSRect(origin: .zero, size: frame.size), configuration: configuration)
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
        // The actual WebKit child owns mouse input. Claim plain drags here before
        // they reach it; modifier drags and wheel events still go to WebKit.
        if let event = NSApp.currentEvent,
           event.type == .rightMouseDown,
           bounds.contains(convert(point, from: superview)) { return self }
        if let event = NSApp.currentEvent,
           [.leftMouseDown, .leftMouseDragged, .leftMouseUp].contains(event.type),
           event.modifierFlags.intersection([.shift, .control, .command, .option]).isEmpty,
           bounds.contains(convert(point, from: superview)) { return self }
        return super.hitTest(point)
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
        case "ready":
            renderReport = body
            if let height = body["height"] as? Double { onReady?(CGFloat(height)) }
        case "close": window?.close()
        case "copy": owner?.copyContent()
        default: break
        }
    }
}
