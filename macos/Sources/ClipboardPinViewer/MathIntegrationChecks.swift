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
    <img src="https://example.invalid/" onerror="window.clipboardPayloadExecuted=true">

    | 名称 | 数值 |
    | --- | ---: |
    | 能量 | 42 |

    - [x] **完成**
    - [ ] 待做

    > [!note]+ 提示
    > 支持 Callout

    脚注[^a]

    [^a]: 说明

    ```js
    const literal = "$notMath$";
    ```

    ```mermaid
    flowchart LR
    A[开始] --> B[完成]
    ```
    """#

    static func wait(_ condition: () -> Bool, _ label: String = "renderer condition") throws {
        let deadline = Date().addingTimeInterval(20)
        while !condition() && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.02))
        }
        try IntegrationChecks.require(condition(), "math renderer timed out: \(label)")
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
        let previousApp = NSWorkspace.shared.frontmostApplication
        defer { previousApp?.activate(options: []) }
        NSApp.activate(ignoringOtherApps: true)
        guard let screen = NSScreen.main else { throw IntegrationChecks.Failure(description: "no screen") }
        let panel = PinPanel(item: .text(sample), screen: screen, index: 0)
        panel.makeKeyAndOrderFront(nil)
        defer { panel.close() }
        let content = panel.contentView as! PinContentView
        guard let math = content.mathView else { throw IntegrationChecks.Failure(description: "math routing failed") }
        try wait({ math.renderReport != nil }, "ready report")
        // Accessory applications can retain their key panel without being the
        // process NSApp reports active. Activation is covered by desktop input.
        let copyBoard = NSPasteboard.withUniqueName()
        defer { copyBoard.releaseGlobally() }
        math.copyPasteboard = copyBoard
        try IntegrationChecks.require(math.renderReport?["formulas"] as? Int == 6, "expected six rendered formulas")
        try IntegrationChecks.require(math.renderReport?["errors"] as? Int == 1, "invalid TeX did not fall back to source")
        try IntegrationChecks.require(!math.isHidden && content.scrollView!.isHidden, "native fallback did not switch to math")
        let valid = try evaluate(math.webView, #"""
        document.querySelectorAll('.katex-display').length === 3 &&
        document.querySelectorAll('table').length === 1 &&
        document.querySelectorAll('.task-list-item').length === 2 &&
        document.querySelectorAll('.callout details[open]').length === 1 &&
        document.querySelectorAll('.diagram svg').length === 1 &&
        document.querySelectorAll('.footnote-ref').length === 1 &&
        document.querySelectorAll('.hljs-keyword').length > 0 &&
        document.querySelector('img') === null && window.clipboardPayloadExecuted !== true &&
        document.getElementById('content').textContent.includes('notARealCommand') &&
        document.fonts.check('16px KaTeX_Main') && document.fonts.status === 'loaded'
        """#) as? Bool
        if valid != true {
            let diagnostic = try evaluate(math.webView, #"""
            JSON.stringify({displays:document.querySelectorAll('.katex-display').length,
            images:document.querySelectorAll('img').length,injected:window.clipboardPayloadExecuted === true,
            fallback:document.getElementById('content').textContent.includes('notARealCommand'),
            mainFont:document.fonts.check('16px KaTeX_Main'),fonts:document.fonts.status})
            """#)
            throw IntegrationChecks.Failure(description: "display/font/text check failed: \(diagnostic ?? "unknown")")
        }
        try IntegrationChecks.require(content.hitTest(NSPoint(x: 3, y: 3)) === content, "math child consumed resize edge")
        try IntegrationChecks.require(!math.isActionArea(NSPoint(x: 20, y: math.bounds.height - 15)), "content claimed as action")
        try IntegrationChecks.require(math.isActionArea(NSPoint(x: math.bounds.width - 30, y: math.bounds.height - 15)), "missing action hit area")
        try IntegrationChecks.require(math.shouldMove(at: NSPoint(x: 40, y: 40), option: false), "default content does not move")
        try IntegrationChecks.require(!math.shouldMove(at: NSPoint(x: 40, y: 40), option: true), "Option selection was claimed as move")
        // Exercise the unchanged source and the actual JavaScript/native copy bridge,
        // while using a unique pasteboard instead of the user's clipboard.
        _ = try evaluate(math.webView, "document.getElementById('toggle-source').click(); null")
        let original = try evaluate(math.webView, "document.getElementById('source').textContent") as? String
        try IntegrationChecks.require(original == sample, "source round trip changed text")
        _ = try evaluate(math.webView, #"document.getElementById('copy').click(); null"#)
        try wait({ copyBoard.string(forType: .string) == sample }, "full source copy")
        _ = try evaluate(math.webView, #"const range=document.createRange(); range.setStart(document.getElementById('source').firstChild,0); range.setEnd(document.getElementById('source').firstChild,2); getSelection().removeAllRanges(); getSelection().addRange(range); document.getElementById('copy').click(); null"#)
        try wait({ copyBoard.string(forType: .string) == "行内" }, "selected source copy")
        _ = try evaluate(math.webView, "document.getElementById('toggle-source').click(); null")
        let before = panel.frame
        if panel.isKeyWindow && NSApp.isActive {
        try drag(web: math.webView, panel: panel, from: NSPoint(x: 10, y: 17), to: NSPoint(x: 100, y: 17))
        try IntegrationChecks.require(panel.frame == before, "rendered selection moved the panel")
        let selection = try evaluate(math.webView, "String(getSelection())") as? String ?? ""
        try IntegrationChecks.require(!selection.isEmpty, "real WebKit drag did not select rendered text (flipped=\(math.webView.isFlipped), key=\(panel.isKeyWindow), active=\(NSApp.isActive))")
        _ = try evaluate(math.webView, "document.getElementById('copy').click(); null")
        try wait { copyBoard.string(forType: .string)?.isEmpty == false }
        // Source selection through native window dispatch, not a DOM Range.
        _ = try evaluate(math.webView, "document.getElementById('toggle-source').click(); null")
        try drag(web: math.webView, panel: panel, from: NSPoint(x: 10, y: 17), to: NSPoint(x: 90, y: 17))
        try IntegrationChecks.require(panel.frame == before, "source selection moved the panel")
        let sourceSelection = try evaluate(math.webView, "String(getSelection())") as? String ?? ""
        try IntegrationChecks.require(!sourceSelection.isEmpty, "real WebKit drag did not select source")
        _ = try evaluate(math.webView, "document.getElementById('copy').click(); null")
        try wait { copyBoard.string(forType: .string) == sourceSelection }
        } else {
            print("SKIP: foreground mouse dispatch (macOS did not activate this test process); run --interaction-demo with desktop input.")
        }
        // Native move and resize have a separate owner from the WebKit range.
        let down = IntegrationChecks.mouse(.leftMouseDown, point: NSPoint(x: 100, y: 100), panel: panel)
        content.mouseDown(with: down)
        content.mouseDragged(with: IntegrationChecks.mouse(.leftMouseDragged, point: NSPoint(x: 140, y: 120), panel: panel))
        content.mouseUp(with: IntegrationChecks.mouse(.leftMouseUp, point: NSPoint(x: 140, y: 120), panel: panel))
        try IntegrationChecks.require(abs(panel.frame.minX - before.minX - 40) < 1, "native window move failed")
        _ = try evaluate(math.webView, "document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'})); null")
        try wait { !panel.isVisible }
        print("PASS: offline WKWebView Markdown/table/task list/Callout/footnote/code/Mermaid, six formula delimiters, fonts, literal HTML, source round trip, selection/full copy bridge, native move/resize and Escape")
    }

    static func drag(web: WKWebView, panel: NSPanel, from: NSPoint, to: NSPoint) throws {
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(web)
        func send(_ type: NSEvent.EventType, _ point: NSPoint) {
            let native = NSPoint(x: point.x, y: web.isFlipped ? point.y : web.bounds.height - point.y)
            let location = web.convert(native, to: nil)
            let event = NSEvent.mouseEvent(with: type, location: location, modifierFlags: [.option],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)!
            NSApp.sendEvent(event)
            RunLoop.current.run(until: Date().addingTimeInterval(0.04))
        }
        send(.leftMouseDown, from)
        for step in 1...8 {
            send(.leftMouseDragged, NSPoint(x: from.x + (to.x - from.x) * CGFloat(step) / 8,
                                            y: from.y + (to.y - from.y) * CGFloat(step) / 8))
        }
        send(.leftMouseUp, to)
    }
}
