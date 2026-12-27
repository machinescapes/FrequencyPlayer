import AppKit
import AVFoundation

@main
struct PopOutProbe {
    @MainActor static func main() async throws {
        let port = ProcessInfo.processInfo.environment["FREQUENCY_XC_FIXTURE_PORT"] ?? "44187"
        let account = try XCAccount(portal: "http://127.0.0.1:\(port)/agent", username: "demo", password: "demo-pass",
                                    userAgent: "Frequency Fixture Client/1.0")
        let client = XCClient(account: account)
        let store = try GuideStore.provider(for: account)
        try await store.installProvider(channels: client.channels(), guide: nil)
        let catalogue = try await store.catalogue()
        let channel = catalogue.channels[1]
        let playback = ChannelPlayback()
        playback.tune(channel, store: store, preview: true, previewAudioEnabled: false)
        defer { playback.stop() }
        try await waitUntil { playback.state == .available && playback.player.currentTime().seconds > 0.5 }
        guard let item = playback.player.currentItem else { throw Failure() }
        precondition(playback.player.isMuted)

        NSApplication.shared.setActivationPolicy(.accessory)
        let windowID = NSUserInterfaceItemIdentifier("frequency.previewWindow")
        let popOut = PreviewPopOut()
        var returned = 0
        for visit in 1...2 {
            let position = playback.player.currentTime().seconds
            popOut.show(channel: channel, playback: playback, owner: nil) { returned += 1 }
            precondition(popOut.channelID == channel.id)
            popOut.bringForward()
            try await waitUntil { playback.player.currentTime().seconds > position + 0.3 }
            precondition(playback.player.currentItem === item && playback.player.isMuted)
            let matching = NSApp.windows.filter { $0.identifier == windowID && $0.isVisible }
            precondition(matching.count == 1)
            let window = matching[0]
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: visit == 1 ? [] : .command,
                                         timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                         characters: visit == 1 ? "\u{1b}" : "w", charactersIgnoringModifiers: visit == 1 ? "\u{1b}" : "w",
                                         isARepeat: false, keyCode: visit == 1 ? 53 : 13)
            guard let event else { throw Failure() }
            window.sendEvent(event)
            precondition(popOut.channelID == nil && returned == visit)
            precondition(playback.player.currentItem === item)
        }
        popOut.show(channel: channel, playback: playback, owner: nil) { returned += 1 }
        popOut.close(restore: false)
        precondition(popOut.channelID == nil && returned == 2)
        playback.tune(channel, store: store, preview: false)
        precondition(playback.player.currentItem === item && !playback.player.isMuted)
        print("Live HLS advanced through Escape and Cmd-W pop-outs, returned with the same item and mute state, and promoted to full screen without replacing the item.")
    }

    @MainActor private static func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<75 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(120))
        }
        throw Failure()
    }

    private struct Failure: Error {}
}
