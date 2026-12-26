import AVFoundation
import Foundation

@main
struct XCProbe {
    @MainActor static func main() async throws {
        let portal = "http://127.0.0.1:44187"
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
        let shared = try lineup.encoded()
        precondition(!String(decoding: shared, as: UTF8.self).contains(account.password))
        let imported = try XCLineup.decode(shared)
        let ordered = try await imported.resolve(with: account)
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
        try await checkPlayback(first, store: store)
        print("The configured User-Agent passed portal, manifest and segment checks. Playback advanced and promoted in place.")
    }

    @MainActor
    static func checkPlayback(_ first: Channel, store: GuideStore) async throws {
        let playback = ChannelPlayback()
        playback.tune(first, store: store, preview: true)
        for _ in 0..<45 {
            if playback.state == .available && playback.player.currentTime().seconds > 0.5 { break }
            try await Task.sleep(for: .milliseconds(200))
        }
        let initial = try unwrap(playback.player.currentItem)
        precondition(playback.player.currentTime().seconds > 0.5, "XC HLS fixture did not play")
        playback.tune(first, store: store, preview: false)
        precondition(playback.player.currentItem === initial && !playback.player.isMuted)
        playback.stop()
    }

    static func unwrap<T>(_ value: T?) throws -> T {
        guard let value else { throw XCError.invalidResponse }
        return value
    }
}
