#if canImport(KSPlayer)
import AVFoundation
import KSPlayer
import SwiftUI

// FFmpeg errors can contain provider credentials. Log only our own metadata.
private struct SilentPlayerLog: LogHandler {
    func log(level: LogLevel, message: CustomStringConvertible, file: String, function: String, line: UInt) {}
}

@MainActor
final class IPTVSession: MediaPlayerDelegate {
    let engine: KSMEPlayer
    let options: KSOptions
    let stream: ChannelStream
    let mode: ChannelPlayback.Mode
    private(set) var seekingPosition = false
    let offset: Double
    let software: Bool
    private var segments: [Double] = []
    private var playlist: Task<Void, Never>?
    private var started: ContinuousClock.Instant?
    private var firstPosition = 0.0

    // FFmpeg does not expose the sliding HLS seek range. Reopen a media
    // playlist at the nearest segment when the viewer skips behind live.
    func pictureReady() {
        guard mode == .live, engine.duration == 0, stream.url.pathExtension.lowercased() == "m3u8" else { return }
        started = .now
        firstPosition = engine.currentPlaybackTime
        var request = URLRequest(url: stream.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 5)
        request.setValue(stream.userAgent ?? "KSPlayer", forHTTPHeaderField: "User-Agent")
        playlist = Task { [weak self] in
            do {
                let (bytes, _) = try await URLSession.shared.bytes(for: request)
                var durations: [Double] = []
                var count = 0
                for try await line in bytes.lines {
                    count += line.utf8.count
                    guard count <= 512_000, !Task.isCancelled,
                          !line.hasPrefix("#EXT-X-ENDLIST") else { return }
                    if line.hasPrefix("#EXTINF:"),
                       let duration = Double(line.dropFirst(8).prefix { $0 != "," }),
                       duration > 0, duration <= 120 {
                        durations.append(duration)
                    }
                }
                self?.segments = Array(durations.dropLast())
            } catch { /* Keep playing even if the playlist has no DVR window. */ }
        }
    }

    var liveWindow: ChannelPlayback.SeekWindow? {
        guard let started, !segments.isEmpty else { return nil }
        let elapsed = started.duration(to: .now).components
        let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        let end = segments.reduce(0, +)
        let behind = offset + seconds - (engine.currentPlaybackTime - firstPosition)
        return .init(start: 0, position: min(end, max(0, end - behind)), end: end, live: true)
    }

    func restartPoint(behind seconds: Double) -> (Int, Double) {
        var offset = 0.0
        var index = -1
        for (i, duration) in segments.reversed().enumerated() {
            if abs(offset + duration - seconds) > abs(offset - seconds) { break }
            offset += duration
            index = -i - 2
        }
        return (index, offset)
    }
    var finished: ((Bool) -> Void)?
    private var seeking = 0
    private var hosts: [UIView] = []

    init(stream: ChannelStream, mode: ChannelPlayback.Mode, muted: Bool, software: Bool, point: (Int, Double)) {
        self.mode = mode
        self.stream = stream
        self.software = software
        offset = point.1
        KSOptions.logger = SilentPlayerLog()
        KSOptions.logLevel = .panic
        let config = KSOptions()
        if let agent = stream.userAgent { config.userAgent = agent }
        config.formatContextOptions["protocol_whitelist"] = "http,https,tcp,tls,crypto"
        config.formatContextOptions["rw_timeout"] = 10_000_000
        if mode == .live { config.formatContextOptions["live_start_index"] = point.0 }
        config.hardwareDecode = !software
        options = config
        engine = KSMEPlayer(url: stream.url, options: config)
        #if os(iOS)
        // KSPlayer changes the category to playback. Respect the Silent switch.
        try? AVAudioSession.sharedInstance().setCategory(.soloAmbient, mode: .default)
        #endif
        engine.isMuted = muted
        engine.delegate = self
    }

    var hasPicture: Bool { engine.videoOutput?.pixelBuffer != nil }

    var diagnostics: String {
        func codec(_ type: AVMediaType) -> String {
            guard let format = engine.tracks(mediaType: type).first(where: { $0.isEnabled })?.formatDescription else { return "unknown" }
            let value = CMFormatDescriptionGetMediaSubType(format).bigEndian
            return withUnsafeBytes(of: value) { String(decoding: $0, as: UTF8.self) }
        }
        return "video=\(codec(.video)) audio=\(codec(.audio)) size=\(engine.naturalSize) fps=\(engine.nominalFrameRate) hardwareRequested=\(options.hardwareDecode)"
    }

    func readyToPlay(player: some MediaPlayerProtocol) { engine.play() }
    func changeLoadState(player: some MediaPlayerProtocol) {}
    func changeBuffering(player: some MediaPlayerProtocol, progress: Int) {}
    func playBack(player: some MediaPlayerProtocol, loopCount: Int) {}
    func finish(player: some MediaPlayerProtocol, error: Error?) {
        finished?(error == nil && hasPicture && (mode == .onDemand || engine.duration > 0))
    }

    func seek(_ seconds: Double, resume: Bool) {
        seeking += 1
        seekingPosition = true
        let generation = seeking
        engine.seek(time: seconds) { [weak self] _ in
            Task { @MainActor in
                guard let self, generation == self.seeking else { return }
                self.seekingPosition = false
                if resume { self.engine.play() } else { self.engine.pause() }
            }
        }
    }

    func stop() {
        seeking += 1
        playlist?.cancel()
        engine.delegate = nil
        engine.view?.removeFromSuperview()
        hosts.removeAll()
        engine.shutdown()
    }

    // Only the frontmost presentation owns the decoder view. Restore the
    // previous host when a pop-out or full-screen presentation goes away.
    func attach(_ host: UIView) {
        hosts.append(host)
        mount()
    }

    func detach(_ host: UIView) {
        hosts.removeAll { $0 === host }
        mount()
    }

    private func mount() {
        guard let view = engine.view, view.superview !== hosts.last else { return }
        view.removeFromSuperview()
        guard let host = hosts.last else { return }
        view.frame = host.bounds
        #if os(macOS)
        view.autoresizingMask = [.width, .height]
        #else
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        #endif
        host.addSubview(view)
    }
}

struct IPTVSurface: UIViewRepresentable {
    let session: IPTVSession
    func makeCoordinator() -> IPTVSession { session }
    #if os(macOS)
    func makeNSView(context: Context) -> NSView {
        let host = NSView()
        session.attach(host)
        return host
    }
    func updateNSView(_ view: NSView, context: Context) {}
    static func dismantleNSView(_ view: NSView, coordinator: IPTVSession) { coordinator.detach(view) }
    #else
    func makeUIView(context: Context) -> UIView {
        let host = UIView()
        session.attach(host)
        return host
    }
    func updateUIView(_ view: UIView, context: Context) {}
    static func dismantleUIView(_ view: UIView, coordinator: IPTVSession) { coordinator.detach(view) }
    #endif
}
#endif
