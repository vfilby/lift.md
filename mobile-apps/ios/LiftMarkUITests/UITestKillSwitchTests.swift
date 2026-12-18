import XCTest

/// Proves the UI-test kill switch contract both ways: the Debug app exits on
/// the `UITestKill.notification` Darwin notification, and a `launch()` right
/// after it has nothing to terminate. Runs in the Smoke plan so a regression
/// on either side (app listener removed, notification name drift) is caught on
/// every PR rather than by the nightly. See e2e-spec/runners/xcuitest/README.md.
final class UITestKillSwitchTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        UITestKill.ensureNotRunning(XCUIApplication())
    }

    func testKillSwitchExitsAppPromptly() {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-data"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: UITestTiming.scaled(10)),
                      "app should be running in the foreground after launch")

        XCTAssertTrue(UITestKill.post(to: app, timeout: UITestTiming.scaled(10)),
                      "Debug app must exit on the UI-test kill notification without terminate()")
        XCTAssertEqual(app.state, .notRunning)

        // A launch straight after the kill must not trip over a lingering process.
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: UITestTiming.scaled(10)),
                      "relaunch after kill should come up cleanly")
    }
}
