import XCTest
#if os(iOS)
import UIKit
#endif

final class FrequencyUITests: XCTestCase {
    #if os(iOS)
    @MainActor
    func testXCProviderSignInAndGuide() async throws {
        let portal = "http://127.0.0.1:44187"
        let url = try XCTUnwrap(URL(string: portal + "/player_api.php"))
        var request = URLRequest(url: url)
        request.timeoutInterval = 2
        guard (try? await URLSession.shared.data(for: request)) != nil else {
            throw XCTSkip("Start the local XC fixture server to run this test.")
        }
        let app = XCUIApplication()
        app.launchArguments = ["--offline-review", "--xc-fixture"]
        app.launch()
        let setup = app.buttons["nav.source"]
        XCTAssertTrue(setup.waitForExistence(timeout: 8))
        setup.tap()
        let portalField = app.textFields["xc.portal"]
        XCTAssertTrue(portalField.waitForExistence(timeout: 5))
        portalField.tap()
        portalField.typeText(portal + "/agent")
        let username = app.textFields["xc.username"]
        username.tap()
        username.typeText("demo")
        let password = app.secureTextFields["xc.password"]
        password.tap()
        password.typeText("demo-pass")
        let agent = app.textFields["xc.userAgent"]
        agent.tap()
        agent.typeText("Frequency Fixture Client/1.0")
        app.buttons["xc.submit"].tap()
        let approval = app.alerts.buttons.matching(identifier: "xc.confirmHTTP").firstMatch
        XCTAssertTrue(approval.waitForExistence(timeout: 5))
        approval.tap()
        let category = app.buttons["xc.category.200"]
        XCTAssertTrue(category.waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["Provider channels"].exists)
        category.tap()
        XCTAssertTrue(app.staticTexts["Provider channels"].waitForExistence(timeout: 10))
        let channel = app.buttons["channel.xc:910"]
        XCTAssertTrue(channel.exists)
        channel.tap()
        XCTAssertTrue(app.staticTexts["XC Evening News & Weather"].waitForExistence(timeout: 5))
        capture("xc-provider-and-guide")
        app.buttons["channel.xc:911"].tap()
        XCTAssertTrue(app.staticTexts["XC Now and Next"].waitForExistence(timeout: 6))

        app.terminate()
        app.launchArguments = ["--xc-fixture"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Provider channels"].waitForExistence(timeout: 8))
        app.buttons["nav.source"].tap()
        XCTAssertEqual(app.textFields["xc.userAgent"].value as? String, "Frequency Fixture Client/1.0")
        app.buttons["xc.useUK"].tap()
        XCTAssertTrue(app.staticTexts["UK channels"].waitForExistence(timeout: 8))
    }
    #endif

    @MainActor
    func testChannelPreviewAndFullScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-review"]
        app.launch()
        let first = app.buttons["channel.channel:bbconelondon.uk"]
        let second = app.buttons["channel.channel:bbctwo.uk"]
        let preview = app.staticTexts["preview.channel"]
        let back = app.buttons["player.back"]
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        #if os(tvOS)
        let remote = XCUIRemote.shared
        for _ in 0..<3 where !preview.exists { remote.press(.down) }
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        let initialChannel = preview.label
        remote.press(.right)
        XCTAssertNotEqual(preview.label, initialChannel)
        let watchedChannel = preview.label
        XCTAssertFalse(back.exists)
        capture("apple-tv-channel-sidebar")
        remote.press(.select)
        #else
        first.clickOrTap()
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "BBC One")
        XCTAssertFalse(back.exists)
        second.clickOrTap()
        XCTAssertEqual(preview.label, "BBC Two HD")
        XCTAssertFalse(back.exists)
        capture("touch-channel-preview")
        let watchedChannel = preview.label
        second.clickOrTap()
        #endif
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertEqual(back.label, "Back to channels")
        capture("full-screen-channel")
        #if os(tvOS)
        remote.press(.menu)
        #else
        back.clickOrTap()
        #endif
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, watchedChannel)
    }

    @MainActor
    func testUKGuideRoundTrip() {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        #endif
        let app = XCUIApplication()
        app.launchArguments = ["--offline-review"]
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
