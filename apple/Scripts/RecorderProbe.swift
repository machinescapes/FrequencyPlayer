import Foundation
import Network
import SQLite3
import AVFoundation

@main
struct RecorderProbe {
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try verifySequenceReset(at: root.appendingPathComponent("reset"))
        let account = try XCAccount(portal: "http://127.0.0.1:44187/agent", username: "demo",
                                    password: "demo-pass", userAgent: "Frequency Fixture Client/1.0")
        if CommandLine.arguments.count == 1 {
            try await verifyDelayedStart(account: account, at: root)
        }
        let service = try RecorderService(directory: root) { input in
            guard input.provider == account.recordingProvider else { throw RecorderIssue.unavailable }
            return account
        }
        let link = RecorderLink.create()
        let server = Task { try await service.serve(link) }
        defer { server.cancel() }
        try await Task.sleep(for: .seconds(1))
        if CommandLine.arguments.count == 2 {
            // Simulator only. Give the test app a disposable QR payload, never the user's pairing.
            let file = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("trial.json")
            let fixture = RecorderLink(service: link.service, name: "Test Mac", secret: link.secret)
            try JSONEncoder().encode(fixture).write(to: file, options: [.withoutOverwriting])
            defer { try? FileManager.default.removeItem(at: file) }
            try await Task.sleep(for: .seconds(600))
            return
        }
        let now = Int64(Date.now.timeIntervalSince1970)
        let job = Recording(provider: account.recordingProvider, channel: "xc:911", station: "Fixture",
                            title: "Scheduled trial", start: now + 123, end: now + 140)
        try verifyConcurrentRead(job, at: root.appendingPathComponent("concurrency"))
        try await verifyDeletion(job, at: root.appendingPathComponent("deletion"))
        let mac = RecordingSource.local(root, recorder: link)
        let saved = try await mac.request(.schedule(job))
        precondition(saved.jobs.first?.status == .scheduled)
        let retry = try await link.request(.schedule(job))
        precondition(retry.jobs.count == 1)
        let loaded = try RecordingStore(directory: root).load()
        precondition(loaded.first?.id == job.id)
        print("Mac acknowledged durable schedule")
        var other = job
        other = Recording(provider: job.provider, channel: "xc:910", station: job.station,
                          title: "Conflict", start: job.start + 1, end: job.end)
        let response = await service.handle(.schedule(other))
        precondition(response.error?.contains("overlaps") == true)
        try await Task.sleep(for: .seconds(17))
        let live = try await link.request(.list)
        guard let active = live.jobs.first, active.segments > 0 else {
            throw RecorderIssue(live.jobs.first?.reason ?? "Missing live segments")
        }
        let rejected = try await link.request(.delete([job.id]))
        precondition(rejected.failedIDs == [job.id] && rejected.jobs.first?.active == true)
        let result = try await mac.request(.cancel(job.id))
        precondition(result.jobs.first?.status == .cancelled)
        let index = try await link.request(.media(job.id, "index.m3u8"))
        let text = String(decoding: index.data ?? Data(), as: UTF8.self)
        let clips = text.components(separatedBy: "\n").filter { $0.hasSuffix(".ts") }
        precondition(!text.contains("demo") && Set(clips).count == clips.count && clips.count >= 2)
        let media = try await link.request(.media(job.id, clips[0]))
        precondition(media.data?.first == 0x47)
        let library = RecordingSource.local(root)
        let savedJobs = try await library.request(.list)
        guard let local = savedJobs.jobs.first, local.playable else { throw RecorderIssue.unavailable }
        server.cancel()
        let source = RecordingSource.local(root, local)
        let bridge = try PlaybackBridge(source: source, job: local)
        let url = try await bridge.start()
        let (playlist, _) = try await URLSession.shared.data(from: url)
        precondition(playlist == index.data)
        let (segment, _) = try await URLSession.shared.data(from: url.deletingLastPathComponent().appendingPathComponent(clips[0]))
        precondition(segment == media.data)
        let playback = ChannelPlayback()
        let channel = Channel(ordinal: 0, id: local.id, title: local.title, category: local.station, hasGuide: false)
        playback.playRecording(channel, url: url)
        playback.player.isMuted = true
        for _ in 0..<100 {
            if playback.player.currentTime().seconds > 0.5 { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        precondition(playback.player.currentTime().seconds > 0.5, "Local Mac recording did not advance")
        playback.togglePlayback()
        try await Task.sleep(for: .milliseconds(250))
        guard let window = playback.seekWindow else { throw RecorderIssue("No recorded seek range") }
        let midpoint = (window.start + window.end) / 2
        playback.seekRecording(to: midpoint)
        try await Task.sleep(for: .milliseconds(600))
        precondition(abs(playback.player.currentTime().seconds - midpoint) < 0.5 && playback.player.rate == 0)
        playback.togglePlayback()
        playback.seekRecording(to: window.start + 1)
        try await Task.sleep(for: .seconds(1))
        precondition(playback.player.currentTime().seconds > window.start + 1.1)
        print("Paused and playing timeline seeks passed")
        playback.stop()
        withExtendedLifetime(bridge) {}
        print("Passed local playback bridge with recorder stopped")
        print("Passed sliding live window, cancellation and media retrieval")
    }

    static func verifyDeletion(_ job: Recording, at root: URL) async throws {
        let files = FileManager.default
        let store = try RecordingStore(directory: root)
        var first = job
        first.status = .completed
        first.segments = 1
        var second = Recording(provider: job.provider, channel: "xc:912", station: job.station,
                               title: "Other", start: job.start, end: job.end)
        second.status = .partial
        second.segments = 2
        for item in [first, second] {
            try store.save(item)
            try files.createDirectory(at: root.appendingPathComponent(item.id), withIntermediateDirectories: false)
        }
        let folder = root.appendingPathComponent(first.id)
        let staged = root.appendingPathComponent(".deleting-" + first.id)
        try files.moveItem(at: folder, to: staged)
        let service = try RecorderService(directory: root)
        precondition(files.fileExists(atPath: folder.path))
        let listing = await service.handle(.list)
        precondition(listing.supportsDelete == true)
        let partial = await service.handle(.delete([first.id, "unknown"]))
        precondition(partial.failedIDs == ["unknown"] && partial.jobs.map(\.id) == [second.id])
        precondition(!files.fileExists(atPath: folder.path))
        let final = await service.handle(.delete([second.id]))
        precondition(final.jobs.isEmpty && final.failedIDs == [])
        try files.createDirectory(at: staged, withIntermediateDirectories: false)
        let restarted = try RecorderService(directory: root)
        let empty = await restarted.handle(.list)
        precondition(empty.jobs.isEmpty && !files.fileExists(atPath: staged.path))
        print("Deletion, partial failure and interrupted deletion recovery passed")
    }

    static func verifyConcurrentRead(_ job: Recording, at directory: URL) throws {
        let writer = try RecordingStore(directory: directory)
        try writer.save(job)
        var reader: OpaquePointer?
        defer { sqlite3_close(reader) }
        let path = directory.appendingPathComponent("jobs.sqlite").path
        guard sqlite3_open_v2(path, &reader, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_exec(reader, "BEGIN; SELECT job FROM jobs", nil, nil, nil) == SQLITE_OK else {
            throw RecorderIssue("Failed to hold a library snapshot.")
        }
        var progress = job
        progress.status = .recording
        progress.segments = 1
        try writer.save(progress)
        let updated = try RecordingStore.library(at: directory)
        precondition(updated.first?.segments == 1)
        print("Saved capture progress while a library read transaction remained open")
    }

    static func verifyDelayedStart(account: XCAccount, at root: URL) async throws {
        let now = Int64(Date.now.timeIntervalSince1970)
        let late = root.appendingPathComponent("late")
        let early = root.appendingPathComponent("early")
        async let delayed = LiveCapture(account: account, streamID: 911, directory: late,
                                        programmeStart: now - 30, until: now + 4).run { _ in }
        async let onTime = LiveCapture(account: account, streamID: 911, directory: early,
                                       programmeStart: now + 30, until: now + 4).run { _ in }
        let (warning, healthy) = try await (delayed, onTime)
        precondition(warning != nil && healthy == nil)
        print("A recovered first segment after programme start keeps a warning; pre-roll acquisition does not.")
    }

    static func verifySequenceReset(at directory: URL) throws {
        let base = URL(string: "http://127.0.0.1/stream.m3u8")!
        func window(_ sequence: Int64) throws -> LivePlaylist {
            try LivePlaylist("#EXTM3U\n#EXT-X-MEDIA-SEQUENCE:\(sequence)\n#EXTINF:2,\nclip.ts", base: base)
        }
        var packet = Data(repeating: 0, count: 188)
        packet[0] = 0x47
        let files = try RecordingFiles(directory: directory)
        // A legacy recording has sequence-only filenames; resume without rewriting it.
        try packet.write(to: directory.appendingPathComponent("10000.ts"))
        try "#EXTM3U\n#EXT-X-TARGETDURATION:2\n#EXTINF:2,\n10000.ts\n#EXT-X-ENDLIST\n"
            .write(to: files.manifest, atomically: true, encoding: .utf8)
        let resumed = try RecordingFiles(directory: directory)
        precondition(resumed.last == 10000 && resumed.count == 1)
        var cursor = CaptureCursor()
        let initial = cursor.pending(in: try window(0), after: resumed.last)
        let recovered = cursor.pending(in: try window(10000), after: resumed.last)
        precondition(initial.clips.isEmpty && recovered.clips.isEmpty && !recovered.reset)
        let lower = cursor.pending(in: try window(0), after: resumed.last)
        let reset = cursor.pending(in: try window(1), after: resumed.last)
        precondition(lower.clips.isEmpty && reset.reset && reset.clips.map(\.number) == [1])
        try resumed.append(packet, clip: reset.clips[0], gap: reset.reset)
        let reopened = try RecordingFiles(directory: directory)
        let next = cursor.pending(in: try window(2), after: reopened.last)
        precondition(reopened.last == 1 && !next.reset && next.clips.map(\.number) == [2])
        try reopened.append(packet, clip: next.clips[0], gap: false)
        let playlist = try String(contentsOf: reopened.manifest, encoding: .utf8)
        precondition(playlist.contains("10000.ts\n#EXT-X-DISCONTINUITY\n#EXTINF:2.0,\n1-1.ts"))
        precondition(playlist.contains("2-2.ts") && RecordingFiles.sourceSequence(in: "../1-1.ts") == nil)
        print("Recovered from a rolled-back sequence after resume without overwriting earlier segments.")
    }

}
