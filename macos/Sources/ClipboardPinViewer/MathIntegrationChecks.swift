import AppKit
import WebKit

enum MathIntegrationChecks {
    static let sample = #"""
    行内 $E=mc^2$ 与中文
    $$\frac{1}{2}+\sqrt{x}$$
    括号 \(a^2+b^2=c^2\)
    \[\int_0^1 x\,dx=\frac{1}{2}\]
    双反斜杠 \\(\alpha+\beta\\)
    \\[\sum_{n=1}^{\infty}\frac{1}{n^2}=\frac{\pi^2}{6}\\]
    错误公式 $\notARealCommand{x}$
    <img src="https://example.invalid/" onerror="window.injected=true">
    """#

    static func wait(_ condition: () -> Bool) throws {
        let deadline = Date().addingTimeInterval(20)
        while !condition() && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.02))
        }
        try IntegrationChecks.require(condition(), "math renderer timed out")
    }

    static func evaluate(_ web: WKWebView, _ script: String) throws -> Any? {
        var finished = false
        var result: Any?
        var failure: Error?
        web.evaluateJavaScript(script) { value, error in result = value; failure = error; finished = true }
        try wait { finished }
        if let failure { throw failure }
        return result
    }

    static func run() throws {
        guard let screen = NSScreen.main else { throw IntegrationChecks.Failure(description: "no screen") }
        let panel = PinPanel(item: .text(sample), screen: screen, index: 0)
        panel.makeKeyAndOrderFront(nil)
        defer { panel.close() }
        let content = panel.contentView as! PinContentView
        guard let math = content.mathView else { throw IntegrationChecks.Failure(description: "math routing failed") }
        try wait { math.renderReport != nil }
        try IntegrationChecks.require(math.renderReport?["formulas"] as? Int == 6, "expected six rendered formulas")
        try IntegrationChecks.require(math.renderReport?["errors"] as? Int == 1, "invalid TeX did not fall back to source")
        try IntegrationChecks.require(!math.isHidden && content.scrollView!.isHidden, "native fallback did not switch to math")
        let valid = try evaluate(math.webView, #"""
        document.querySelectorAll('.katex-display').length === 3 &&
        document.querySelector('img') === null && !window.injected &&
        document.getElementById('content').textContent.includes('notARealCommand') &&
        document.fonts.check('16px KaTeX_Main') && document.fonts.status === 'loaded'
        """#) as? Bool
        if valid != true {
            let diagnostic = try evaluate(math.webView, #"""
            JSON.stringify({displays:document.querySelectorAll('.katex-display').length,
            images:document.querySelectorAll('img').length,injected:!!window.injected,
            fallback:document.getElementById('content').textContent.includes('notARealCommand'),
            mainFont:document.fonts.check('16px KaTeX_Main'),fonts:document.fonts.status})
            """#)
            throw IntegrationChecks.Failure(description: "display/font/text check failed: \(diagnostic ?? "unknown")")
        }
        try IntegrationChecks.require(content.hitTest(NSPoint(x: 3, y: 3)) === content, "math child consumed resize edge")
        let rightClick = NSEvent.mouseEvent(with: .rightMouseDown, location: NSPoint(x: 40, y: 40),
            modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1)!
        let menu = math.menu(for: rightClick)
        try IntegrationChecks.require(menu?.items.count == 2 && menu?.items.first?.target === content,
                                      "formula copy/close menu is not owned by the native pin")
        _ = try evaluate(math.webView, "document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'})); null")
        try wait { !panel.isVisible }
        print("PASS: offline WKWebView, six delimiter variants, inline/display layout, fonts, malformed TeX fallback, literal HTML, native resize edges and Escape")
    }
}
