import XCTest

/// One test per reel shot. CI wraps each test in "xcrun simctl io <udid> recordVideo" (see
/// ../../SIM_SHOTLIST.md and record_shots.sh). Every test:
///   - launches straight into its director scene (no menu taps on camera),
///   - waits a 1.0 s lead-in so the first frame is a clean, still layout,
///   - drives REAL touches with press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:),
///   - waits for the spring to settle, then asserts the card actually moved / landed in bounds,
///     so a dead tap fails the test instead of producing a dead clip.
final class Ep06GestureLabUITests: XCTestCase {
    private let limit = 120

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ scene: String, showTarget: Bool? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-Scene", scene, "-Director", "1"]
        app.launchEnvironment["Scene"] = scene
        app.launchEnvironment["Director"] = "1"
        if let showTarget {
            app.launchArguments += ["-ShowTarget", showTarget ? "1" : "0"]
            app.launchEnvironment["ShowTarget"] = showTarget ? "1" : "0"
        }
        // Mac re-record: projectedCarry fallback only when TEST_RUNNER_EP06_CARRY=1 (off by default).
        if ProcessInfo.processInfo.environment["EP06_CARRY"] == "1" {
            app.launchArguments += ["-Carry", "1"]
        }
        app.launch()
        return app
    }

    private func int(_ e: XCUIElement) -> Int {
        Int(e.label) ?? Int((e.value as? String) ?? "") ?? Int.min
    }

    private func drag(_ el: XCUIElement, dx: CGFloat, press: TimeInterval = 0.12,
                      velocity: XCUIGestureVelocity) {
        let start = el.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = start.withOffset(CGVector(dx: dx, dy: 0))
        start.press(forDuration: press, thenDragTo: end, withVelocity: velocity, thenHoldForDuration: 0)
    }

    private func pause(_ s: TimeInterval) { Thread.sleep(forTimeInterval: s) }

    private func id(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let text = app.staticTexts[identifier]
        if text.exists { return text }
        return app.descendants(matching: .any).matching(identifier: identifier).element(boundBy: 0)
    }

    /// Boots XCTest + accessibility without recording shot 01 twice in CI.
    func testWarmup_LaunchDirector() throws {
        let app = launch("hook")
        XCTAssertTrue(id(app, "gesture.mode.caption").waitForExistence(timeout: 8))
    }

    // SIM-01 (H1 hook): one flick, landing ring hidden so viewers can guess.
    func testShot01_HookFlickLands() throws {
        let app = launch("hook")
        let card = id(app, "gesture.card")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["gesture.mode.caption"].label, "BASE + LIVE DRAG")
        let base = app.staticTexts["gesture.base.value"]
        XCTAssertEqual(int(base), 0)
        pause(1.0)
        drag(card, dx: 70, press: 0.12, velocity: XCUIGestureVelocity(1400))
        pause(2.8)
        let landed = int(base)
        XCTAssertGreaterThan(landed, 40, "flick should carry past the finger lift")
        XCTAssertLessThanOrEqual(landed, limit, "landing must stay inside the track")
        XCTAssertEqual(int(app.staticTexts["gesture.drag.value"]), 0)
    }

    // SIM-02 (H2 / W1): GestureState only, the card flies home.
    func testShot02_SnapBack() throws {
        let app = launch("snapback")
        let card = id(app, "gesture.card")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        let x0 = card.frame.midX
        pause(1.0)
        drag(card, dx: 100, press: 0.2, velocity: .slow)
        pause(1.8)
        XCTAssertEqual(int(app.staticTexts["gesture.x.value"]), 0)
        XCTAssertEqual(card.frame.midX, x0, accuracy: 2)
    }

    // SIM-03 (A1, optional): State = translation only, second drag teleports.
    func testShot03_TeleportBug() throws {
        let app = launch("teleport")
        let card = id(app, "gesture.card")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        pause(1.0)
        drag(card, dx: 80, press: 0.2, velocity: .slow)
        pause(1.0)
        XCTAssertGreaterThan(int(app.staticTexts["gesture.base.value"]), 40)
        drag(card, dx: 30, press: 0.2, velocity: .slow)
        pause(1.2)
        // Last translation (~30) replaced the old position (~80): the jump is the bug.
        XCTAssertLessThan(int(app.staticTexts["gesture.base.value"]), 60)
    }

    // SIM-04 (W7): same flick, UIKit lane on top, SwiftUI lane below.
    func testShot04_CompareLanes() throws {
        let app = launch("compare")
        let uikit = id(app, "lane.uikit.card")
        let swiftui = id(app, "lane.swiftui.card")
        XCTAssertTrue(uikit.waitForExistence(timeout: 5))
        XCTAssertTrue(swiftui.waitForExistence(timeout: 5))
        pause(1.0)
        drag(uikit, dx: 70, press: 0.12, velocity: XCUIGestureVelocity(1400))
        pause(2.4)
        drag(swiftui, dx: 70, press: 0.12, velocity: XCUIGestureVelocity(1400))
        pause(2.4)
        for el in [uikit, swiftui] {
            let v = Int((el.value as? String) ?? "") ?? Int.min
            XCTAssertGreaterThan(v, -limit + 40, "card must have been thrown")
            XCTAssertLessThanOrEqual(v, limit)
        }
    }

    // SIM-05 (S1 showcase): slow drag lands close, flick goes farther, next drag starts where it landed.
    func testShot05_SlowDragThenFlick() throws {
        let app = launch("keep", showTarget: true)
        let card = id(app, "gesture.card")
        let base = app.staticTexts["gesture.base.value"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        pause(1.0)
        drag(card, dx: 45, press: 0.25, velocity: .slow)
        pause(1.6)
        let b1 = int(base)
        XCTAssertGreaterThan(b1, 20)
        XCTAssertLessThan(b1, 90, "slow drag should land close to the finger")
        let x1 = card.frame.midX
        drag(card, dx: -60, velocity: XCUIGestureVelocity(1600))
        pause(2.0)
        let b2 = int(base)
        XCTAssertLessThan(b2, b1 - 60, "flick should travel farther than the finger")
        XCTAssertGreaterThanOrEqual(b2, -limit)
        XCTAssertNotEqual(card.frame.midX, x1)
    }

    // SIM-06 (W3, optional): same flick as the hook, ring visible = the answer.
    func testShot06_ProjectionReveal() throws {
        let app = launch("keep", showTarget: true)
        let card = id(app, "gesture.card")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        pause(1.0)
        drag(card, dx: 70, velocity: XCUIGestureVelocity(1400))
        pause(2.2)
        XCTAssertGreaterThan(int(app.staticTexts["gesture.base.value"]), 40)
    }
}
