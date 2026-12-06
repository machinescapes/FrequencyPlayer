import XCTest
#if os(iOS)
import UIKit
#endif

final class FrequencyUITests: XCTestCase {
    @MainActor
    func testUKGuideRoundTrip() {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        #endif
        let app = XCUIApplication()
        app.launch()
        let guide = app.buttons["nav.guide"]
        XCTAssertTrue(guide.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["UK channels"].exists)
        capture("channels")

        #if os(tvOS)
        let remote = XCUIRemote.shared
        if !app.buttons["nav.channels"].hasFocus { remote.press(.up) }
        for _ in 0..<3 where !guide.hasFocus { remote.press(.right) }
        XCTAssertTrue(guide.hasFocus)
        remote.press(.select)
        XCTAssertTrue(app.buttons["Now"].waitForExistence(timeout: 5))
        let timeline = app.buttons["guide.remote"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 5))
        for _ in 0..<3 where !timeline.hasFocus { remote.press(.down) }
        XCTAssertTrue(timeline.hasFocus)
        let firstChannel = timeline.label
        remote.press(.down)
        XCTAssertNotEqual(timeline.label, firstChannel)
        remote.press(.right)
        capture("guide-remote")
        remote.press(.select)
        #else
        guide.clickOrTap()
        XCTAssertTrue(app.buttons["Now"].waitForExistence(timeout: 5))
        let programme = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "programme.")).firstMatch
        XCTAssertTrue(programme.waitForExistence(timeout: 8))
        capture("guide")
        #if os(iOS)
        let timeline = app.scrollViews["guide.timeline"]
        if timeline.exists {
            timeline.swipeLeft()
            timeline.swipeUp()
            capture("scrolled")
            for _ in 0..<4 where !programme.exists { timeline.swipeDown() }
            app.buttons["Now"].tap()
            XCTAssertTrue(programme.waitForExistence(timeout: 6))
        }
        #endif
        programme.clickOrTap()
        #endif

        let player = app.buttons["details.player"]
        XCTAssertTrue(player.waitForExistence(timeout: 8))
        capture("details")
        #if os(tvOS)
        if !player.hasFocus { remote.press(.down) }
        remote.press(.select)
        #else
        player.clickOrTap()
        #endif
        let back = app.buttons["player.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        capture("player")
        #if os(tvOS)
        remote.press(.select)
        #else
        back.clickOrTap()
        #endif
        XCTAssertTrue(player.waitForExistence(timeout: 5))
        capture("restored")
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

#if !os(tvOS)
private extension XCUIElement {
    @MainActor
    func clickOrTap() {
        #if os(macOS)
        click()
        #else
        tap()
        #endif
    }
}
#endif
