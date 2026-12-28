#if !os(tvOS)
import Network
import SwiftUI

// AVPlayer resolves relative HLS URLs itself. Only the on-device player uses
// this short-lived loopback endpoint. Every network fetch uses the paired link.
final class PlaybackBridge {
    let listener: NWListener
    private let token = UUID().uuidString

    init(source: RecordingSource, job: Recording) throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [token] connection in
            connection.start(queue: .global())
            Task {
                let timeout = Task {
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
                    guard let data = try await source.request(.media(job.id, file)).data else { throw RecorderIssue.unavailable }
                    let type = file.hasSuffix(".ts") ? "video/mp2t" : "application/vnd.apple.mpegurl"
                    var response = "HTTP/1.1 200 OK\r\nContent-Type: \(type)\r\nContent-Length: \(data.count)\r\n"
                    response += "Cache-Control: no-store\r\nConnection: close\r\n\r\n"
                    try await connection.writeBytes(Data(response.utf8))
                    if parts[0] == "GET" { try await connection.writeBytes(data) }
                } catch {
                    try? await connection.writeBytes(Data("HTTP/1.1 503 Unavailable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8))
                }
            }
        }
    }

    func start() async throws -> URL {
        listener.start(queue: .global())
        for _ in 0..<100 {
            if case .ready = listener.state, let port = listener.port,
               let url = URL(string: "http://127.0.0.1:\(port.rawValue)/\(token)/index.m3u8") { return url }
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
