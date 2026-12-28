#if os(macOS)
import AVFoundation
import Foundation

enum RecordingMP4 {
    static let executable = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/ffmpeg")
    static func capacity(_ folder: URL) throws -> Int64 {
        let values = try folder.resourceValues(forKeys: [.volumeAvailableCapacityKey])
        return Int64(values.volumeAvailableCapacity ?? 0)
    }

    static let noSpace = RecorderIssue("Waiting for free space on the Mac.")
    static let invalid = RecorderIssue("Could not verify the MP4. Original footage retained.")

    static func output(for job: Recording) -> Recording.Output {
        let date = DateFormatter()
        date.locale = Locale(identifier: "en_US_POSIX")
        date.dateFormat = "yyyy-MM-dd HH-mm"
        let parts = job.title.components(separatedBy: CharacterSet(charactersIn: "/:").union(.controlCharacters))
        let safe = parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: " - ").trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        var title = ""
        for character in safe {
            guard title.utf8.count + String(character).utf8.count <= 180 else { break }
            title.append(character)
        }
        let stamp = date.string(from: Date(timeIntervalSince1970: Double(job.start)))
        return Recording.Output(filename: "\(title.isEmpty ? "Recording" : title) - \(stamp).mp4")
    }

    static func url(_ job: Recording, in root: URL) throws -> URL {
        guard let name = job.output?.filename, name.hasSuffix(".mp4"), !name.contains("/"),
              !job.id.contains("/"), !name.contains("\0") else { throw RecorderIssue.unavailable }
        return root.appendingPathComponent(job.id).appendingPathComponent(name)
    }

    static func chunk(_ job: Recording, in root: URL, offset: Int64, count: Int) throws -> Data {
        guard let size = job.output?.bytes, offset >= 0, offset < size, count > 0,
              count <= 1024 * 1024, Int64(count) <= size - offset else { throw RecorderIssue.unavailable }
        let file = try FileHandle(forReadingFrom: url(job, in: root))
        defer { try? file.close() }
        try file.seek(toOffset: UInt64(offset))
        guard let data = try file.read(upToCount: count), data.count == count else { throw RecorderIssue.unavailable }
        return data
    }

    static func cleanup(_ folder: URL, fragments: Bool) throws {
        let files = FileManager.default
        for file in try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            let name = file.lastPathComponent
            if (name.hasPrefix(".remux-") && name.hasSuffix(".mp4")) ||
                (fragments && (name == "index.m3u8" || RecordingFiles.sourceSequence(in: name) != nil)) {
                try files.removeItem(at: file)
            }
        }
    }

    // Run only on the generated local VOD manifest. Reject URI-bearing tags and
    // filenames outside the capture format before passing anything to FFmpeg.
    static func prepare(_ job: Recording, in root: URL, tool: URL, temporary: URL,
                        availableSpace: @Sendable (URL) throws -> Int64) async throws -> Int64 {
        let final = try url(job, in: root)
        let folder = final.deletingLastPathComponent()
        let playlist = folder.appendingPathComponent("index.m3u8")
        let manifest = try String(contentsOf: playlist, encoding: .utf8)
        var duration = 0.0
        var clips = 0
        var bytes: Int64 = 0
        for line in manifest.components(separatedBy: .newlines) where !line.isEmpty {
            if line.hasPrefix("#EXTINF:") {
                guard let value = Double(line.dropFirst(8).prefix(while: { $0 != "," })), value.isFinite, value > 0 else { throw invalid }
                duration += value
            } else if line.hasPrefix("#") {
                guard ["#EXTM3U", "#EXT-X-ENDLIST", "#EXT-X-DISCONTINUITY", "#EXT-X-PLAYLIST-TYPE:VOD",
                       "#EXT-X-VERSION:3"].contains(line) || line.hasPrefix("#EXT-X-TARGETDURATION:") else { throw invalid }
            } else {
                guard RecordingFiles.sourceSequence(in: line) != nil else { throw invalid }
                let info = try folder.appendingPathComponent(line).resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
                guard info.isRegularFile == true, info.isSymbolicLink != true, let size = info.fileSize, size > 0 else { throw invalid }
                bytes += Int64(size)
                clips += 1
            }
        }
        guard clips == job.segments, duration > 0 else { throw invalid }
        if FileManager.default.fileExists(atPath: final.path) {
            // A previous run may have renamed the verified file just before a crash.
            return try await verify(final, expected: duration)
        }
        guard try availableSpace(folder) > bytes + bytes / 10 + 256_000_000 else { throw noSpace }
        try Task.checkCancellation()
        let process = Process()
        process.executableURL = tool
        process.qualityOfService = .utility
        process.arguments = ["-nostdin", "-v", "error", "-xerror", "-n", "-protocol_whitelist", "file",
                             "-dts_delta_threshold", "1", "-f", "hls", "-i", playlist.path, "-map", "0:v:0", "-map", "0:a",
                             "-c", "copy", "-movflags", "+faststart", temporary.path]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = ContinuousClock.now.advanced(by: .seconds(1800))
        do {
            while process.isRunning {
                guard ContinuousClock.now < deadline else { throw invalid }
                try await Task.sleep(for: .milliseconds(150))
            }
        } catch {
            if process.isRunning { process.terminate() }
            throw error
        }
        guard process.terminationStatus == 0 else { throw invalid }
        return try await verify(temporary, expected: duration)
    }

    static func verify(_ url: URL, expected: Double) async throws -> Int64 {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0, abs(duration - expected) <= max(1, min(4, expected * 0.01)),
              try await asset.load(.isPlayable),
              try await !asset.loadTracks(withMediaType: .video).isEmpty,
              try await !asset.loadTracks(withMediaType: .audio).isEmpty,
              let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 else { throw invalid }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.maximumSize = CGSize(width: 160, height: 90)
        for fraction in [0.05, 0.5, 0.95] {
            try Task.checkCancellation()
            _ = try await generator.image(at: CMTime(seconds: duration * fraction, preferredTimescale: 600))
        }
        return Int64(size)
    }
}
#endif
