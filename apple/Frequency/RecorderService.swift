#if os(macOS)
import Foundation
import Network
import SQLite3

final class RecordingStore {
    let directory: URL
    private var db: OpaquePointer?
    private let storageError = RecorderIssue("Mac could not save the recording schedule.")

    static func library(at directory: URL) throws -> [Recording] {
        let path = directory.appendingPathComponent("jobs.sqlite").path
        guard FileManager.default.fileExists(atPath: path) else { return [] }
        let reader = try RecordingStore(reading: path, directory: directory)
        return try reader.load().sorted { $0.start > $1.start }
    }

    private init(reading path: String, directory: URL) throws {
        self.directory = directory
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            sqlite3_close(db)
            db = nil
            throw RecorderIssue("Could not read saved recordings.")
        }
        sqlite3_busy_timeout(db, 1000)
    }

    init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        guard sqlite3_open(directory.appendingPathComponent("jobs.sqlite").path, &db) == SQLITE_OK,
              sqlite3_busy_timeout(db, 5000) == SQLITE_OK,
              sqlite3_exec(db, "PRAGMA journal_mode=WAL", nil, nil, nil) == SQLITE_OK,
              sqlite3_exec(db, "CREATE TABLE IF NOT EXISTS jobs(id TEXT PRIMARY KEY, job BLOB NOT NULL)",
                           nil, nil, nil) == SQLITE_OK else {
            sqlite3_close(db)
            db = nil
            throw storageError
        }
    }

    deinit { sqlite3_close(db) }

    func load() throws -> [Recording] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "SELECT job FROM jobs", -1, &statement, nil) == SQLITE_OK else { throw storageError }
        var jobs: [Recording] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_DONE: return jobs
            case SQLITE_ROW:
                guard let pointer = sqlite3_column_blob(statement, 0) else { throw storageError }
                let data = Data(bytes: pointer, count: Int(sqlite3_column_bytes(statement, 0)))
                jobs.append(try JSONDecoder().decode(Recording.self, from: data))
            default: throw storageError
            }
        }
    }

    static func media(_ job: Recording, file: String, directory: URL) throws -> RecorderReply {
        guard job.playable, !job.id.contains("/"),
              file == "index.m3u8" || RecordingFiles.sourceSequence(in: file) != nil else {
            throw RecorderIssue.unavailable
        }
        let url = directory.appendingPathComponent(job.id).appendingPathComponent(file)
        guard let data = try? Data(contentsOf: url) else { throw RecorderIssue.unavailable }
        return RecorderReply(data: data)
    }

    // Stage on the same volume. The remaining SQLite row determines whether a
    // restart restores the folder or finishes a previously committed deletion.
    func recoverDeletions(remaining: Set<String>) throws {
        let files = FileManager.default
        let prefix = ".deleting-"
        for name in try files.contentsOfDirectory(atPath: directory.path) where name.hasPrefix(prefix) {
            let id = String(name.dropFirst(prefix.count))
            guard id.range(of: #"^[a-f0-9]{64}-xc:[0-9]+-[0-9]+$"#, options: .regularExpression) != nil else { continue }
            let staged = directory.appendingPathComponent(name)
            if remaining.contains(id) {
                let original = directory.appendingPathComponent(id)
                if !files.fileExists(atPath: original.path) { try files.moveItem(at: staged, to: original) }
            } else {
                try? files.removeItem(at: staged)
            }
        }
    }

    func delete(_ job: Recording) throws {
        guard job.playable, !job.id.contains("/"), !job.id.contains("\0") else { throw RecorderIssue.unavailable }
        let files = FileManager.default
        let original = directory.appendingPathComponent(job.id)
        let staged = directory.appendingPathComponent(".deleting-" + job.id)
        let hasFiles = files.fileExists(atPath: original.path)
        if hasFiles { try files.moveItem(at: original, to: staged) }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "DELETE FROM jobs WHERE id=?", -1, &statement, nil) == SQLITE_OK,
              sqlite3_bind_text(statement, 1, job.id, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_DONE, sqlite3_changes(db) == 1 else {
            if hasFiles { try files.moveItem(at: staged, to: original) }
            throw storageError
        }
        if hasFiles { try? files.removeItem(at: staged) }
    }

    func save(_ job: Recording) throws {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        let sql = "INSERT OR REPLACE INTO jobs(id,job) VALUES (?,?)"
        let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK,
              sqlite3_bind_text(statement, 1, job.id, -1, copy) == SQLITE_OK,
              try JSONEncoder().encode(job).withUnsafeBytes({
                  sqlite3_bind_blob(statement, 2, $0.baseAddress, Int32($0.count), copy)
              }) == SQLITE_OK, sqlite3_step(statement) == SQLITE_DONE else { throw storageError }
    }
}

actor RecorderService {
    typealias Resolve = (Recording) async throws -> XCAccount
    private let store: RecordingStore
    private var jobs: [String: Recording]
    private let resolve: Resolve
    private var task: Task<Void, Never>?
    private var current: String?
    private let tool: URL
    private let availableSpace: @Sendable (URL) throws -> Int64
    private var converting: String?
    private var worker: Task<Void, Never>?
    private var now: Int64 { Int64(Date.now.timeIntervalSince1970) }

    static func provider(_ job: Recording) async throws -> XCAccount {
        guard let account = try XCKeychain.load(), account.recordingProvider == job.provider else {
            throw RecorderIssue("Sign in to the same provider on the Mac.")
        }
        let catalogue = try await GuideStore.provider(for: account).catalogue()
        guard catalogue.channels.contains(where: { $0.id == job.channel }) else {
            throw RecorderIssue("Enable this channel on the Mac first.")
        }
        return account
    }

    init(directory: URL, tool: URL = RecordingMP4.executable,
         availableSpace: @escaping @Sendable (URL) throws -> Int64 = { try RecordingMP4.capacity($0) },
         resolve: @escaping Resolve = RecorderService.provider) throws {
        store = try RecordingStore(directory: directory)
        jobs = Dictionary(uniqueKeysWithValues: try store.load().map { ($0.id, $0) })
        try store.recoverDeletions(remaining: Set(jobs.keys))
        self.resolve = resolve
        self.tool = tool
        self.availableSpace = availableSpace
        for var job in jobs.values where job.output != nil {
            let url = try RecordingMP4.url(job, in: directory)
            let folder = url.deletingLastPathComponent()
            if job.status == .cancelled, job.output?.bytes == nil,
               FileManager.default.fileExists(atPath: folder.appendingPathComponent("index.m3u8").path),
               let count = try? RecordingFiles(directory: folder).count, count > job.segments {
                job.segments = count
                try store.save(job)
                jobs[job.id] = job
            }
            let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            let published = size != nil && size.map(Int64.init) == job.output?.bytes
            try? RecordingMP4.cleanup(url.deletingLastPathComponent(), fragments: published)
        }
    }

    private func save(_ job: Recording) throws {
        try store.save(job)
        jobs[job.id] = job
    }

    func handle(_ request: RecorderRequest) async -> RecorderReply {
        do {
            var failed: [String] = []
            switch request {
            case .list: break
            case .schedule(let input):
                guard input.start > 0, input.start < input.end, input.end < Int64.max - 120,
                      input.end - input.start <= 86400, input.channel.hasPrefix("xc:"),
                      Int(input.channel.dropFirst(3)) != nil, input.title.count <= 1024 else {
                    throw RecorderIssue("Invalid programme.")
                }
                if jobs[input.id]?.active == true { break }
                _ = try await resolve(input)
                if let existing = jobs[input.id], existing.status != .cancelled || existing.playable { break }
                guard current != input.id, converting != input.id else { throw RecorderIssue.unavailable }
                guard input.end > now else { throw RecorderIssue("Programme has ended.") }
                guard !jobs.values.contains(where: { $0.active && $0.from < input.until && input.from < $0.until }) else {
                    throw RecorderIssue("Another recording overlaps, including the two-minute padding.")
                }
                try LiveCapture.space(at: store.directory, seconds: input.until - max(input.from, now))
                var job = input
                job.output = nil
                job.segments = 0
                job.status = .scheduled
                job.reason = nil
                try save(job)
            case .cancel(let id):
                guard var job = jobs[id], job.active else { throw RecorderIssue.unavailable }
                job.status = .cancelled
                try save(job)
                if current == id { task?.cancel() }
            case .delete(let ids):
                for id in Set(ids) {
                    guard let job = jobs[id], job.playable, current != id else {
                        failed.append(id)
                        continue
                    }
                    do {
                        if converting == id { worker?.cancel() }
                        try store.delete(job)
                        jobs.removeValue(forKey: id)
                    } catch { failed.append(id) }
                }
            case .mp4(let id, let offset, let count):
                guard let job = jobs[id], job.playable else { throw RecorderIssue.unavailable }
                let data = try RecordingMP4.chunk(job, in: store.directory, offset: offset, count: count)
                return RecorderReply(data: data)
            case .media(let id, let file):
                guard let job = jobs[id] else { throw RecorderIssue.unavailable }
                return try RecordingStore.media(job, file: file, directory: store.directory)
            }
            return RecorderReply(jobs: jobs.values.sorted { $0.start > $1.start }, supportsDelete: true, failedIDs: failed)
        } catch {
            return RecorderReply(error: (error as? RecorderIssue)?.message ?? "Check the provider and saved channels on the Mac.")
        }
    }

    func tick() throws {
        guard current == nil else { return }
        for var job in jobs.values.filter(\.active).sorted(by: { $0.start < $1.start }) where job.from <= now {
            let folder = store.directory.appendingPathComponent(job.id)
            if job.status == .recording {
                job.segments = try RecordingFiles(directory: folder).count
            }
            if job.until <= now || (job.status == .scheduled && job.end <= now) {
                job.status = job.segments > 0 ? .partial : .missed
                job.reason = "Mac recorder was unavailable."
                try save(job)
                continue
            }
            if job.status == .recording || now > job.start + 1 { job.reason = "Recording started late or resumed." }
            worker?.cancel()
            if job.status == .scheduled { job.output = RecordingMP4.output(for: job) }
            job.status = .recording
            try save(job)
            current = job.id
            task = Task { await capture(job, folder: folder) }
            return
        }
        startNextConversion()
    }

    private func startNextConversion() {
        guard worker == nil, current == nil,
              !jobs.values.contains(where: { $0.active && $0.from <= now + 30 }),
              let job = jobs.values.filter({ $0.finalising && ($0.output?.retryAt ?? 0) <= now })
                .min(by: { $0.start < $1.start }) else { return }
        converting = job.id
        worker = Task(priority: .utility) { await finalise(job) }
    }

    private func finalise(_ job: Recording) async {
        let root = store.directory
        let folder = root.appendingPathComponent(job.id)
        let temporary = folder.appendingPathComponent(".remux-" + UUID().uuidString + ".mp4")
        defer {
            try? FileManager.default.removeItem(at: temporary)
            converting = nil
            worker = nil
        }
        do {
            let size = try await RecordingMP4.prepare(job, in: root, tool: tool, temporary: temporary,
                                                      availableSpace: availableSpace)
            try Task.checkCancellation()
            guard var latest = jobs[job.id], latest.finalising else { return }
            let url = try RecordingMP4.url(job, in: root)
            if FileManager.default.fileExists(atPath: temporary.path) {
                try FileManager.default.moveItem(at: temporary, to: url)
            }
            latest.output?.bytes = size
            latest.output?.retryAt = nil
            try save(latest)
            // SQLite points at the verified file before removing any source data.
            try? RecordingMP4.cleanup(folder, fragments: true)
        } catch {
            guard !Task.isCancelled, var latest = jobs[job.id], latest.finalising,
                  var output = latest.output else { return }
            if (error as? RecorderIssue)?.message == RecordingMP4.noSpace.message {
                output.retryAt = now + 300
            } else {
                output.attempts += 1
                if output.attempts >= 3 { output.failure = RecordingMP4.invalid.message }
                else { output.retryAt = now + Int64(30 * output.attempts) }
            }
            latest.output = output
            do { try save(latest) } catch { NSLog("Could not persist MP4 retry state") }
        }
    }

    private func capture(_ job: Recording, folder: URL) async {
        let power = ProcessInfo.processInfo.beginActivity(options: [.idleSystemSleepDisabled, .userInitiated],
                                                          reason: "Recording a scheduled programme")
        defer {
            ProcessInfo.processInfo.endActivity(power)
            current = nil
            task = nil
        }
        var issue = job.reason
        do {
            let account = try await resolve(job)
            try Task.checkCancellation()
            guard let stream = Int(job.channel.dropFirst(3)) else { throw LivePlaylist.unsupported }
            let capture = LiveCapture(account: account, streamID: stream, directory: folder,
                                      programmeStart: job.start, until: job.until)
            if let warning = try await capture.run(progress: { count in
                try Task.checkCancellation()
                guard var latest = self.jobs[job.id], latest.status == .recording else { throw CancellationError() }
                latest.segments = count
                try self.save(latest)
            }) { issue = warning }
        } catch {
            issue = (error as? RecorderIssue)?.message ?? "Capture stopped. Check Mac storage and connection."
        }
        guard var result = jobs[job.id] else { return }
        // Cancellation can land after an atomic manifest update but before its
        // progress callback. Use the final on-disk clip count in that window.
        if let count = try? RecordingFiles(directory: folder).count { result.segments = count }
        if result.status == .cancelled {
            do { try save(result) } catch { NSLog("Could not persist cancelled recording progress") }
            return
        }
        guard result.status == .recording else { return }
        result.reason = issue
        result.status = result.segments == 0 ? .failed : (issue == nil ? .completed : .partial)
        do { try save(result) } catch { NSLog("Frequency could not persist the final recording state.") }
    }

    func serve(_ link: RecorderLink) async throws {
        let listener = try NWListener(using: link.parameters)
        listener.service = NWListener.Service(name: link.service, type: RecorderLink.type)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            Task {
                let timeout = Task {
                    try await Task.sleep(for: .seconds(20))
                    connection.cancel()
                }
                defer { timeout.cancel(); connection.cancel() }
                guard let request: RecorderRequest = try? await connection.frame(limit: 8192) else { return }
                try? await connection.sendFrame(self.handle(request))
            }
        }
        listener.start(queue: .global())
        defer { listener.cancel() }
        while !Task.isCancelled {
            switch listener.state {
            case .failed, .cancelled: throw RecorderIssue.offline
            default: break
            }
            do { try tick() } catch { NSLog("Frequency recording database unavailable.") }
            try await Task.sleep(for: .seconds(1))
        }
    }
}
#endif
