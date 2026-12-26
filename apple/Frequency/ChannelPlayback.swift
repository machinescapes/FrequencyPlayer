import AVFoundation
import OSLog
import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

@MainActor @Observable
final class ChannelPlayback {
    nonisolated private static let log = Logger(subsystem: "wtf.frequency", category: "Playback")
    enum State: Equatable {
        case idle, connecting, available, unavailable
    }

    let player = AVPlayer()
    private(set) var state: State = .idle
    private(set) var channelID: String?
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var status: NSKeyValueObservation?
    @ObservationIgnored private var controlStatus: NSKeyValueObservation?
    @ObservationIgnored private var playbackFailure: (any NSObjectProtocol)?
    @ObservationIgnored private var timeout: Task<Void, Never>?
    @ObservationIgnored private var sources: ArraySlice<ChannelStream> = []

    func tune(_ channel: Channel, store: GuideStore, preview: Bool) {
        player.isMuted = preview
        Self.log.notice("Channel activation requested, preview: \(preview, privacy: .public)")
        if channel.id == channelID, state == .available || state == .connecting {
            return
        }
        stop()
        player.isMuted = preview
        channelID = channel.id
        if ProcessInfo.processInfo.arguments.contains("--offline-review") {
            state = .unavailable
            return
        }
        state = .connecting
        request = Task { [weak self] in
            do {
                if preview { try await Task.sleep(for: .milliseconds(320)) }
                let streams = try await store.streams(for: channel.id)
                try Task.checkCancellation()
                guard let self else { return }
                sources = ArraySlice(streams)
                tryNextSource()
            } catch is CancellationError {
            } catch {
                self?.state = .unavailable
            }
        }
    }

    func stop() {
        request?.cancel()
        resetItem()
        sources = []
        channelID = nil
        state = .idle
    }

    private func resetItem() {
        timeout?.cancel()
        status?.invalidate()
        status = nil
        controlStatus?.invalidate()
        controlStatus = nil
        if let playbackFailure { NotificationCenter.default.removeObserver(playbackFailure) }
        playbackFailure = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    private func tryNextSource() {
        resetItem()
        guard let stream = sources.popFirst() else {
            state = .unavailable
            Self.log.notice("No remaining playable stream candidates")
            return
        }

        let format = ["m3u8", "ts"].contains(stream.url.pathExtension) ? stream.url.pathExtension : "unspecified"
        Self.log.notice("Opening stream candidate, format: \(format, privacy: .public)")
        state = .connecting
        let options = stream.userAgent.map { [AVURLAssetHTTPUserAgentKey: $0] }
        let item = AVPlayerItem(asset: AVURLAsset(url: stream.url, options: options))
        player.replaceCurrentItem(with: item)
        controlStatus = player.observe(\.timeControlStatus, options: [.new]) { player, _ in
            if player.timeControlStatus == .playing { Self.log.notice("Player is playing") }
        }
        status = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            Task { @MainActor in
                guard let self, self.player.currentItem === item else { return }
                switch item.status {
                case .readyToPlay:
                    self.timeout?.cancel()
                    self.state = .available
                    Self.log.notice("Player item ready")
                case .failed:
                    Self.log.notice("Player item failed, code \((item.error as NSError?)?.code ?? 0, privacy: .public)")
                    self.tryNextSource()
                default:
                    break
                }
            }
        }
        playbackFailure = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self, weak item] _ in
            Task { @MainActor in
                guard let self, let item, self.player.currentItem === item else { return }
                self.tryNextSource()
            }
        }
        timeout = Task { [weak self, weak item] in
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled, let self, let item, player.currentItem === item else { return }
            tryNextSource()
        }
        player.play()
    }
}

struct ChannelPicture: View {
    let playback: ChannelPlayback
    let channel: Channel

    var body: some View {
        ZStack {
            Color.black
            if playback.channelID == channel.id {
                PlayerSurface(player: playback.player)
                    .accessibilityHidden(true)
            }
            if playback.channelID != channel.id || playback.state != .available {
                VStack(spacing: 8) {
                    ChannelMark(channel: channel)
                    if playback.channelID == channel.id {
                        switch playback.state {
                        case .connecting: ProgressView().tint(Palette.accent)
                        case .unavailable:
                            Text("Stream unavailable")
                                .font(.caption)
                                .foregroundStyle(Palette.muted)
                        default: EmptyView()
                        }
                    }
                }
                .padding(8)
            }
        }
    }
}

#if os(macOS)
private struct PlayerSurface: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer = AVPlayerLayer(player: player)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        (view.layer as? AVPlayerLayer)?.player = player
    }
}
#else
private struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> VideoView {
        VideoView()
    }

    func updateUIView(_ view: VideoView, context: Context) {
        view.playerLayer.player = player
    }

    final class VideoView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
#endif
