import XCTest

/// Walks through the app with demo data and saves App Store screenshots.
///
/// Run it with `scripts/screenshots.sh`, which installs a fresh copy, sets a clean status bar,
/// and passes the output folder in `SCREENSHOT_DIR`. Without that variable the screenshots are
/// only attached to the test result.
@MainActor
final class AppStoreScreenshots: XCTestCase {
    private var app: XCUIApplication!
    private var outputDir: URL?

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // As a Pro user, so the trip shows its weather; the paywall shot relaunches without it.
        app.launchArguments = ["-demoData", "-demoPro"]
        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty {
            outputDir = URL(fileURLWithPath: dir)
            try FileManager.default.createDirectory(at: outputDir!, withIntermediateDirectories: true)
        }
    }

    func testCaptureScreenshots() throws {
        app.launch()

        // 1. Trips list
        XCTAssertTrue(app.staticTexts["Lisbon weekend"].waitForExistence(timeout: 10))
        settle()
        snap("1-trips")

        // 2. A trip partway through packing
        app.staticTexts["Lisbon weekend"].tap()
        XCTAssertTrue(app.buttons["Trip options"].waitForExistence(timeout: 5))
        settle()
        snap("2-trip")

        // 3. Pack-by reminder
        app.buttons["Trip options"].tap()
        let reminder = app.buttons["Set reminder"]
        XCTAssertTrue(reminder.waitForExistence(timeout: 5))
        reminder.tap()
        let toggle = app.switches["Remind me to pack"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.exists ? toggle.switches.firstMatch.tap() : toggle.tap()
        settle(1.5)
        snap("3-reminder")
        dismissSheet()

        // 4. New trip: templates and saved trip types
        app.navigationBars.buttons.element(boundBy: 0).tap() // back to Trips
        let add = app.buttons["Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let newTrip = app.buttons["New trip"]
        XCTAssertTrue(newTrip.waitForExistence(timeout: 5))
        newTrip.tap()
        hideKeyboard()
        // The templates sit below the name, travel and bag sections: scroll until they show.
        let beach = app.staticTexts["Beach"]
        for _ in 0..<3 where !(beach.exists && beach.isHittable) {
            app.swipeUp()
            settle(0.5)
        }
        XCTAssertTrue(beach.waitForExistence(timeout: 5))
        beach.tap() // pick a template
        hideKeyboard()
        settle(1.5)
        snap("4-new-trip")
        app.buttons["Cancel"].tap()

        // 5. Pro, from the Account tab, as a free user so the plans show
        app.terminate()
        app.launchArguments = ["-demoData"]
        app.launch()
        XCTAssertTrue(app.buttons["Account"].waitForExistence(timeout: 10))
        app.buttons["Account"].tap()
        let pro = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Forget Nothing Pro")).firstMatch
        XCTAssertTrue(pro.waitForExistence(timeout: 5))
        pro.tap()
        _ = app.buttons["Restore Purchases"].waitForExistence(timeout: 10)
        settle(2.5) // let StoreKit prices load
        snap("5-pro")
    }

    // MARK: Helpers

    private func settle(_ seconds: TimeInterval = 1) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// The name field is focused when the sheet opens. Close the first-run keyboard tip if it shows,
    /// then type a return, which ends editing and hides the keyboard. (Tapping the return key
    /// itself fails on some keyboards, whose key can't be scrolled into view.)
    /// Right after that the keyboard is still on screen, sliding away, so wait for it to go.
    private func hideKeyboard() {
        let tip = app.buttons["Continue"]
        if tip.waitForExistence(timeout: 2) { tip.tap(); settle() }
        let keyboard = app.keyboards.firstMatch
        guard keyboard.exists else { return }
        app.typeText("\n")
        _ = keyboard.waitForNonExistence(timeout: 3)
        settle()
    }

    private func dismissSheet() {
        for label in ["Cancel", "Done", "Close"] where app.buttons[label].exists {
            app.buttons[label].firstMatch.tap()
            settle()
            return
        }
        app.swipeDown(velocity: .fast)
        settle()
    }

    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let outputDir else { return }
        let device = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "device"
        let file = outputDir.appendingPathComponent("\(device) - \(name).png")
        try? shot.pngRepresentation.write(to: file)
    }
}
