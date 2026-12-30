import AppKit
import AVFoundation

@main
struct IPTVProbe {
    @MainActor static func main() async throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let port = ProcessInfo.processInfo.environment["FREQUENCY_XC_FIXTURE_PORT"] ?? "44187"
        let account = try XCAccount(portal: "http://127.0.0.1:\(port)/agent", username: "demo", password: "demo-pass",
                                    userAgent: "Frequency Fixture Client/1.0")
        let client = XCClient(account: account)
        let store = try GuideStore.provider(for: account)
        try await store.installProvider(channels: client.channels(), guide: nil)
        let catalogue = try await store.catalogue()
        let playback = ChannelPlayback()
        defer { playback.stop() }
        let live = catalogue.channels[1]
        playback.tune(catalogue.channels[0], store: store, preview: true)
        playback.tune(live, store: store, preview: true)
        for _ in 0..<260 {
            if playback.state == .available { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        guard let session = playback.session, session.hasPicture, playback.state == .available,
              playback.channelID == live.id, session.engine.isMuted else { throw XCError.invalidResponse }
        let diagnostics = session.diagnostics
        let preview = NSView(), full = NSView()
        session.attach(preview)
        session.attach(full)
        precondition(session.engine.view?.superview === full)
        session.detach(full)
        precondition(session.engine.view?.superview === preview)
        playback.tune(live, store: store, preview: false)
        precondition(session === playback.session && !session.engine.isMuted)
        playback.togglePlayback()
        precondition(!session.engine.isPlaying)
        playback.togglePlayback()
        precondition(session.engine.isPlaying)
        for _ in 0..<30 where playback.seekWindow == nil { try await Task.sleep(for: .milliseconds(100)) }
        playback.togglePlayback()
        precondition(session.restartPoint(behind: 10).0 == -2)
        playback.skip(seconds: -10)
        for _ in 0..<150 where playback.state == .connecting { try await Task.sleep(for: .milliseconds(100)) }
        for _ in 0..<30 where playback.seekWindow == nil { try await Task.sleep(for: .milliseconds(100)) }
        precondition(playback.action == .play && playback.seekWindow?.canGoLive == true)
        playback.goLive()
        for _ in 0..<150 where playback.state == .connecting { try await Task.sleep(for: .milliseconds(100)) }
        precondition(playback.action == .pause && playback.session?.hasPicture == true)
        print("KSPlayer live preview, rehosting, audio, pause/resume, rewind and Go Live passed. \(diagnostics)")
        playback.stop()
        precondition(playback.session == nil && playback.state == .idle)

        let episode = Channel(ordinal: 0, id: "episode:21", title: "Mountains", category: "Series", hasGuide: false)
        let url = account.portal.appendingPathComponent("series/demo/demo-pass/21.ts")
        playback.playTitle(episode, stream: ChannelStream(url: url, userAgent: account.effectiveUserAgent), resume: 0)
        for _ in 0..<250 where !playback.ended { try await Task.sleep(for: .milliseconds(100)) }
        precondition(playback.ended && playback.action == .replay, "Fixture must play to completion")
        playback.skip(seconds: -10)
        precondition(!playback.ended && playback.action == .play, "Rewind must clear completion")
        for _ in 0..<50 where playback.progress == nil { try await Task.sleep(for: .milliseconds(100)) }
        playback.togglePlayback()
        try await Task.sleep(for: .seconds(1))
        guard let clock = playback.progress else { throw XCError.invalidResponse }
        precondition(!playback.ended && clock.position > 0 && clock.position < clock.duration * 0.95)
        print("On Demand finished, rewound and resumed with incomplete progress.")
    }
}
