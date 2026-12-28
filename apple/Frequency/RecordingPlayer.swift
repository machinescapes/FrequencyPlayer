#if !os(tvOS)
import Network
import SwiftUI

// AVPlayer resolves relative HLS URLs itself. Only the on-device player uses
// this short-lived loopback endpoint. Every network fetch uses the paired link.
final class PlaybackBridge {
    let listener: NWListener
    private let token = UUID().uuidString
    private let resource: String

    init(source: RecordingSource, job: Recording) throws {
        resource = job.output?.bytes == nil ? "index.m3u8" : "recording.mp4"
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [token] connection in
            connection.start(queue: .global())
            Task {
                var timeout = Task {
                    try await Task.sleep(for: .seconds(20))
                    connection.cancel()
                }
                defer { timeout.cancel(); connection.cancel() }
                do {
                    var header = Data()
                    while header.count < 16384 && !header.contains(Data("\r\n\r\n".utf8)) {
                        header.append(try await connection.bytes(1))
                    }
                    let request = String(decoding: header, as: UTF8.self)
                    let parts = request.prefix(while: { !$0.isNewline }).split(separator: " ")
                    guard parts.count == 3, parts[0] == "GET" || parts[0] == "HEAD",
                          parts[1].hasPrefix("/\(token)/") else { throw RecorderIssue.unavailable }
                    let file = String(parts[1].dropFirst(token.count + 2))
                    if let size = job.output?.bytes {
                        guard file == "recording.mp4", size > 0 else { throw RecorderIssue.unavailable }
                        let range = request.components(separatedBy: "\r\n")
                            .first { $0.lowercased().hasPrefix("range:") }
                        guard let span = Self.requestedRange(range, size: size) else {
                            let invalid = "HTTP/1.1 416 Range Not Satisfiable\r\nContent-Range: bytes */\(size)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                            try await connection.writeBytes(Data(invalid.utf8))
                            return
                        }
                        var response = range == nil ? "HTTP/1.1 200 OK\r\n" : "HTTP/1.1 206 Partial Content\r\n"
                        if range != nil { response += "Content-Range: bytes \(span.lowerBound)-\(span.upperBound - 1)/\(size)\r\n" }
                        response += "Content-Type: video/mp4\r\nContent-Length: \(span.count)\r\nAccept-Ranges: bytes\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
                        try await connection.writeBytes(Data(response.utf8))
                        guard parts[0] == "GET" else { return }
                        var offset = span.lowerBound
                        while offset < span.upperBound {
                            timeout.cancel()
                            timeout = Task {
                                try await Task.sleep(for: .seconds(30))
                                connection.cancel()
                            }
                            let count = Int(min(1024 * 1024, span.upperBound - offset))
                            guard let data = try await source.request(.mp4(job.id, offset: offset, count: count)).data,
                                  data.count == count else { return }
                            try await connection.writeBytes(data)
                            offset += Int64(count)
                        }
                        return
                    }
                    guard let data = try await source.request(.media(job.id, file)).data else { throw RecorderIssue.unavailable }
                    let type = file.hasSuffix(".ts") ? "video/mp2t" : "application/vnd.apple.mpegurl"
                    var response = "HTTP/1.1 200 OK\r\nContent-Type: \(type)\r\nContent-Length: \(data.count)\r\n"
                    response += "Cache-Control: no-store\r\nConnection: close\r\n\r\n"
                    try await connection.writeBytes(Data(response.utf8))
                    if parts[0] == "GET" { try await connection.writeBytes(data) }
                } catch {
                    if job.output?.bytes != nil { return }
                    try? await connection.writeBytes(Data("HTTP/1.1 503 Unavailable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8))
                }
            }
        }
    }

    // AVPlayer asks for a single range, including probes such as bytes=0-1.
    static func requestedRange(_ header: String?, size: Int64) -> Range<Int64>? {
        guard size > 0 else { return nil }
        guard let header else { return 0..<size }
        let value = header.dropFirst(6).trimmingCharacters(in: .whitespaces).lowercased()
        guard value.hasPrefix("bytes=") else { return nil }
        let parts = value.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        if parts[0].isEmpty {
            guard let length = Int64(parts[1]), length > 0 else { return nil }
            return max(0, size - length)..<size
        }
        guard let start = Int64(parts[0]), start >= 0, start < size else { return nil }
        if parts[1].isEmpty { return start..<size }
        guard let last = Int64(parts[1]), last >= start else { return nil }
        return start..<(min(size - 1, last) + 1)
    }

    func start() async throws -> URL {
        listener.start(queue: .global())
        for _ in 0..<100 {
            if case .ready = listener.state, let port = listener.port,
               let url = URL(string: "http://127.0.0.1:\(port.rawValue)/\(token)/\(resource)") { return url }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw RecorderIssue.unavailable
    }

    deinit { listener.cancel() }
}

struct RecordingPlayer: View {
    let job: Recording
    let source: RecordingSource
    let dismiss: () -> Void
    @State private var playback = ChannelPlayback()
    @State private var bridge: PlaybackBridge?
    @State private var problem: String?

    var body: some View {
        let channel = Channel(ordinal: 0, id: job.id, title: job.title, category: job.station, hasGuide: false)
        FullScreenPlayer(playback: playback, channel: channel, margin: 18, backTitle: "My Recordings", recording: true) { dismiss() }
            .overlay {
                if problem != nil || playback.state == .unavailable {
                    VStack(spacing: 14) {
                        Text(problem ?? "This recording is no longer available.")
                        Button("Back to My Recordings", action: dismiss).buttonStyle(ControlStyle(primary: true))
                    }.padding(24).background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .task {
                do {
                    #if os(macOS)
                    if job.output?.bytes != nil, case .local(let root, _, _) = source {
                        playback.playRecording(channel, url: try RecordingMP4.url(job, in: root))
                        return
                    }
                    #endif
                    let server = try PlaybackBridge(source: source, job: job)
                    let url = try await server.start()
                    try Task.checkCancellation()
                    bridge = server
                    playback.playRecording(channel, url: url)
                } catch { problem = "Could not open this recording. Return to My Recordings and retry." }
            }
            .background {
                HardwareKeyboard(active: true) { key in
                    switch key {
                    case .escape: dismiss()
                    case .activate: playback.togglePlayback()
                    case .left: playback.skip(seconds: -10)
                    case .right: playback.skip(seconds: 10)
                    default: return false
                    }
                    return true
                }
            }
            .onDisappear { playback.stop(); bridge = nil }
    }
}
#endif
