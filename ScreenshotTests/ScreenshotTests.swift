import XCTest

/// Walks through the preview mode (the Simulator has no Bluetooth radio) and keeps
/// screenshots: pull them out of the .xcresult bundle with `xcresulttool`.
final class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testPreviewWalkthrough() throws {
        for theme in ["dark", "light"] {
            let app = XCUIApplication()
            app.launchArguments = ["-appearance", theme]
            app.launch()
            let preview = app.buttons["previewButton"]
            XCTAssertTrue(preview.waitForExistence(timeout: 10))
            attach("\(theme)-1-connection", of: app)
            preview.tap()

            let power = app.buttons["Éteindre le poêle"]
            XCTAssertTrue(power.waitForExistence(timeout: 5))
            attach("\(theme)-2-home", of: app)
            app.swipeUp()
            attach("\(theme)-3-home-bottom", of: app)

            app.buttons["openSchedule"].tap()
            let wheel = app.otherElements["chrono-wheel"]
            XCTAssertTrue(wheel.waitForExistence(timeout: 5))
            attach("\(theme)-4-schedule", of: app)

            // Drag clockwise on the ring, from 12 h (bottom) to 18 h (left).
            app.buttons["chrono-brush-1"].tap()
            wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92))
                .press(forDuration: 0.1, thenDragTo: wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)))
            XCTAssertTrue(app.buttons["Envoyer au poêle"].waitForExistence(timeout: 3))
            attach("\(theme)-5-schedule-painted", of: app)
            app.buttons["Envoyer au poêle"].tap()
            XCTAssertTrue(app.buttons["Programmation à jour"].waitForExistence(timeout: 5))
            app.buttons["Fermer"].tap()

            app.buttons["Réglages"].tap()
            attach("\(theme)-6-settings", of: app)
            let history = app.buttons["Historique des alarmes"]
            if !history.isHittable { app.swipeUp() }
            history.tap()
            XCTAssertTrue(app.staticTexts["A04 · Échec de l'allumage"].waitForExistence(timeout: 5))
            attach("\(theme)-7-alarm-history", of: app)
            app.terminate()
        }
    }

    private func attach(_ name: String, of app: XCUIApplication) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
