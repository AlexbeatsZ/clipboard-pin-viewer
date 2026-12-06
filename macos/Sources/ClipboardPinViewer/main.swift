import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let history: ClipboardHistory
    private(set) var panels: [PinPanel] = []
    private var hotKey: GlobalHotKey?
    private var statusItem: NSStatusItem?
    private var timer: Timer?
    private var counter = 0
    private var feedbackTimer: Timer?
    let testing: Bool

    init(testing: Bool = false, pasteboard: NSPasteboard = .general) {
        self.testing = testing
        history = ClipboardHistory(pasteboard: pasteboard)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        fputs("Clipboard Pin Viewer 0.4.0: application launched\n", stderr)
        if testing { return }
        // LaunchServices and launchd may both be used to open the same installed app.
        if NSRunningApplication.runningApplications(withBundleIdentifier: "com.alexbeats.clipboard-pin-viewer").count > 1 {
            NSApp.terminate(nil)
            return
        }
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "pin.square", accessibilityDescription: "Clipboard Pin Viewer")
        status.button?.toolTip = "Clipboard Pin Viewer · F1 贴图"
        statusItem = status
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        do {
            hotKey = try GlobalHotKey()
            hotKey?.onPress = { [weak self] in self?.showNext() }
            fputs("Clipboard Pin Viewer: F1 registered\n", stderr)
        } catch {
            let alert = NSAlert()
            alert.messageText = "F1 全局快捷键注册失败"
            alert.informativeText = "请关闭占用 F1 的程序后重新打开 Clipboard Pin Viewer。仍可从菜单栏贴图。\n\(error)"
            alert.runModal()
        }
        history.capture()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.history.capture() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc func showNext() {
        history.capture()
        guard let item = history.next(excluding: Set(panels.map { $0.item.signature })) else {
            feedback(history.items.isEmpty ? "剪贴板暂无可展示的文字或图片" : "剪贴板历史已全部贴在屏幕上")
            return
        }
        show(item)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showNext()
        return true
    }

    func show(_ item: ClipboardItem) {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) })
                ?? NSScreen.main else { return }
        let panel = PinPanel(item: item, screen: screen, index: counter)
        counter += 1
        panels.append(panel)
        panel.onClose = { [weak self, weak panel] in
            self?.panels.removeAll { $0 === panel }
        }
        while panels.count > 24 { panels.first?.close() }
        panel.makeKeyAndOrderFront(nil)
        if let content = panel.contentView as? PinContentView, let text = content.textView {
            panel.makeFirstResponder(text)
            text.setSelectedRange(NSRange(location: 0, length: 0))
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        menu.removeAllItems()
        add("显示下一条 (F1)", action: #selector(showNext), to: menu)
        add("关闭全部贴图 (\(panels.count))", action: #selector(closeAll), to: menu)
        add("清空本次剪贴板历史 (\(history.items.count))", action: #selector(clearHistory), to: menu)
        menu.addItem(.separator())
        let path = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.alexbeats.clipboard-pin-viewer.plist").path
        let enabled = FileManager.default.fileExists(atPath: path)
        menu.addItem(NSMenuItem(title: "登录时启动：\(enabled ? "已启用" : "未启用")", action: nil, keyEquivalent: ""))
        add("使用说明…", action: #selector(showHelp), to: menu)
        menu.addItem(.separator())
        add("退出 Clipboard Pin Viewer", action: #selector(quit), to: menu)
    }

    private func add(_ title: String, action: Selector, to menu: NSMenu) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
    }

    private func feedback(_ message: String) {
        guard let button = statusItem?.button else { return }
        feedbackTimer?.invalidate()
        button.image = nil
        button.title = "·"
        button.toolTip = message
        let popover = NSPopover()
        let controller = NSViewController()
        let label = NSTextField(labelWithString: message)
        label.frame = NSRect(x: 16, y: 12, width: 310, height: 24)
        controller.view = NSView(frame: NSRect(x: 0, y: 0, width: 342, height: 48))
        controller.view.addSubview(label)
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        feedbackTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in
            popover.close()
            self?.statusItem?.button?.title = ""
            self?.statusItem?.button?.image = NSImage(systemSymbolName: "pin.square", accessibilityDescription: "贴图")
        }
    }

    @objc func closeAll() { for panel in panels { panel.close() } }
    @objc func clearHistory() { history.clear() }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func showHelp() {
        let alert = NSAlert()
        alert.messageText = "Clipboard Pin Viewer 0.4.0"
        alert.informativeText = "F1：依次贴出尚未显示的剪贴板文字/图片。\n文字拖动：移动；Option+拖动：选择文字，⌘C 复制。\n源码按钮：切换原文/渲染；边缘：缩放。\n图片拖动内容：移动。\n滚轮/触控板：滚动文字；Esc：关闭当前贴图。\n右键：复制内容或关闭。\n\n仅保留运行期间最近 30 条历史（最多 64 MiB），退出即清空，不保存到磁盘。\n内置键盘若 F1 用于亮度，可按 Fn+F1。"
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        feedbackTimer?.invalidate()
        closeAll()
    }
}

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
if CommandLine.arguments.contains("--math-self-test") {
    application.setActivationPolicy(.regular)
    _ = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: false) { _ in
        do { try MathIntegrationChecks.run(); exit(0) }
        catch { fputs("FAIL: \(error)\n", stderr); exit(1) }
    }
    application.run()
} else if CommandLine.arguments.contains("--interaction-demo") {
    application.setActivationPolicy(.regular)
    let panel = PinPanel(item: .text(MathIntegrationChecks.sample), screen: NSScreen.main!, index: 0)
    let board = NSPasteboard(name: .init("com.alexbeats.clipboard-pin-viewer.interaction-test"))
    board.clearContents()
    (panel.contentView as? PinContentView)?.mathView?.copyPasteboard = board
    let moveObserver = NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification,
        object: panel, queue: .main) { _ in
        print("DEMO moved: \(panel.frame.origin)")
        fflush(stdout)
    }
    panel.onClose = { application.terminate(nil) }
    panel.makeKeyAndOrderFront(nil)
    application.activate(ignoringOtherApps: true)
    withExtendedLifetime(panel) { application.run() }
    board.releaseGlobally()
    NotificationCenter.default.removeObserver(moveObserver)
} else if CommandLine.arguments.contains("--self-test") || CommandLine.arguments.contains("--panel-self-test") {
    do {
        try IntegrationChecks.run(checkHotkey: !CommandLine.arguments.contains("--panel-self-test"))
        print(CommandLine.arguments.contains("--panel-self-test")
            ? "PASS: clipboard, history, native panels, hit testing, drag, resize, scrolling and Escape (F1 not claimed)"
            : "PASS: clipboard, history, native panels, hit testing, drag, resize, scrolling, Escape and hotkey registration")
    } catch {
        fputs("FAIL: \(error)\n", stderr)
        exit(1)
    }
} else {
    let delegate = AppDelegate()
    application.delegate = delegate
    withExtendedLifetime(delegate) { application.run() }
}
