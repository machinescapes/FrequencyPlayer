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

    enum Action {
        case play, pause, replay
    }

    private(set) var action: Action = .play
    let player = AVPlayer()
    enum Mode { case live, onDemand, recording }
    private(set) var mode: Mode = .live
    private var resumePosition = 0.0
    private(set) var ended = false

    var progress: (position: Double, duration: Double)? {
        guard state == .available, mode == .onDemand else { return nil }
        #if canImport(KSPlayer)
        if let session {
            guard !session.seekingPosition else { return nil }
            return (session.engine.currentPlaybackTime, session.engine.duration)
        }
        #endif
        return nil
    }

    func playTitle(_ channel: Channel, stream: ChannelStream, resume: Double) {
        stop()
        mode = .onDemand
        resumePosition = resume
        channelID = channel.id
        player.isMuted = false
        sources = [stream]
        tryNextSource()
    }
    private(set) var missingVideo = false
    #if canImport(KSPlayer)
    private(set) var session: IPTVSession?
    #endif
    private(set) var state: State = .idle
    private(set) var channelID: String?
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var status: NSKeyValueObservation?
    @ObservationIgnored private var controlStatus: NSKeyValueObservation?
    @ObservationIgnored private var playbackFailure: (any NSObjectProtocol)?
    @ObservationIgnored private var timeout: Task<Void, Never>?
    @ObservationIgnored private var sources: ArraySlice<ChannelStream> = []

    // Live playlists can move their seekable window even while paused.
    struct SeekWindow {
        let start: Double
        let position: Double
        let end: Double
        let live: Bool

        var canGoBack: Bool { position - start >= 1 }
        var canGoForward: Bool { end - position >= 1 }
        var canGoLive: Bool { live && end - position > 3 }
    }

    var seekWindow: SeekWindow? {
        #if canImport(KSPlayer)
        if let engine = session?.engine {
            guard state == .available else { return nil }
            if engine.duration <= 0 { return mode == .live ? session?.liveWindow : nil }
            guard engine.seekable else { return nil }
            return SeekWindow(start: 0, position: engine.currentPlaybackTime, end: engine.duration, live: false)
        }
        #endif
        guard state == .available, let item = player.currentItem else { return nil }
        let position = item.currentTime().seconds
        for value in item.seekableTimeRanges {
            let range = value.timeRangeValue
            let start = range.start.seconds
            let end = range.end.seconds
            guard start.isFinite, end.isFinite, end - start >= 1,
                  position >= start, position <= end + 0.1 else { continue }
            return SeekWindow(start: start, position: position, end: end, live: item.duration.isIndefinite)
        }
        return nil
    }

    func togglePlayback() {
        guard state == .available else { return }
        #if canImport(KSPlayer)
        if let session {
            switch action {
            case .pause: session.engine.pause()
            case .play: session.engine.play()
            case .replay: ended = false; session.seek(0, resume: true)
            }
            action = action == .pause ? .play : .pause
            return
        }
        #endif
        switch action {
        case .pause:
            // Keep the playlist and its live edge current while the viewer is paused.
            if let item = player.currentItem, item.duration.isIndefinite {
                item.canUseNetworkResourcesForLiveStreamingWhilePaused = true
            }
            player.pause()
        case .replay:
            player.seek(to: .zero)
            player.play()
        case .play:
            player.play()
        }
    }

    func seekRecording(to seconds: Double) {
        guard seconds.isFinite, let window = seekWindow else { return }
        skip(seconds: seconds - window.position)
    }

    func skip(seconds: Double) {
        guard let window = seekWindow else { return }
        let target = min(max(window.start, window.position + seconds), window.end)
        #if canImport(KSPlayer)
        if let session {
            if window.live {
                restartLive(session, behind: window.end - target, paused: action == .play)
                return
            }
            if target < window.end { ended = false }
            session.seek(target, resume: action == .pause)
            if action != .pause { action = target >= window.end ? .replay : .play }
            return
        }
        #endif
        if !window.live && player.timeControlStatus == .paused {
            action = target >= window.end ? .replay : .play
        }
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func goLive() {
        guard seekWindow?.canGoLive == true else { return }
        #if canImport(KSPlayer)
        if let session {
            restartLive(session, behind: 0, paused: false)
            return
        }
        #endif
        player.seek(to: .positiveInfinity)
        player.play()
    }

    func setPreviewAudioEnabled(_ enabled: Bool) {
        player.isMuted = !enabled
        #if canImport(KSPlayer)
        session?.engine.isMuted = !enabled
        #endif
    }

    func tune(_ channel: Channel, store: GuideStore, preview: Bool, previewAudioEnabled: Bool = false) {
        setPreviewAudioEnabled(!preview || previewAudioEnabled)
        Self.log.notice("Channel activation requested, preview: \(preview, privacy: .public)")
        if mode == .live, channel.id == channelID, state == .available || state == .connecting {
            if preview && state == .available && action != .pause { togglePlayback() }
            return
        }
        stop()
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
                if !Task.isCancelled { self?.state = .unavailable }
            }
        }
    }

    #if !os(tvOS)
    func playRecording(_ channel: Channel, url: URL) {
        stop()
        channelID = channel.id
        mode = .recording
        player.isMuted = false
        sources = [ChannelStream(url: url)]
        tryNextSource()
    }
    #endif

    func stop() {
        mode = .live
        ended = false
        resumePosition = 0
        missingVideo = false
        request?.cancel()
        resetItem()
        sources = []
        channelID = nil
        state = .idle
    }

    private func resetItem() {
        #if canImport(KSPlayer)
        session?.stop()
        session = nil
        #endif
        timeout?.cancel()
        status?.invalidate()
        status = nil
        controlStatus?.invalidate()
        controlStatus = nil
        if let playbackFailure { NotificationCenter.default.removeObserver(playbackFailure) }
        playbackFailure = nil
        action = .play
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
        #if canImport(KSPlayer)
        if mode == .onDemand || (mode == .live && !ProcessInfo.processInfo.arguments.contains("--native-iptv")) {
            startIPTV(stream, software: false)
            return
        }
        #endif
        let options = stream.userAgent.map { [AVURLAssetHTTPUserAgentKey: $0] }
        let item = AVPlayerItem(asset: AVURLAsset(url: stream.url, options: options))
        player.replaceCurrentItem(with: item)
        controlStatus = player.observe(\.timeControlStatus, options: [.new]) { [weak self, weak item] _, _ in
            Task { @MainActor in
                guard let self, let item, self.player.currentItem === item else { return }
                if self.player.timeControlStatus == .playing { Self.log.notice("Player is playing") }
                if self.player.timeControlStatus == .paused {
                    let duration = item.duration.seconds
                    self.action = duration.isFinite && item.currentTime().seconds >= duration - 0.1 ? .replay : .play
                } else {
                    if item.canUseNetworkResourcesForLiveStreamingWhilePaused {
                        item.canUseNetworkResourcesForLiveStreamingWhilePaused = false
                    }
                    self.action = .pause
                }
            }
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

    #if canImport(KSPlayer)
    private func restartLive(_ session: IPTVSession, behind seconds: Double, paused: Bool) {
        let point = session.restartPoint(behind: seconds)
        resetItem()
        state = .connecting
        startIPTV(session.stream, software: session.software, point: point, paused: paused)
    }

    private func startIPTV(_ stream: ChannelStream, software: Bool,
                           point: (Int, Double) = (-1, 0), paused: Bool = false) {
        let current = IPTVSession(stream: stream, mode: mode, muted: player.isMuted || paused, software: software, point: point)
        session = current
        current.finished = { [weak self, weak current] ended in
            guard let self, let current, session === current else { return }
            if ended {
                self.ended = true
                timeout?.cancel()
                state = .available
                action = .replay
            } else {
                retry(stream, software: software, point: point, paused: paused)
            }
        }
        timeout = Task { [weak self, weak current] in
            for _ in 0..<120 {
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                guard let current, let self, session === current else { return }
                if current.hasPicture {
                    Self.log.notice("KSPlayer first picture \(current.diagnostics, privacy: .public)")
                    current.pictureReady()
                    if mode == .onDemand, resumePosition > 0, current.engine.seekable,
                       current.engine.duration > resumePosition {
                        current.seek(resumePosition, resume: true)
                    }
                    if paused {
                        current.engine.pause()
                        current.engine.isMuted = player.isMuted
                    }
                    state = .available
                    action = paused ? .play : .pause
                    return
                }
            }
            guard let self, let current, session === current else { return }
            missingVideo = missingVideo || current.engine.isReadyToPlay
            retry(stream, software: software, point: point, paused: paused)
        }
        current.engine.prepareToPlay()
    }

    private func retry(_ stream: ChannelStream, software: Bool, point: (Int, Double), paused: Bool) {
        if !software && state == .connecting {
            resetItem()
            startIPTV(stream, software: true, point: point, paused: paused)
        } else {
            tryNextSource()
        }
    }
    #endif
}

struct FullScreenPlayer: View {
    let playback: ChannelPlayback
    let channel: Channel
    let margin: CGFloat
    let backTitle: String
    var recording = false
    var retryTitle: (() -> Void)?
    var nextEpisode: (() -> Void)?
    let close: () -> Void

    @State private var visible = true
    @State private var interaction = 0
    @State private var scrubTime: Double?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    #if os(tvOS)
    @FocusState private var closeFocused: Bool
    #endif

    private var ready: Bool {
        playback.channelID == channel.id && playback.state == .available
    }

    private func reveal() {
        visible = true
        interaction += 1
    }

    private func toggle() {
        reveal()
        playback.togglePlayback()
    }

    var body: some View {
        ZStack {
            ChannelPicture(playback: playback, channel: channel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.ignoresSafeArea())
                .contentShape(Rectangle())
                #if os(tvOS)
                .focusable(!visible)
                .onTapGesture { reveal() }
                .onMoveCommand { _ in reveal() }
                #else
                .onTapGesture {
                    if ready && visible && scrubTime == nil { visible = false } else { reveal() }
                }
                #endif

            if visible || !ready {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        Button(action: close) {
                            Label(backTitle, systemImage: "chevron.left")
                        }
                        .buttonStyle(ControlStyle())
                        .accessibilityIdentifier("player.back")
                        #if os(tvOS)
                        .focused($closeFocused)
                        #else
                        .keyboardShortcut(.cancelAction)
                        #endif
                        Text(channel.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 9))
                        Spacer(minLength: 0)
                    }
                    .padding(margin)
                    .background(LinearGradient(colors: [.black.opacity(0.8), .clear],
                                               startPoint: .top, endPoint: .bottom))
                    Spacer(minLength: 0)
                    #if !os(tvOS)
                    if (recording || playback.mode == .onDemand) && ready { recordingTimeline }
                    #else
                    if playback.mode == .onDemand && ready { demandClock }
                    #endif
                    if playback.state == .unavailable, let retryTitle {
                        Button("Retry", action: retryTitle).buttonStyle(ControlStyle(primary: true))
                    }
                    if playback.ended, let nextEpisode {
                        Button("Next episode", action: nextEpisode).buttonStyle(ControlStyle(primary: true))
                    }
                    if ready { transport }
                }
                .transition(.opacity)
            }
        }
        .onChange(of: playback.action) { _, _ in reveal() }
        .onChange(of: ready) { _, _ in reveal() }
        .onChange(of: voiceOver) { _, _ in reveal() }
        .task(id: interaction) {
            guard ready, scrubTime == nil, playback.action == .pause, !voiceOver else { return }
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { visible = false }
        }
        #if os(tvOS)
        .onPlayPauseCommand { if ready { toggle() } }
        .onChange(of: visible, initial: true) { _, shown in closeFocused = shown }
        #elseif os(macOS)
        .onContinuousHover { phase in
            if case .active = phase { reveal() }
        }
        #endif
    }

    private func timestamp(_ seconds: Double) -> String {
        let total = seconds.isFinite ? Int(min(1e9, max(0, seconds))) : 0
        if total >= 3600 { return String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60) }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    #if os(tvOS)
    private var demandClock: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            if let window = playback.seekWindow {
                HStack {
                    Text(timestamp(window.position))
                    ProgressView(value: min(window.end, max(0, window.position)), total: window.end)
                    Text("−" + timestamp(window.end - window.position))
                }
                .monospacedDigit().padding(.horizontal, margin)
            }
        }
    }
    #else
    private var recordingTimeline: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let window = playback.seekWindow
            let start = window?.start ?? 0
            let duration = (window?.end ?? 0) - start
            let elapsed = min(duration, max(0, (scrubTime ?? window?.position ?? start) - start))
            HStack(spacing: 14) {
                Text(timestamp(elapsed))
                GeometryReader { geometry in
                    let width = max(1, geometry.size.width)
                    let offset = width * CGFloat(elapsed / max(1, duration))
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.32)).frame(height: 5)
                        Capsule().fill(Palette.accent).frame(width: offset, height: 5)
                        Circle().fill(.white).frame(width: 14, height: 14).offset(x: offset - 7)
                    }
                    .frame(height: 44)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if scrubTime == nil { reveal() }
                            scrubTime = start + duration * Double(min(1, max(0, value.location.x / width)))
                        }
                        .onEnded { value in
                            playback.seekRecording(to: start + duration * Double(min(1, max(0, value.location.x / width))))
                            scrubTime = nil
                            reveal()
                        })
                }
                .frame(height: 44)
                Text(window == nil ? "–:––" : (recording ? timestamp(duration) : "−" + timestamp(duration - elapsed)))
            }
            .font(.subheadline.monospacedDigit().weight(.medium))
            .padding(.horizontal, 18)
            .background(.black.opacity(0.7), in: Capsule())
            .padding(.horizontal, margin)
            .frame(maxWidth: 900)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("recording.timeline")
            .accessibilityLabel(recording ? "Recording position" : "Playback position")
            .accessibilityValue(timestamp(elapsed) + " of " + timestamp(duration))
            .accessibilityAdjustableAction { direction in
                reveal()
                playback.skip(seconds: direction == .increment ? 10 : -10)
            }
            .disabled(window == nil)
            .padding(.bottom, 12)
        }
    }
    #endif

    private var transport: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let window = playback.seekWindow
            HStack(spacing: 12) {
                if let window {
                    skipButton(forward: false, enabled: window.canGoBack)
                }
                Button(action: toggle) {
                    Image(systemName: playback.action == .pause ? "pause.fill" :
                            (playback.action == .replay ? "arrow.counterclockwise" : "play.fill"))
                        .font(.title2.bold())
                        .frame(width: 60, height: 60)
                        .foregroundStyle(Palette.background)
                        .background(Palette.accent, in: Circle())
                }
                .accessibilityLabel(playback.action == .pause ? "Pause" : (playback.action == .replay ? "Replay" : "Play"))
                .accessibilityIdentifier("player.toggle")
                if let window {
                    skipButton(forward: true, enabled: window.canGoForward)
                }
                if !recording && window?.canGoLive == true {
                    Button("Go Live") {
                        reveal()
                        playback.goLive()
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .buttonStyle(ControlStyle(selected: true))
                    .accessibilityIdentifier("player.live")
                }
            }
            #if !os(tvOS)
            .buttonStyle(.plain)
            #endif
            .padding(10)
            .background(Palette.background.opacity(0.92), in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.border))
            .padding(.bottom, margin)
        }
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
    }

    private func skipButton(forward: Bool, enabled: Bool) -> some View {
        Button {
            reveal()
            playback.skip(seconds: forward ? 10 : -10)
        } label: {
            Image(systemName: forward ? "goforward.10" : "gobackward.10")
                .font(.title2.weight(.medium))
                .frame(width: 48, height: 48)
                .foregroundStyle(.white)
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(forward ? "Forward 10 seconds" : "Back 10 seconds")
        .accessibilityIdentifier(forward ? "player.forward" : "player.rewind")
    }
}

struct ChannelPicture: View {
    let playback: ChannelPlayback
    let channel: Channel
    var controlsInset: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black
            if playback.channelID == channel.id {
                Group {
                    #if canImport(KSPlayer)
                    if let session = playback.session {
                        IPTVSurface(session: session).id(ObjectIdentifier(session))
                    } else {
                        PlayerSurface(player: playback.player)
                    }
                    #else
                    PlayerSurface(player: playback.player)
                    #endif
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            if playback.channelID != channel.id || playback.state != .available {
                ViewThatFits(in: .vertical) {
                    VStack(spacing: 8) {
                        ChannelMark(channel: channel)
                        fallbackStatus
                    }
                    fallbackStatus
                }
                .padding(.horizontal, 4)
                .padding(.bottom, controlsInset)
            }
        }
    }

    @ViewBuilder private var fallbackStatus: some View {
        if playback.channelID == channel.id {
            switch playback.state {
            case .connecting: ProgressView().tint(Palette.accent)
            case .unavailable:
                Text(playback.missingVideo ? "No video received" : "Stream unavailable")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            default: EmptyView()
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
