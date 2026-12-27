#if os(macOS)
import Foundation

struct LivePlaylist {
    struct Segment {
        let number: Int64
        let duration: Double
        let url: URL
        let discontinuity: Bool
    }

    static let unsupported = RecorderIssue("Requires clear live HLS with MPEG-TS segments.")
    let clips: [Segment]

    init(_ body: String, base: URL) throws {
        var number: Int64 = 0
        var duration: Double?
        var discontinuity = false
        var result: [Segment] = []
        let lines = body.split(whereSeparator: \.isNewline).map(String.init)
        guard lines.first == "#EXTM3U" else { throw Self.unsupported }
        for line in lines {
            if line.hasPrefix("#EXT-X-MEDIA-SEQUENCE:") {
                guard let value = Int64(line.dropFirst(22)), value >= 0, value < Int64.max - 1000000 else {
                    throw Self.unsupported
                }
                number = value
            } else if line.hasPrefix("#EXTINF:") {
                duration = Double(line.dropFirst(8).prefix { $0 != "," })
            } else if line == "#EXT-X-DISCONTINUITY" {
                discontinuity = true
            } else if ["#EXT-X-KEY", "#EXT-X-SESSION-KEY", "#EXT-X-MAP", "#EXT-X-BYTERANGE",
                       "#EXT-X-ENDLIST", "#EXT-X-GAP", "#EXT-X-I-FRAMES-ONLY"].contains(where: line.hasPrefix) {
                throw Self.unsupported
            } else if !line.hasPrefix("#") {
                guard let seconds = duration, seconds > 0, seconds <= 120,
                      let url = URL(string: line, relativeTo: base)?.absoluteURL,
                      ["http", "https"].contains(url.scheme) else { throw Self.unsupported }
                result.append(Segment(number: number, duration: seconds, url: url, discontinuity: discontinuity))
                number += 1
                duration = nil
                discontinuity = false
            }
        }
        guard !result.isEmpty else { throw Self.unsupported }
        clips = result
    }
}

// Do not reset for a single stale response. A second low window must advance
// before treating it as a new timeline. Keep the old cursor until a clip is saved.
struct CaptureCursor {
    private var rollbackCandidate: Int64?

    mutating func pending(in list: LivePlaylist, after last: Int64?) -> (clips: [LivePlaylist.Segment], reset: Bool) {
        guard let latest = list.clips.last else { return ([], false) }
        guard let last else { return ([latest], false) }
        if latest.number >= last {
            rollbackCandidate = nil
            return (list.clips.filter { $0.number > last }, false)
        }
        if let candidate = rollbackCandidate, latest.number > candidate {
            return (list.clips, true)
        }
        rollbackCandidate = latest.number
        return ([], false)
    }
}

final class RecordingFiles {
    let directory: URL
    var manifest: URL { directory.appendingPathComponent("index.m3u8") }
    private(set) var last: Int64?
    private(set) var count = 0
    private var lines = ""
    private var target = 1

    init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: manifest.path) {
            let previous = try String(contentsOf: manifest, encoding: .utf8)
            for line in previous.components(separatedBy: "\n") {
                if line.hasPrefix("#EXT-X-TARGETDURATION:") { target = Int(line.dropFirst(22)) ?? 1 }
                if line == "#EXT-X-DISCONTINUITY" || line.hasPrefix("#EXTINF:") || line.hasSuffix(".ts") {
                    lines += line + "\n"
                    if line.hasSuffix(".ts") {
                        last = Self.sourceSequence(in: line)
                        count += 1
                    }
                }
            }
        }
    }

    static func sourceSequence(in name: String) -> Int64? {
        guard name.hasSuffix(".ts") else { return nil }
        let parts = name.dropLast(3).split(separator: "-", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              parts.allSatisfy({ Int64($0) != nil }), let sequence = parts.last else { return nil }
        return Int64(sequence)
    }

    func append(_ data: Data, clip: LivePlaylist.Segment, gap: Bool) throws {
        guard data.count >= 188, data.count % 188 == 0,
              stride(from: 0, to: data.count, by: 188).allSatisfy({ data[$0] == 0x47 }) else {
            throw LivePlaylist.unsupported
        }
        // Include local ordinal to avoid overwriting footage after an upstream reset.
        let name = "\(count)-\(clip.number).ts"
        try data.write(to: directory.appendingPathComponent(name), options: .atomic)
        target = max(target, Int(ceil(clip.duration)))
        var next = lines
        if count > 0 && (gap || clip.discontinuity) { next += "#EXT-X-DISCONTINUITY\n" }
        next += "#EXTINF:\(clip.duration),\n\(name)\n"
        let header = "#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-TARGETDURATION:\(target)\n"
        try (header + next + "#EXT-X-ENDLIST\n").write(to: manifest, atomically: true, encoding: .utf8)
        lines = next
        last = clip.number
        count += 1
    }
}

struct LiveCapture {
    let account: XCAccount
    let streamID: Int
    let directory: URL
    let programmeStart: Int64
    let until: Int64

    private func fetch(_ url: URL, limit: Int) async throws -> (Data, URL) {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue(account.effectiveUserAgent, forHTTPHeaderField: "User-Agent")
        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, let resolved = http.url else {
            throw RecorderIssue("Stream request failed.")
        }
        guard response.expectedContentLength <= limit else { throw LivePlaylist.unsupported }
        var data = Data()
        for try await byte in bytes {
            guard data.count < limit else { throw LivePlaylist.unsupported }
            data.append(byte)
        }
        return (data, resolved)
    }

    private func playlist(_ url: URL, master: Bool) async throws -> LivePlaylist {
        let (data, base) = try await fetch(url, limit: 1024 * 1024)
        let text = String(decoding: data, as: UTF8.self)
        if master && text.contains("#EXT-X-STREAM-INF:") {
            let lines = text.split(whereSeparator: \.isNewline)
            guard !text.contains("#EXT-X-SESSION-KEY"), !text.contains("AUDIO=\""),
                  let index = lines.firstIndex(where: { $0.hasPrefix("#EXT-X-STREAM-INF:") }),
                  index + 1 < lines.count,
                  let child = URL(string: String(lines[index + 1]), relativeTo: base)?.absoluteURL,
                  ["http", "https"].contains(child.scheme) else { throw LivePlaylist.unsupported }
            return try await playlist(child, master: false)
        }
        return try LivePlaylist(text, base: base)
    }

    static func space(at url: URL, seconds: Int64) throws {
        let available = try url.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity
        guard let available, available > 256_000_000 + max(0, seconds) * 1_000_000 else {
            throw RecorderIssue("Insufficient disk space on Mac.")
        }
    }

    func run(progress: (Int) async throws -> Void) async throws -> String? {
        let files = try RecordingFiles(directory: directory)
        guard let url = account.streamURLs(id: streamID).first else { throw LivePlaylist.unsupported }
        var interrupted = files.count > 0
        var lastAdvance = Date.now
        var cursor = CaptureCursor()
        while Int64(Date.now.timeIntervalSince1970) < until {
            try Task.checkCancellation()
            var delay = 2.0
            do {
                let list = try await playlist(url, master: true)
                guard let latest = list.clips.last else { throw LivePlaylist.unsupported }
                delay = min(6, max(1, latest.duration / 2))
                let pending = cursor.pending(in: list, after: files.last)
                for (index, clip) in pending.clips.enumerated() {
                    try Task.checkCancellation()
                    guard Int64(Date.now.timeIntervalSince1970) < until else { break }
                    let gap = (pending.reset && index == 0) || (files.last.map { clip.number != $0 + 1 } ?? false)
                    let (data, _) = try await fetch(clip.url, limit: 32 * 1024 * 1024)
                    try Self.space(at: directory, seconds: 0)
                    try files.append(data, clip: clip, gap: gap)
                    let acquired = Date.now
                    let missedStart = files.count == 1 &&
                        acquired.timeIntervalSince1970 - clip.duration > Double(programmeStart)
                    interrupted = interrupted || gap || missedStart
                    lastAdvance = acquired
                    try await progress(files.count)
                }
                if Date.now.timeIntervalSince(lastAdvance) > latest.duration * 3 { interrupted = true }
            } catch let issue as RecorderIssue where issue.message == "Stream request failed." {
                // A temporary provider failure can recover within the sliding window.
            } catch is URLError {
                try Task.checkCancellation()
            }
            try await Task.sleep(for: .seconds(delay))
        }
        if files.count == 0 { throw RecorderIssue("No playable segments received before the end.") }
        if Date.now.timeIntervalSince(lastAdvance) > 15 { interrupted = true }
        return interrupted ? "The stream was interrupted. Some footage may be missing." : nil
    }
}
#endif
