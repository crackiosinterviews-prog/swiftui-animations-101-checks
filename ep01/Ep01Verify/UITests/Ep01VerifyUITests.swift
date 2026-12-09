import XCTest

final class Ep01VerifyUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTwoLaneTap() throws {
        let app = XCUIApplication()
        app.launch()
        app.navigationBars["Ep 1 Verify"].waitForExistence(timeout: 5)
        app.staticTexts["Two-lane: withAnimation vs .animation(value:)"].tap()
        app.buttons["DotExplicit.Tap"].tap()
        app.buttons["DotImplicit.Tap"].tap()
    }
}