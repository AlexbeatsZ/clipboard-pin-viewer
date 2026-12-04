import AppKit
import XCTest
@testable import ClipboardPinViewer

final class ClipboardPinViewerTests: XCTestCase {
    func testMathRoutingAndBundledOfflineResources() {
        for source in [#"$x^2$"#, #"$$\frac{1}{2}$$"#, #"\(x\)"#, #"\[x\]"#,
                       #"\\(x\\)"#, #"\\[x\\]"#] {
            XCTAssertTrue(PinMath.containsCandidate(source), source)
        }
        XCTAssertFalse(PinMath.containsCandidate("ordinary text"))
        XCTAssertFalse(PinMath.containsCandidate("$unclosed"))
    }
    func testHistorySkipsVisibleAndReopensClosedItems() {
        let history = ClipboardHistory(pasteboard: .withUniqueName())
        let first = ClipboardItem.text("first")
        let second = ClipboardItem.text("second")
        history.insert(first)
        history.insert(second)
        XCTAssertEqual(history.next(excluding: [])?.signature, second.signature)
        XCTAssertEqual(history.next(excluding: [second.signature])?.signature, first.signature)
        XCTAssertNil(history.next(excluding: [first.signature, second.signature]))
        XCTAssertEqual(history.next(excluding: [first.signature])?.signature, second.signature)
    }

    func testBoundedHistoryMovesCopiedDuplicatesToFront() {
        let history = ClipboardHistory(pasteboard: .withUniqueName())
        for i in 0..<50 { history.insert(.text("item \(i)")) }
        XCTAssertEqual(history.items.count, 30)
        history.insert(.text("item 25"))
        XCTAssertEqual(history.items.first?.text, "item 25")
        XCTAssertEqual(history.items.count, 30)
        XCTAssertEqual(Set(history.items.map(\.signature)).count, 30)
        history.clear()
        XCTAssertTrue(history.items.isEmpty)
    }

    func testConcealedAndUnchangedClipboardAreNotRecorded() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let history = ClipboardHistory(pasteboard: pasteboard)
        pasteboard.setString("regular", forType: .string)
        history.capture()
        history.capture()
        XCTAssertEqual(history.items.count, 1)
        pasteboard.clearContents()
        pasteboard.setString("password", forType: .string)
        pasteboard.setData(Data(), forType: .init("org.nspasteboard.ConcealedType"))
        history.capture()
        XCTAssertEqual(history.items.map(\.text), ["regular"])
        history.clear()
        history.capture()
        XCTAssertTrue(history.items.isEmpty)
    }

    func testTextInitialSizeCapAndImageFit() {
        let area = NSSize(width: 1440, height: 900)
        let text = String(repeating: "长文本 Some text\n", count: 1000)
        let size = PinGeometry.textSize(text, area: area)
        XCTAssertLessThanOrEqual(size.width, area.width / 3)
        XCTAssertLessThanOrEqual(size.height, area.height / 3)
        let image = PinGeometry.imageSize(NSSize(width: 6000, height: 3000), area: area)
        XCTAssertEqual(image.width / image.height, 2, accuracy: 0.001)
        XCTAssertLessThanOrEqual(image.width, area.width - 180)
        XCTAssertLessThanOrEqual(image.height, area.height - 180)
    }

    func testAspectRatioUsesDominantCornerAxisAndKeepsOppositeCorner() {
        let original = NSRect(x: 100, y: 100, width: 400, height: 200)
        let horizontal = PinGeometry.resized(original, delta: NSPoint(x: 100, y: -1), edges: 6, aspect: 2)
        XCTAssertEqual(horizontal.width, 500)
        XCTAssertEqual(horizontal.height, 250)
        XCTAssertEqual(horizontal.maxY, original.maxY)
        let vertical = PinGeometry.resized(original, delta: NSPoint(x: -1, y: 100), edges: 9, aspect: 2)
        XCTAssertEqual(vertical.width, 600)
        XCTAssertEqual(vertical.height, 300)
        XCTAssertEqual(vertical.maxX, original.maxX)
        let tiny = PinGeometry.resized(original, delta: NSPoint(x: -1000, y: 1000), edges: 6, aspect: 2)
        XCTAssertGreaterThanOrEqual(tiny.width, 64)
        XCTAssertGreaterThanOrEqual(tiny.height, 48)
        XCTAssertEqual(tiny.width / tiny.height, 2, accuracy: 0.001)
    }
}
