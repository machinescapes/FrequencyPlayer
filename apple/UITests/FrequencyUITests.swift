import XCTest
#if os(iOS)
import UIKit
#endif

final class FrequencyUITests: XCTestCase {
    #if os(iOS)
    @MainActor
    func testOnDemandCatalogueAndPlayback() {
        let app = XCUIApplication()
        app.launchArguments = ["--xc-fixture", "--od-fixture"]
        app.launch()
        let demand = app.buttons["nav.demand"]
        XCTAssertTrue(demand.waitForExistence(timeout: 12))
        demand.tap()
        let save = app.buttons["vod.save"]
        if save.waitForExistence(timeout: 4) {
            XCTAssertEqual(app.buttons["vod.category.movie:2"].value as? String, "Excluded")
            save.tap()
        }
        let movie = app.buttons.matching(identifier: "vod.title.movie:10").firstMatch
        XCTAssertTrue(movie.waitForExistence(timeout: 8))
        capture("on-demand-movies")
        movie.tap()
        let play = app.buttons["vod.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["player.back"].exists)
        play.tap()
        let toggle = app.buttons["player.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 15))
        toggle.tap()
        XCTAssertFalse(app.buttons["player.live"].exists)
        app.buttons["player.back"].tap()
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["vod.series"].tap()
        let show = app.buttons.matching(identifier: "vod.title.series:10").firstMatch
        XCTAssertTrue(show.waitForExistence(timeout: 6))
        show.tap()
        XCTAssertTrue(app.buttons["vod.episode:21"].waitForExistence(timeout: 5))
        capture("on-demand-episodes")
        app.buttons["Season 2"].tap()
        XCTAssertTrue(app.buttons["vod.episode:23"].waitForExistence(timeout: 4))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["vod.find"].tap()
        let field = app.textFields["vod.search"]
        field.tap()
        field.typeText("Bunny")
        XCTAssertTrue(movie.waitForExistence(timeout: 4))
        XCTAssertFalse(show.exists)
    }
    #endif

    #if os(iOS)
    #if targetEnvironment(simulator)
    @MainActor
    func testHomeRecorderTrial() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--guide", "--xc-fixture", "--recorder-trial"]
        app.launch()
        let action = app.buttons["details.record"]
        guard action.waitForExistence(timeout: 8) else {
            throw XCTSkip("Run RecorderProbe with the simulator Documents folder to pair.")
        }
        action.tap()
        let submit = app.alerts.buttons["Record from now"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        submit.tap()
        XCTAssertTrue(app.buttons["Scheduled"].waitForExistence(timeout: 8))
        capture("recorder-acknowledgement")
        app.terminate()
        Thread.sleep(forTimeInterval: 15)
        app.launch()
        let close = app.buttons["details.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 8))
        close.tap()
        let recordings = app.buttons["nav.recordings"]
        XCTAssertTrue(recordings.waitForExistence(timeout: 8))
        XCTAssertEqual(recordings.label, "My Recordings")
        recordings.tap()
        let cancel = app.buttons["Cancel recording"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 8))
        cancel.tap()
        let play = app.buttons["recording.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["Partial"].exists, "Stopped capture should publish a partial MP4")
        capture("recorder-library")
        play.tap()
        let toggle = app.buttons["player.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 16))
        XCTAssertEqual(toggle.label, "Pause")
        capture("recorder-playback")
        toggle.tap()
        XCTAssertEqual(toggle.label, "Play")
        XCTAssertFalse(app.buttons["player.live"].exists)
        let timeline = app.descendants(matching: .any)["recording.timeline"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 5))
        timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)).tap()
        XCTAssertEqual(toggle.label, "Play")
        capture("recording-timeline")
        app.buttons["player.back"].tap()
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        app.buttons["recording.delete"].tap()
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(play.exists)
        app.buttons["Select"].tap()
        app.buttons["Select All"].tap()
        XCTAssertTrue(app.buttons["Deselect All"].waitForExistence(timeout: 3))
        capture("recording-selection")
        app.buttons["Deselect All"].tap()
        XCTAssertFalse(app.buttons["Delete Selected (0)"].isEnabled)
        app.buttons["Select All"].tap()
        app.buttons["Delete Selected (1)"].tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["No recordings yet"].waitForExistence(timeout: 8))
    }
    #endif

    @MainActor
    func testGroupedChannelsFavouritesDefaultAndShowAll() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launch()
        let add = app.buttons["channels.add"]
        let selector = app.buttons["channels.category"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["nav.home"].exists)
        XCTAssertTrue(app.staticTexts["UK channels"].exists)
        add.tap()
        let one = "channel:bbconelondon.uk"
        let news = "channel:bbcnews.uk"
        for id in [news, one] {
            let row = app.buttons["favourite.\(id)"]
            XCTAssertTrue(row.waitForExistence(timeout: 4))
            row.tap()
        }
        app.buttons["favourites.done"].tap()
        app.terminate()
        app.launchArguments = ["--offline-review", "--xc-fixture"]
        app.launch()
        let first = app.buttons["channel.\(one)"]
        let second = app.buttons["channel.\(news)"]
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Favourites"].exists)
        XCTAssertTrue(second.exists)
        XCTAssertLessThan(first.frame.minY, second.frame.minY)
        XCTAssertEqual(first.frame.width, first.frame.height, accuracy: 2)
        XCTAssertEqual(first.value as? String, "Favourite")
        capture("channels-grouped-square-tiles")
        let showAll = app.buttons["channels.showAll"]
        for _ in 0..<3 where !showAll.isHittable { app.swipeUp() }
        XCTAssertTrue(showAll.isHittable)
        showAll.tap()
        XCTAssertTrue(app.staticTexts["UK channels"].waitForExistence(timeout: 4))
        XCTAssertTrue(selector.isHittable)
        selector.tap()
        app.buttons["News"].tap()
        XCTAssertTrue(second.waitForExistence(timeout: 4))
        XCTAssertFalse(first.exists)
    }

    @MainActor
    private func dragChannel(_ first: XCUIElement, after second: XCUIElement) {
        let handle = first.coordinate(withNormalizedOffset: CGVector(dx: 0.84, dy: 0.5))
        let target = second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        handle.press(forDuration: 0.8, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    @MainActor
    func testDragFavouriteOrderIntoGuide() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launch()
        let one = "channel:bbconelondon.uk"
        let two = "channel:bbctwo.uk"
        let news = "channel:bbcnews.uk"
        let first = app.buttons["channel.\(one)"]
        let second = app.buttons["channel.\(two)"]
        let guideFirst = app.buttons["guide.channel.\(one)"]
        let guideSecond = app.buttons["guide.channel.\(two)"]
        let guideNews = app.buttons["guide.channel.\(news)"]
        let channels = app.buttons["nav.channels"]
        let guide = app.buttons["nav.guide"]
        XCTAssertTrue(app.buttons["channels.add"].waitForExistence(timeout: 10))
        app.buttons["channels.add"].tap()
        for id in [one, two, news] { app.buttons["favourite.\(id)"].tap() }
        app.buttons["favourites.done"].tap()

        // Populate the guide first: the reordered subset has the exact same rows and membership.
        guide.tap()
        XCTAssertTrue(guideSecond.waitForExistence(timeout: 6))
        XCTAssertLessThan(guideFirst.frame.minY, guideSecond.frame.minY)
        channels.tap()
        let selector = app.buttons["channels.category"]
        selector.tap()
        app.buttons["Favourites"].tap()
        let edit = app.buttons["channels.reorder"]
        let cancel = app.buttons["channels.reorder.cancel"]
        let done = app.buttons["channels.reorder.done"]

        func dragFirstAfterSecond() {
            XCTAssertTrue(done.waitForExistence(timeout: 4))
            dragChannel(first, after: second)
            XCTAssertLessThan(second.frame.minX, first.frame.minX)
        }

        XCTAssertTrue(edit.waitForExistence(timeout: 4))
        edit.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["channel.channel:channel4london.uk"].exists)
        dragFirstAfterSecond()
        capture("favourites-edit-order")
        cancel.tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 4))
        XCTAssertLessThan(first.frame.minX, second.frame.minX)
        edit.tap()
        dragFirstAfterSecond()
        done.tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 4))
        XCTAssertLessThan(second.frame.minX, first.frame.minX)
        guide.tap()
        XCTAssertTrue(guideSecond.waitForExistence(timeout: 5))
        XCTAssertLessThan(guideSecond.frame.minY, guideFirst.frame.minY)
        XCTAssertLessThan(guideFirst.frame.minY, guideNews.frame.minY)
        let listing = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "programme.\(two):")).firstMatch
        XCTAssertTrue(listing.waitForExistence(timeout: 6))
        capture("guide-saved-favourite-order")
        app.terminate()
        app.launchArguments = ["--guide", "--offline-review", "--xc-fixture"]
        app.launch()
        XCTAssertTrue(guideFirst.waitForExistence(timeout: 8))
        XCTAssertLessThan(guideSecond.frame.minY, guideFirst.frame.minY)
        XCTAssertLessThan(guideFirst.frame.minY, guideNews.frame.minY)
        XCTAssertTrue(listing.waitForExistence(timeout: 6))
        channels.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["channel.channel:channel4london.uk"].exists)
        XCTAssertLessThan(second.frame.minX, first.frame.minX)
    }

    @MainActor
    func testChannelAndGuideCategories() {
        let app = XCUIApplication()
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launch()
        let picker = app.buttons["channels.category"]
        let guide = app.buttons["nav.guide"]
        let one = "channel:bbconelondon.uk"
        let two = "channel:bbctwo.uk"
        let news = "channel:bbcnews.uk"
        let first = app.buttons["guide.channel.\(one)"]
        let second = app.buttons["guide.channel.\(two)"]
        let newsRow = app.buttons["guide.channel.\(news)"]
        let guidePicker = app.buttons["guide.category"]
        XCTAssertTrue(guide.waitForExistence(timeout: 10))
        guide.tap()
        XCTAssertTrue(second.waitForExistence(timeout: 6), "A new source should have a usable guide")
        guidePicker.tap()
        app.buttons["Favourites"].tap()
        let add = app.buttons["guide.addFavourites"]
        XCTAssertTrue(add.waitForExistence(timeout: 4))
        add.tap()
        app.buttons["favourite.\(news)"].tap()
        app.buttons["favourite.\(one)"].tap()
        app.buttons["favourites.done"].tap()
        XCTAssertTrue(newsRow.waitForExistence(timeout: 6))
        XCTAssertTrue(first.exists)
        XCTAssertFalse(second.exists)
        XCTAssertLessThan(first.frame.minY, newsRow.frame.minY)
        app.buttons["nav.channels"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        app.buttons["Favourites"].tap()
        XCTAssertTrue(app.buttons["channel.\(news)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["channel.\(one)"].exists)
        XCTAssertFalse(app.buttons["channel.\(two)"].exists)
        capture("channels-favourites")
        picker.tap()
        app.buttons["General"].tap()
        XCTAssertTrue(app.buttons["channel.\(two)"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["channel.\(news)"].exists)
        guide.tap()
        XCTAssertTrue(newsRow.waitForExistence(timeout: 5))
        XCTAssertFalse(second.exists)
        let programme = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "programme.\(one):")).firstMatch
        XCTAssertTrue(programme.waitForExistence(timeout: 6))
        capture("guide-favourites")
        let mode = app.buttons["guide.mode"]
        if mode.exists {
            mode.tap()
            XCTAssertEqual(mode.label, "Timeline")
        }
        guidePicker.tap()
        app.buttons["News"].tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 4))
        XCTAssertTrue(newsRow.waitForExistence(timeout: 5))
        capture("guide-news")
        guidePicker.tap()
        app.buttons["General"].tap()
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        XCTAssertFalse(newsRow.exists)
        if mode.exists {
            mode.tap()
            XCTAssertEqual(mode.label, "Now/Next")
        }
        XCTAssertTrue(programme.waitForExistence(timeout: 6))
        let all = app.buttons["All categories"]
        guidePicker.tap()
        // The compact menu can open scrolled to its selected provider category.
        let menu = app.collectionViews.firstMatch
        if !all.waitForExistence(timeout: 1), menu.exists {
            menu.swipeDown(velocity: .fast)
        }
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        all.tap()
        XCTAssertTrue(newsRow.waitForExistence(timeout: 5))
        app.buttons["nav.channels"].tap()
        XCTAssertTrue(app.buttons["channel.\(two)"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["channel.\(news)"].exists)
        guide.tap()
        XCTAssertTrue(newsRow.waitForExistence(timeout: 4))
        XCTAssertTrue(second.waitForNonExistence(timeout: 4))
        app.terminate()
        app.launchArguments = ["--guide", "--xc-fixture", "--offline-review"]
        app.launch()
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertTrue(newsRow.exists)
        XCTAssertFalse(second.exists)
    }

    @MainActor
    func testChannelsPreviewAudioPreference() {
        let app = XCUIApplication()
        let arguments = ["--channels", "--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launchArguments = arguments + ["--reset-preview-audio-fixture"]
        app.launch()
        let picker = app.buttons["channels.category"]
        let first = app.buttons["channel.channel:bbconelondon.uk"]
        let preview = app.staticTexts["preview.channel"]
        let audio = app.buttons["preview.audio"]

        func showPreview() {
            XCTAssertTrue(picker.waitForExistence(timeout: 10))
            picker.tap()
            app.buttons["General"].tap()
            XCTAssertTrue(first.waitForExistence(timeout: 5))
            first.tap()
            XCTAssertTrue(audio.waitForExistence(timeout: 5))
        }

        showPreview()
        XCTAssertEqual(audio.value as? String, "On")
        let fullScreen = app.buttons["preview.watch"]
        XCTAssertEqual(fullScreen.label, "Open full screen")
        XCTAssertGreaterThanOrEqual(audio.frame.width, 44)
        XCTAssertGreaterThanOrEqual(audio.frame.height, 44)
        XCTAssertEqual(audio.frame.midY, fullScreen.frame.midY, accuracy: 2)
        XCTAssertLessThan(audio.frame.maxX, fullScreen.frame.minX)
        let initial = preview.label
        capture("channels-preview-audio-on")
        audio.tap()
        XCTAssertEqual(audio.value as? String, "Off")
        XCTAssertEqual(preview.label, initial)
        app.typeKey(XCUIKeyboardKey.downArrow.rawValue, modifierFlags: [])
        XCTAssertNotEqual(preview.label, initial)
        XCTAssertEqual(audio.value as? String, "Off")

        // The right edge leads from the grid to audio, then to full screen.
        for _ in 0..<8 { app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: []) }
        app.typeKey(XCUIKeyboardKey.leftArrow.rawValue, modifierFlags: [])
        let beforeToggle = preview.label
        app.typeKey(" ", modifierFlags: [])
        XCTAssertEqual(audio.value as? String, "On")
        XCTAssertEqual(preview.label, beforeToggle)
        audio.tap()
        capture("channels-preview-audio-off")
        app.terminate()
        app.launchArguments = arguments
        app.launch()
        showPreview()
        XCTAssertEqual(audio.value as? String, "Off")
        app.buttons["nav.guide"].tap()
        XCTAssertTrue(app.buttons["Now"].waitForExistence(timeout: 5))
        app.typeKey(XCUIKeyboardKey.downArrow.rawValue, modifierFlags: [])
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        let guideAudio = app.buttons["details.previewAudio"]
        XCTAssertTrue(guideAudio.waitForExistence(timeout: 5))
        XCTAssertEqual(guideAudio.value as? String, "Off")
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        XCTAssertEqual(guideAudio.value as? String, "On")
        XCTAssertFalse(app.buttons["player.back"].exists)
        capture("guide-preview-audio-on")
        app.buttons["details.close"].tap()
        app.buttons["nav.channels"].tap()
        XCTAssertTrue(audio.waitForExistence(timeout: 5))
        XCTAssertEqual(audio.value as? String, "On")
    }

    @MainActor
    func testGuideScrollsVerticallyFromBothColumnsAndOnlyProgrammesScrollTime() {
        let app = XCUIApplication()
        app.launchArguments = ["--guide", "--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launch()
        let timeline = app.scrollViews["guide.timeline"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 10))
        let rail = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "guide.channel."))
        let ruler = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "guide.time."))
        let top = rail.firstMatch
        XCTAssertTrue(top.waitForExistence(timeout: 5))
        XCTAssertTrue(ruler.firstMatch.waitForExistence(timeout: 5))
        let firstChannel = app.buttons[top.identifier]

        func drag(from: CGVector, to: CGVector) {
            timeline.coordinate(withNormalizedOffset: from).press(forDuration: 0.08,
                thenDragTo: timeline.coordinate(withNormalizedOffset: to))
        }
        func visibleTimes() -> [String] { ruler.allElementsBoundByIndex.map(\.identifier) }
        let initialTimes = visibleTimes()
        let originalRow = firstChannel.frame
        // Start on the rail and finish over the programmes. Time must stay fixed.
        drag(from: CGVector(dx: 0.07, dy: 0.50), to: CGVector(dx: 0.66, dy: 0.50))
        XCTAssertEqual(visibleTimes(), initialTimes)
        XCTAssertEqual(firstChannel.frame.minY, originalRow.minY, accuracy: 1)

        drag(from: CGVector(dx: 0.09, dy: 0.82), to: CGVector(dx: 0.09, dy: 0.31))
        XCTAssertFalse(firstChannel.exists)
        XCTAssertEqual(visibleTimes(), initialTimes)
        capture("guide-scrolled-from-channel-rail")

        // Drag back toward the top from the schedule, not the channel rail.
        for _ in 0..<3 where !firstChannel.exists {
            drag(from: CGVector(dx: 0.72, dy: 0.21), to: CGVector(dx: 0.72, dy: 0.87))
        }
        XCTAssertTrue(firstChannel.exists)
        XCTAssertEqual(visibleTimes(), initialTimes)
        let rowBeforeTimeDrag = firstChannel.frame
        drag(from: CGVector(dx: 0.90, dy: 0.55), to: CGVector(dx: 0.42, dy: 0.55))
        XCTAssertNotEqual(visibleTimes(), initialTimes)
        XCTAssertEqual(firstChannel.frame.minX, rowBeforeTimeDrag.minX, accuracy: 1)
        XCTAssertEqual(firstChannel.frame.minY, rowBeforeTimeDrag.minY, accuracy: 1)
        firstChannel.tap()
        XCTAssertTrue(app.buttons["details.player"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testHardwareKeyboardChannelNavigation() {
        let app = XCUIApplication()
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launch()
        let picker = app.buttons["channels.category"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        picker.tap()
        app.buttons["General"].tap()
        let first = app.buttons["channel.channel:bbconelondon.uk"]
        let second = app.buttons["channel.channel:bbctwo.uk"]
        XCTAssertTrue(second.waitForExistence(timeout: 8))
        second.tap()
        let preview = app.staticTexts["preview.channel"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, second.label)
        app.typeKey(XCUIKeyboardKey.leftArrow.rawValue, modifierFlags: [])
        XCTAssertEqual(preview.label, first.label)
        capture("channels-keyboard-focus")
        let back = app.buttons["player.back"]
        #if targetEnvironment(simulator)
        // XCUI Return injection can be dropped before it reaches the simulator app.
        // Keep the mixed-input assertion runnable while tracking physical Return separately.
        app.typeKey(XCUIKeyboardKey.return.rawValue, modifierFlags: [])
        if !back.waitForExistence(timeout: 2) {
            app.typeKey(" ", modifierFlags: [])
        }
        #else
        app.typeKey(XCUIKeyboardKey.return.rawValue, modifierFlags: [])
        #endif
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertEqual(preview.label, first.label)
        second.tap()
        XCTAssertEqual(preview.label, second.label)
        app.buttons["nav.guide"].tap()
        XCTAssertTrue(app.buttons["Now"].waitForExistence(timeout: 5))
        app.typeKey(XCUIKeyboardKey.downArrow.rawValue, modifierFlags: [])
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        XCTAssertTrue(app.buttons["details.player"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testCompactNowNextHardwareNavigation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launch()
        let guide = app.buttons["nav.guide"]
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
        guide.tap()
        let mode = app.buttons["guide.mode"]
        try XCTSkipUnless(mode.waitForExistence(timeout: 3), "Requires a compact iPhone layout")
        if mode.label == "Now/Next" { mode.tap() }
        XCTAssertEqual(mode.label, "Timeline")
        app.typeKey(XCUIKeyboardKey.downArrow.rawValue, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        XCTAssertTrue(app.buttons["details.player"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["BBC Two HD"].firstMatch.exists)
        capture("now-next-keyboard-details")
    }

    @MainActor
    func testLiveSavedSourceSecondTap() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FREQUENCY_LIVE_SMOKE"] == "1",
                          "Opt in on the simulator that has the owner's saved provider.")
        let app = XCUIApplication()
        app.launchArguments = ["--channels"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Provider channels"].waitForExistence(timeout: 15))
        let channel = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "channel.xc:")).firstMatch
        XCTAssertTrue(channel.waitForExistence(timeout: 8))
        channel.tap()
        XCTAssertTrue(app.staticTexts["preview.channel"].waitForExistence(timeout: 5))
        channel.tap()
        XCTAssertTrue(app.buttons["player.back"].waitForExistence(timeout: 8))
    }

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
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture"]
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
        let entertainment = app.buttons["xc.category.check.200"]
        XCTAssertEqual(entertainment.value as? String, "Disabled")
        entertainment.tap()
        XCTAssertEqual(entertainment.value as? String, "Enabled")
        XCTAssertEqual(category.value as? String, "Collapsed")
        category.tap()
        let firstStream = app.buttons["xc.stream.910"]
        let secondStream = app.buttons["xc.stream.911"]
        XCTAssertTrue(firstStream.waitForExistence(timeout: 8))
        XCTAssertEqual(firstStream.value as? String, "Enabled")
        firstStream.tap()
        XCTAssertEqual(firstStream.value as? String, "Disabled")
        XCTAssertEqual(secondStream.value as? String, "Enabled")
        XCTAssertEqual(entertainment.value as? String, "Partly enabled")
        XCTAssertTrue(app.buttons["xc.category.100"].exists)
        capture("xc-channel-checklist")
        firstStream.tap()
        XCTAssertEqual(entertainment.value as? String, "Enabled")
        category.tap()
        let enabledOnly = app.buttons["Enabled only"]
        enabledOnly.tap()
        XCTAssertFalse(app.buttons["xc.category.100"].exists)
        enabledOnly.tap()
        app.buttons["xc.category.100"].tap()
        let sports = app.buttons["xc.stream.912"]
        XCTAssertTrue(sports.waitForExistence(timeout: 8))
        sports.tap()
        XCTAssertEqual(sports.value as? String, "Enabled")
        XCTAssertFalse(firstStream.exists)
        app.buttons["xc.lineup.save"].tap()
        XCTAssertTrue(app.staticTexts["Provider channels"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["channel.xc:912"].exists)
        app.buttons["channels.reorder"].tap()
        let first = app.buttons["channel.xc:910"]
        let second = app.buttons["channel.xc:911"]
        XCTAssertTrue(app.buttons["channels.reorder.done"].waitForExistence(timeout: 4))
        dragChannel(first, after: second)
        app.buttons["channels.reorder.done"].tap()
        XCTAssertLessThan(app.buttons["channel.xc:911"].frame.minX, app.buttons["channel.xc:910"].frame.minX)
        let filter = app.buttons["channels.category"]
        XCTAssertTrue(filter.exists)
        filter.tap()
        app.buttons["Sports"].tap()
        XCTAssertTrue(app.buttons["channel.xc:912"].exists)
        XCTAssertFalse(app.buttons["channel.xc:910"].exists)
        filter.tap()
        app.buttons["All categories"].tap()
        let channel = app.buttons["channel.xc:910"]
        XCTAssertTrue(channel.exists)
        channel.tap()
        XCTAssertTrue(app.staticTexts["XC Evening News & Weather"].waitForExistence(timeout: 5))
        capture("xc-provider-and-guide")
        app.buttons["channel.xc:911"].tap()
        XCTAssertTrue(app.staticTexts["XC Now and Next"].waitForExistence(timeout: 6))

        app.terminate()
        app.launchArguments = ["--channels", "--xc-fixture"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Provider channels"].waitForExistence(timeout: 8))
        XCTAssertLessThan(app.buttons["channel.xc:911"].frame.minX, app.buttons["channel.xc:910"].frame.minX)
        channel.tap()
        channel.tap()
        let toggle = app.buttons["player.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.label, "Pause")
        toggle.tap()
        XCTAssertEqual(toggle.label, "Play")
        let forward = app.buttons["player.forward"]
        let rewind = app.buttons["player.rewind"]
        XCTAssertTrue(forward.waitForExistence(timeout: 5))
        XCTAssertTrue(forward.isEnabled)
        forward.tap()
        let enabled = NSPredicate(format: "enabled == true")
        await fulfillment(of: [expectation(for: enabled, evaluatedWith: rewind)], timeout: 6)
        XCTAssertEqual(toggle.label, "Play")
        capture("full-screen-transport")
        rewind.tap()
        toggle.tap()
        XCTAssertEqual(toggle.label, "Pause")
        XCTAssertFalse(app.buttons["player.live"].exists)
        app.buttons["player.back"].tap()
        XCTAssertFalse(toggle.exists)

        let liveChannel = app.buttons["channel.xc:911"]
        liveChannel.tap()
        liveChannel.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()
        XCTAssertEqual(toggle.label, "Play")
        // A live HLS playlist may need a refresh (one 10-second segment)
        // before the simulator publishes its first seekable range.
        XCTAssertTrue(rewind.waitForExistence(timeout: 18))
        await fulfillment(of: [expectation(for: enabled, evaluatedWith: rewind)], timeout: 6)
        rewind.tap()
        let live = app.buttons["player.live"]
        XCTAssertTrue(live.waitForExistence(timeout: 6))
        capture("full-screen-live")
        live.tap()
        XCTAssertTrue(live.waitForNonExistence(timeout: 6))
        XCTAssertEqual(toggle.label, "Pause")
        app.buttons["player.back"].tap()

        XCTAssertTrue(app.staticTexts["preview.channel"].waitForExistence(timeout: 5))
        app.buttons["nav.source"].tap()
        XCTAssertTrue(agent.waitForExistence(timeout: 5))
        XCTAssertEqual(agent.value as? String, "Frequency Fixture Client/1.0")
        app.buttons["xc.categories"].tap()
        XCTAssertTrue(approval.waitForExistence(timeout: 5))
        approval.tap()
        XCTAssertTrue(entertainment.waitForExistence(timeout: 8))
        XCTAssertEqual(entertainment.value as? String, "Enabled")
        XCTAssertEqual(app.buttons["xc.category.check.100"].value as? String, "Partly enabled")
        app.buttons["xc.category.100"].tap()
        XCTAssertTrue(sports.waitForExistence(timeout: 8))
        XCTAssertEqual(sports.value as? String, "Enabled")
        app.buttons["Back to sign-in"].tap()
        app.buttons["xc.useUK"].tap()
        XCTAssertTrue(app.staticTexts["UK channels"].waitForExistence(timeout: 8))
    }
    #endif

    #if os(tvOS)
    @MainActor
    func testRemoteChannelReorder() {
        let app = XCUIApplication()
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture"]
        app.launch()
        let remote = XCUIRemote.shared
        let first = app.buttons["channel.channel:bbconelondon.uk"]
        let second = app.buttons["channel.channel:bbctwo.uk"]
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        let left = first.frame.minX < second.frame.minX ? first : second
        let right = first.frame.minX < second.frame.minX ? second : first
        for _ in 0..<4 where !left.hasFocus && !right.hasFocus { remote.press(.down) }
        if right.hasFocus { remote.press(.left) }
        XCTAssertTrue(left.hasFocus)
        remote.press(.select, forDuration: 1.0)
        remote.press(.select)
        let done = app.buttons["channels.reorder.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        if !left.hasFocus { remote.press(.down) }
        XCTAssertTrue(left.hasFocus)
        remote.press(.select)
        XCTAssertEqual(left.value as? String, "Picked up")
        remote.press(.right)
        XCTAssertGreaterThan(left.frame.minX, right.frame.minX)
        XCTAssertTrue(left.hasFocus)
        remote.press(.select)
        XCTAssertNotEqual(left.value as? String, "Picked up")
        for _ in 0..<3 where !done.hasFocus { remote.press(.up) }
        if !done.hasFocus { remote.press(.right) }
        XCTAssertTrue(done.hasFocus)
        remote.press(.select)
        XCTAssertTrue(app.buttons["channels.reorder"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(left.waitForExistence(timeout: 8))
        XCTAssertGreaterThan(left.frame.minX, right.frame.minX)
    }
    #endif

    #if !os(tvOS)
    @MainActor
    func testGuideChannelColumnKeepsArrowFocus() throws {
        #if os(iOS)
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Requires the wide Guide sidebar")
        XCUIDevice.shared.orientation = .landscapeLeft
        #endif
        let app = XCUIApplication()
        app.launchArguments = ["--guide", "--offline-review", "--xc-fixture", "--reset-home-fixture"]
        app.launch()
        let second = app.buttons["guide.channel.channel:bbctwo.uk"]
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        second.clickOrTap()
        let title = app.staticTexts["details.channel"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "BBC Two HD")
        #if os(iOS)
        app.typeKey(XCUIKeyboardKey.return.rawValue, modifierFlags: [])
        let back = app.buttons["player.back"]
        #if targetEnvironment(simulator)
        // Simulator Return injection can be dropped. Space also activates the rail.
        if !back.waitForExistence(timeout: 2) { app.typeKey(" ", modifierFlags: []) }
        #endif
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        #if targetEnvironment(simulator)
        // Exercise the same full-screen dismissal when XCUI drops Escape.
        back.tap()
        #else
        app.typeKey(XCUIKeyboardKey.escape.rawValue, modifierFlags: [])
        #endif
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
        #endif
        app.typeKey(XCUIKeyboardKey.downArrow.rawValue, modifierFlags: [])
        XCTAssertTrue(title.wait(for: \.label, toEqual: "Channel 4", timeout: 3))
        capture("guide-channel-keyboard")
        app.typeKey(XCUIKeyboardKey.upArrow.rawValue, modifierFlags: [])
        XCTAssertTrue(title.wait(for: \.label, toEqual: "BBC Two HD", timeout: 3))
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        XCTAssertTrue(app.buttons["details.close"].waitForNonExistence(timeout: 3))
        app.typeKey(" ", modifierFlags: [])
        XCTAssertTrue(title.waitForExistence(timeout: 3))
        XCTAssertEqual(title.label, "BBC Two HD")
    }
    #endif

    #if os(macOS)
    @MainActor
    func testGuidePreviewKeyboardActionsStayOnFocusedControl() {
        let app = XCUIApplication()
        app.launchArguments = ["--guide", "--offline-review", "--xc-fixture", "--reset-home-fixture", "--reset-preview-audio-fixture"]
        app.launch()
        let row = app.buttons["guide.channel.channel:bbctwo.uk"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.click()
        let speaker = app.buttons["details.previewAudio"]
        XCTAssertTrue(speaker.waitForExistence(timeout: 5))

        // Enter programme details from the same channel, then move to the
        // speaker, the pop-out button, and back without activating the player.
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        XCTAssertTrue(speaker.waitForNonExistence(timeout: 3))
        app.typeKey(" ", modifierFlags: [])
        XCTAssertTrue(speaker.waitForExistence(timeout: 5))
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        XCTAssertEqual(speaker.value as? String, "Off")
        XCTAssertFalse(app.buttons["player.back"].exists)
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        app.typeKey(XCUIKeyboardKey.leftArrow.rawValue, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        XCTAssertEqual(speaker.value as? String, "On")
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        let window = app.windows.matching(NSPredicate(format: "title BEGINSWITH %@", "Frequency Preview —")).firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        XCTAssertEqual(window.title, "Frequency Preview — BBC Two HD")
        XCTAssertFalse(app.buttons["player.back"].exists)
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(window.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testPreviewPopOutKeepsChannelAndReturnsToOrigin() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture", "--reset-home-fixture", "--reset-preview-audio-fixture"]
        app.launch()
        let picker = app.buttons["channels.category"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        picker.click()
        app.buttons["General"].click()
        let first = app.buttons["channel.channel:bbconelondon.uk"]
        let second = app.buttons["channel.channel:bbctwo.uk"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.click()
        let pop = app.buttons["preview.popOut"]
        XCTAssertTrue(pop.waitForExistence(timeout: 5))
        let preview = app.staticTexts["preview.channel"]
        XCTAssertEqual(preview.label, "BBC One")
        pop.click()
        let window = app.windows.matching(NSPredicate(format: "title BEGINSWITH %@", "Frequency Preview —")).firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        XCTAssertEqual(window.title, "Frequency Preview — BBC One")
        capture("mac-pop-out")
        XCTAssertEqual(pop.label, "Show preview window")
        second.click()
        XCTAssertEqual(preview.label, "BBC Two HD")
        XCTAssertEqual(window.title, "Frequency Preview — BBC One")
        pop.click()
        XCTAssertEqual(app.windows.matching(NSPredicate(format: "title BEGINSWITH %@", "Frequency Preview —")).count, 1)
        app.typeKey(XCUIKeyboardKey.escape.rawValue, modifierFlags: [])
        XCTAssertTrue(window.waitForNonExistence(timeout: 5))
        XCTAssertEqual(preview.label, "BBC One")
        XCTAssertEqual(pop.label, "Pop out preview")
        pop.click()
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(window.waitForNonExistence(timeout: 5))
        XCTAssertTrue(preview.exists)
        pop.click()
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        app.buttons["preview.watch"].click()
        XCTAssertTrue(app.buttons["player.back"].waitForExistence(timeout: 5))
        XCTAssertTrue(window.waitForNonExistence(timeout: 5))
    }
    #endif

    @MainActor
    func testChannelPreviewAndFullScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture", "--reset-home-fixture", "--reset-preview-audio-fixture"]
        app.launch()
        let first = app.buttons["channel.channel:bbconelondon.uk"]
        let second = app.buttons["channel.channel:bbctwo.uk"]
        let preview = app.staticTexts["preview.channel"]
        let back = app.buttons["player.back"]
        #if os(tvOS)
        let remote = XCUIRemote.shared
        XCTAssertTrue(app.buttons["channels.category"].waitForExistence(timeout: 10))
        for _ in 0..<6 where !preview.exists { remote.press(.down) }
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        let initialChannel = preview.label
        remote.press(.right)
        XCTAssertNotEqual(preview.label, initialChannel)
        let watchedChannel = preview.label
        XCTAssertFalse(back.exists)
        capture("apple-tv-channel-sidebar")
        remote.press(.select)
        #else
        let picker = app.buttons["channels.category"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        picker.clickOrTap()
        app.buttons["General"].clickOrTap()
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        first.clickOrTap()
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "BBC One")
        let open = app.buttons["preview.watch"]
        XCTAssertTrue(open.exists)
        XCTAssertEqual(open.label, "Open full screen")
        XCTAssertGreaterThan(open.frame.midX, app.frame.midX)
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
        XCTAssertFalse(app.buttons["player.toggle"].exists)
        XCTAssertFalse(app.buttons["player.forward"].exists)
        XCTAssertFalse(app.buttons["player.rewind"].exists)
        capture("full-screen-channel")
        #if os(tvOS)
        remote.press(.menu)
        #else
        back.clickOrTap()
        #endif
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, watchedChannel)
        #if os(tvOS)
        let audio = app.buttons["preview.audio"]
        let open = app.buttons["preview.watch"]
        XCTAssertEqual(audio.value as? String, "On")
        for _ in 0..<6 where !audio.hasFocus && !open.hasFocus { remote.press(.right) }
        if open.hasFocus { remote.press(.left) }
        XCTAssertTrue(audio.hasFocus)
        remote.press(.select)
        XCTAssertEqual(audio.value as? String, "Off")
        XCTAssertFalse(back.exists)
        capture("apple-tv-preview-audio-off")
        #else
        app.buttons["preview.watch"].clickOrTap()
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        #endif
    }

    @MainActor
    func testUKGuideRoundTrip() {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        #endif
        let app = XCUIApplication()
        app.launchArguments = ["--channels", "--offline-review", "--xc-fixture", "--reset-home-fixture"]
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
        let categories = app.buttons["guide.category"]
        remote.press(.up)
        // tvOS can expose the focus ring on the native menu's child control.
        let focused = NSPredicate(format: "hasFocus == true")
        XCTAssertTrue(categories.waitForExistence(timeout: 5))
        XCTAssertTrue(categories.hasFocus ||
                      categories.descendants(matching: .any).matching(focused).firstMatch.waitForExistence(timeout: 4))
        remote.press(.down)
        XCTAssertTrue(timeline.wait(for: \.hasFocus, toEqual: true, timeout: 5))
        let firstChannel = timeline.label
        remote.press(.down)
        XCTAssertNotEqual(timeline.label, firstChannel)
        remote.press(.right)
        capture("guide-remote")
        remote.press(.select)
        #else
        guide.clickOrTap()
        XCTAssertTrue(app.buttons["Now"].waitForExistence(timeout: 5))
        let programmes = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "programme."))
        XCTAssertTrue(programmes.firstMatch.waitForExistence(timeout: 8))
        let programme = app.buttons[programmes.firstMatch.identifier]
        capture("guide")
        #if os(iOS)
        let timeline = app.scrollViews["guide.timeline"]
        if timeline.exists {
            timeline.swipeLeft()
            timeline.swipeUp()
            capture("scrolled")
            for _ in 0..<4 where !programme.exists { timeline.swipeDown() }
            app.buttons["Now"].tap()
            // Wait for Now to finish restoring this cell, not just any listing
            // that happens to be materialized mid-animation.
            XCTAssertTrue(programme.waitForExistence(timeout: 6))
        }
        // Tap the visible cell without asking XCTest to auto-scroll two nested scrollers.
        let cell = programme.frame.intersection(timeline.frame)
        XCTAssertFalse(cell.isEmpty)
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: cell.midX - app.frame.minX, dy: cell.midY - app.frame.minY)).tap()
        #else
        programme.clickOrTap()
        #endif
        #endif

        let player = app.buttons["details.player"]
        XCTAssertTrue(player.waitForExistence(timeout: 8))
        capture("details")
        #if os(tvOS)
        if !player.hasFocus { remote.press(.down) }
        let audio = app.buttons["details.previewAudio"]
        let previousAudio = audio.value as? String
        XCTAssertNotNil(previousAudio)
        remote.press(.right)
        XCTAssertTrue(audio.hasFocus)
        remote.press(.select)
        XCTAssertEqual(audio.value as? String, previousAudio == "On" ? "Off" : "On")
        remote.press(.left)
        XCTAssertTrue(player.hasFocus)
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
