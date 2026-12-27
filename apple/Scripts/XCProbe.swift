import AVFoundation
import Foundation

@main
struct XCProbe {
    @MainActor static func main() async throws {
        let port = ProcessInfo.processInfo.environment["FREQUENCY_XC_FIXTURE_PORT"] ?? "44187"
        let portal = "http://127.0.0.1:\(port)"
        let rejected = try XCAccount(portal: portal, username: "demo", password: "wrong")
        do {
            _ = try await XCClient(account: rejected).channels()
            fatalError("An invalid sign-in was accepted")
        } catch XCError.rejected {
            print("Invalid credentials rejected.")
        }

        let escaped = try XCAccount(portal: portal + "/iptv/player_api.php", username: "user+name", password: "/+&#")
        let escapedURL = try unwrap(escaped.endpoint("player_api.php"))
        precondition(escapedURL.absoluteString.contains("username=user%2Bname&password=%2F%2B%26%23"))
        precondition(escaped.streamURLs(id: 1).first?.absoluteString.contains("/iptv/live/user%2Bname/%2F%2B%26%23/1.m3u8") == true)
        precondition(!SamePortalRedirects(origin: escaped.portal).allows(URL(string: "https://example.org")!))

        let oldAccount = try JSONDecoder().decode(
            XCAccount.self, from: Data(#"{"portal":"http://127.0.0.1:44187","username":"demo","password":"demo-pass"}"#.utf8))
        precondition(oldAccount.userAgent == nil && oldAccount.effectiveUserAgent == "Frequency/1.0")
        do {
            _ = try XCAccount(portal: portal, username: "demo", password: "demo-pass", userAgent: "Demo\nInvalid")
            fatalError("A multiline User-Agent was accepted")
        } catch XCError.invalidUserAgent {}

        func client(_ path: String, userAgent: String? = nil) throws -> XCClient {
            try XCClient(account: XCAccount(portal: portal + path, username: "demo", password: "demo-pass",
                                            userAgent: userAgent))
        }
        let standard = try await client("").channels()
        let wrapped = try await client("/action-only").channels()
        precondition(standard.map(\.id) == wrapped.map(\.id))
        do {
            _ = try await client("/agent").channels()
            fatalError("The fixture accepted the wrong User-Agent")
        } catch XCError.http(.signIn, 403) {}
        do {
            _ = try await client("/web").channels()
            fatalError("A web page was accepted as a channel list")
        } catch XCError.response(.channels, .webPage) {}
        do {
            _ = try await client("/playlist").channels()
            fatalError("An M3U playlist was accepted as XC")
        } catch XCError.response(.signIn, .playlist) {}
        do {
            _ = try await client("/invalid-streams").channels()
            fatalError("A JSON response with no channel list was accepted")
        } catch XCError.response(.channels, .unexpectedData) {}
        do {
            _ = try await client("/redirect").channels()
            fatalError("A redirect to a different address was followed")
        } catch XCError.redirect(.signIn) {}

        let large = try client("/large")
        try await large.authenticate()
        let categories = try await large.categories()
        precondition(categories.map(\.id) == ["200", "100"])
        let groupedAccount = large.account.selectingCategory(categories[0].id)
        let restricted = try await XCClient(account: groupedAccount).channels()
        precondition(restricted.map(\.id) == [910])
        let decoded = try JSONDecoder().decode(XCAccount.self, from: JSONEncoder().encode(groupedAccount))
        precondition(decoded.categoryID == "200" && decoded.cacheKey != large.account.cacheKey)
        do {
            _ = try await large.channels()
            fatalError("An oversized full lineup was imported")
        } catch XCError.selectCategory(let available) {
            precondition(available == categories)
        }
        print("Loaded categories before the large lineup, imported only the UK group, and retained the category selection.")

        let account = try XCAccount(portal: portal + "/agent", username: "demo", password: "demo-pass",
                                    userAgent: "Frequency Fixture Client/1.0")
        let provider = XCClient(account: account)
        let channels = try await provider.channels()
        var lineup = XCLineup(account: account)
        lineup.setGroup(.init(id: "200", name: "UK | Entertainment", included: [911]))
        lineup.setGroup(.init(id: "100", name: "Sports", included: nil))
        lineup.order = [912, 911]
        var updated = lineup
        let changed = try XCAccount(portal: account.portal.absoluteString, username: account.username,
                                    password: account.password, userAgent: "Frequency Updated Fixture/2.0")
        updated.updateAccountMetadata(from: changed)
        let edited = try XCLineup.decode(updated.encoded())
        precondition(edited.userAgent == changed.userAgent && edited.groups == lineup.groups && edited.order == lineup.order)
        let cleared = try XCAccount(portal: account.portal.absoluteString, username: account.username, password: account.password)
        updated.updateAccountMetadata(from: cleared)
        let reset = try XCLineup.decode(updated.encoded())
        precondition(reset.userAgent == nil && reset.groups == lineup.groups && reset.order == lineup.order)
        print("Saved and exported edited and cleared User-Agent values without changing the lineup.")
        let shared = try lineup.encoded()
        precondition(!String(decoding: shared, as: UTF8.self).contains(account.password))
        let imported = try XCLineup.decode(shared)
        // Reopen setup with an old header, then import the correct one. Resolve uses the
        // session account, so the fixture will reject a stale header at the HTTP boundary.
        let active = try imported.applyingAccountMetadata(to: changed)
        precondition(active.password == changed.password && active.userAgent == imported.userAgent)
        var importedDraft = imported
        importedDraft.updateAccountMetadata(from: active)
        precondition(importedDraft == imported)
        let ordered = try await importedDraft.resolve(with: active)
        precondition(ordered.map(\.id) == [912, 911] && ordered.map(\.category) == ["Sports", "UK | Entertainment"])
        var recovered = XCLineup(account: account)
        recovered.restoreSelection(from: ordered.enumerated().map { index, channel in
            Channel(ordinal: index, id: "xc:\(channel.id)", title: channel.name, category: channel.category, hasGuide: false)
        }, categories: try await provider.categories(), legacyCategoryID: nil)
        precondition(recovered.order == imported.order && recovered.groups.map(\.included) == [[912], [911]])
        let icon = try unwrap(channels.first?.logoURL)
        let artwork = await ChannelArtwork.shared.load(icon)
        precondition(artwork != nil)
        print("Round-tripped a password-free lineup containing one selected channel and one ordered whole group.")
        let unusedGuide = try await provider.downloadGuide(for: channels.filter { $0.guideID == nil })
        precondition(unusedGuide == nil)
        let guide = try await provider.downloadGuide()
        defer { try? FileManager.default.removeItem(at: guide) }
        let store = try GuideStore.provider(for: account)
        try await store.installProvider(channels: channels, guide: guide)
        let catalogue = try await store.catalogue()
        precondition(catalogue.channels.map(\.title) == ["XC Fixture One", "XC Fixture Two"])
        let now = Int64(Date.now.timeIntervalSince1970)
        let first = catalogue.channels[0]
        let listings = try await store.previewListings(for: first, now: now)
        precondition(listings.first?.title == "XC Evening News & Weather")
        let short = try await store.previewListings(for: catalogue.channels[1], now: now)
        precondition(short.first?.title == "XC Now and Next")
        precondition(short.first?.summary == "First paragraph.\n\nSecond paragraph.\tMore detail.")
        try await store.installProvider(channels: channels, guide: nil)
        let retained = try await store.previewListings(for: first, now: now)
        precondition(retained.first?.title == "XC Evening News & Weather")
        print("Authenticated, imported XMLTV, fetched Now/Next, and kept the guide after an unavailable refresh.")

        let builtIn = try client("/frequency")
        let defaults = try await builtIn.channels()
        let defaultGuide = try await builtIn.downloadGuide()
        defer { try? FileManager.default.removeItem(at: defaultGuide) }
        let defaultStore = try GuideStore.provider(for: builtIn.account)
        try await defaultStore.installProvider(channels: defaults, guide: defaultGuide)
        let defaultCatalogue = try await defaultStore.catalogue()
        let defaultChannel = try unwrap(defaultCatalogue.channels.first)
        try await checkPlayback(defaultChannel, store: defaultStore)
        print("Frequency/1.0 passed portal, XMLTV, HLS manifest and segment checks with advancing playback.")
        try await checkPlayback(first, store: store, longRecording: true)
        try await checkPreviewRetune(first, next: catalogue.channels[1], store: store)
        try await checkPlayback(catalogue.channels[1], store: store, live: true)
        print("The configured User-Agent passed portal, manifest and segment checks. Playback advanced and promoted in place.")
    }

    @MainActor
    static func advancingItem(_ playback: ChannelPlayback) async throws -> AVPlayerItem {
        for _ in 0..<45 {
            if playback.state == .available && playback.player.currentTime().seconds > 0.5 { break }
            try await Task.sleep(for: .milliseconds(200))
        }
        precondition(playback.player.currentTime().seconds > 0.5, "XC HLS fixture did not play")
        return try unwrap(playback.player.currentItem)
    }

    @MainActor
    static func checkPreviewRetune(_ first: Channel, next: Channel, store: GuideStore) async throws {
        let playback = ChannelPlayback()
        defer { playback.stop() }
        playback.tune(first, store: store, preview: true, previewAudioEnabled: true)
        let initial = try await advancingItem(playback)
        precondition(!playback.player.isMuted)
        playback.setPreviewAudioEnabled(false)
        playback.tune(next, store: store, preview: true, previewAudioEnabled: false)
        let retuned = try await advancingItem(playback)
        precondition(playback.player.isMuted && retuned !== initial)
        print("Moving to another channel auto-played its preview and kept the audio muted.")
    }

    @MainActor
    static func checkPlayback(_ first: Channel, store: GuideStore, longRecording: Bool = false, live: Bool = false) async throws {
        let playback = ChannelPlayback()
        defer { playback.stop() }
        playback.tune(first, store: store, preview: true, previewAudioEnabled: true)
        let initial = try await advancingItem(playback)
        precondition(!playback.player.isMuted)
        playback.setPreviewAudioEnabled(false)
        precondition(playback.player.isMuted && playback.player.currentItem === initial)
        playback.setPreviewAudioEnabled(true)
        precondition(!playback.player.isMuted && playback.player.currentItem === initial)
        playback.setPreviewAudioEnabled(false)
        playback.tune(first, store: store, preview: false)
        precondition(playback.player.currentItem === initial && !playback.player.isMuted)
        precondition(playback.action == .pause)
        playback.togglePlayback()
        for _ in 0..<20 where playback.action != .play {
            try await Task.sleep(for: .milliseconds(50))
        }
        let paused = playback.player.currentTime().seconds
        try await Task.sleep(for: .milliseconds(300))
        precondition(playback.action == .play && abs(playback.player.currentTime().seconds - paused) < 0.1)
        if live {
            let window = try unwrap(playback.seekWindow)
            precondition(window.live && window.canGoBack)
            playback.skip(seconds: -10)
            for _ in 0..<40 where playback.seekWindow?.canGoLive != true {
                try await Task.sleep(for: .milliseconds(100))
            }
            precondition(playback.seekWindow?.canGoLive == true)
            playback.goLive()
            for _ in 0..<60 where playback.seekWindow?.canGoLive != false || playback.action != .pause {
                try await Task.sleep(for: .milliseconds(100))
            }
            precondition(playback.seekWindow?.canGoLive == false && playback.action == .pause)
            print("Live playlist returned to the live edge and resumed.")
            return
        }
        if longRecording {
            let recording = try unwrap(playback.seekWindow)
            precondition(!recording.live && recording.end - recording.start > 20)
            playback.skip(seconds: 10)
            for _ in 0..<40 where abs(playback.player.currentTime().seconds - paused - 10) > 0.3 {
                try await Task.sleep(for: .milliseconds(100))
            }
            precondition(abs(playback.player.currentTime().seconds - paused - 10) < 0.3)
            playback.skip(seconds: -10)
            for _ in 0..<40 where abs(playback.player.currentTime().seconds - paused) > 0.3 {
                try await Task.sleep(for: .milliseconds(100))
            }
            precondition(abs(playback.player.currentTime().seconds - paused) < 0.3 && playback.action == .play)
            print("Ten-second seeks in both directions preserved the paused position.")
        }
        playback.togglePlayback()
        for _ in 0..<30 where playback.player.currentTime().seconds <= paused + 0.2 {
            try await Task.sleep(for: .milliseconds(100))
        }
        precondition(playback.player.currentTime().seconds > paused + 0.2)
    }

    static func unwrap<T>(_ value: T?) throws -> T {
        guard let value else { throw XCError.invalidResponse }
        return value
    }
}
