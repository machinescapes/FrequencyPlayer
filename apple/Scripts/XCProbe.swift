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

        let account = try XCAccount(portal: portal, username: "demo", password: "demo-pass")
        let provider = XCClient(account: account)
        let channels = try await provider.channels()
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
        print("Played the credentialed HTTP HLS fixture and promoted it to full screen in place.")
    }

    static func unwrap<T>(_ value: T?) throws -> T {
        guard let value else { throw XCError.invalidResponse }
        return value
    }
}
