import Foundation
import Network

@main
struct RecorderProbe {
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let account = try XCAccount(portal: "http://127.0.0.1:44187/agent", username: "demo",
                                    password: "demo-pass", userAgent: "Frequency Fixture Client/1.0")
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
            try JSONEncoder().encode(link).write(to: file, options: [.withoutOverwriting])
            defer { try? FileManager.default.removeItem(at: file) }
            try await Task.sleep(for: .seconds(600))
            return
        }
        let now = Int64(Date.now.timeIntervalSince1970)
        let job = Recording(provider: account.recordingProvider, channel: "xc:911", station: "Fixture",
                            title: "Scheduled trial", start: now + 123, end: now + 140)
        let saved = try await link.request(.schedule(job))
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
        let result = try await link.request(.cancel(job.id))
        precondition(result.jobs.first?.status == .cancelled)
        let index = try await link.request(.media(job.id, "index.m3u8"))
        let text = String(decoding: index.data ?? Data(), as: UTF8.self)
        let clips = text.components(separatedBy: "\n").filter { $0.hasSuffix(".ts") }
        precondition(!text.contains("demo") && Set(clips).count == clips.count && clips.count >= 2)
        let media = try await link.request(.media(job.id, clips[0]))
        precondition(media.data?.first == 0x47)
        print("Passed sliding live window, cancellation and media retrieval")
    }
}
