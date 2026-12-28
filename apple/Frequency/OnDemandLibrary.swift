import Foundation
import SQLite3
import Observation

// One database per portal and user. Changing the live channel filter must not
// reset the video library. No password or playback URL enters the cache.
actor LibraryCache {
    private let file: URL

    init(account: XCAccount, directory: URL = .cachesDirectory) {
        file = directory.appendingPathComponent("vod-\(account.selectingCategory(nil).cacheKey).sqlite")
    }

    private func statement<T>(_ sql: String, key: String, body: (OpaquePointer) throws -> T) throws -> T {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open(file.path, &db) == SQLITE_OK,
              sqlite3_exec(db, "CREATE TABLE IF NOT EXISTS library (id TEXT PRIMARY KEY, value BLOB)", nil, nil, nil) == SQLITE_OK
        else { throw XCError.invalidResponse }
        var query: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &query, nil) == SQLITE_OK, let query else { throw XCError.invalidResponse }
        defer { sqlite3_finalize(query) }
        sqlite3_bind_text(query, 1, key, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        return try body(query)
    }

    func read<T: Decodable & Sendable>(_ type: T.Type, key: String) -> T? {
        try? statement("SELECT value FROM library WHERE id=?", key: key) { query in
            guard sqlite3_step(query) == SQLITE_ROW, let bytes = sqlite3_column_blob(query, 0) else { return nil }
            let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(query, 0)))
            return try JSONDecoder().decode(type, from: data)
        }
    }

    func write<T: Encodable & Sendable>(_ value: T, key: String) throws {
        try Task.checkCancellation()
        let data = try JSONEncoder().encode(value)
        try statement("INSERT OR REPLACE INTO library VALUES (?,?)", key: key) { query in
            try data.withUnsafeBytes { buffer in
                sqlite3_bind_blob(query, 2, buffer.baseAddress, Int32(buffer.count), nil)
                guard sqlite3_step(query) == SQLITE_DONE else { throw XCError.invalidResponse }
            }
        }
    }
}

struct WatchMark: Codable {
    let titleID: String
    let seconds: Double
    let duration: Double
    let completed: Bool
    let updated: Date
    var fraction: Double { completed ? 1 : (duration > 0 ? min(1, seconds / duration) : 0) }
}

@MainActor @Observable
final class OnDemandLibrary {
    let client: XCClient
    let cache: LibraryCache
    private let defaults: UserDefaults
    private let prefix: String
    private(set) var categories: [LibraryKind: [LibraryCategory]] = [:]
    private(set) var titles: [String: [LibraryTitle]] = [:]
    private(set) var selected: Set<String>
    private(set) var configured: Bool
    private(set) var marks: [String: WatchMark]
    var errors: [LibraryKind: String] = [:]
    var loading: Set<LibraryKind> = []
    var cacheWarning = false

    init(account: XCAccount, defaults: UserDefaults = XCLineupStore.preferences) {
        client = XCClient(account: account)
        cache = LibraryCache(account: account)
        self.defaults = defaults
        let key = "frequency.vod.\(account.selectingCategory(nil).cacheKey)."
        prefix = key
        let saved = defaults.stringArray(forKey: key + "categories")
        selected = Set(saved ?? [])
        configured = saved != nil
        marks = defaults.data(forKey: key + "progress").flatMap {
            try? JSONDecoder().decode([String: WatchMark].self, from: $0)
        } ?? [:]
    }

    func configure(_ selection: Set<String>) {
        selected = selection
        configured = true
        defaults.set(Array(selection), forKey: prefix + "categories")
        titles = titles.filter { selection.contains($0.key) }
    }

    func save(title: LibraryTitle, video: LibraryVideo, position: Double, duration: Double, ended: Bool) {
        guard position.isFinite, duration.isFinite, ended || position > 0 else { return }
        let done = ended || (duration > 0 && position >= duration * 0.95)
        marks[video.id] = WatchMark(titleID: title.id, seconds: max(0, position),
                                    duration: max(0, duration), completed: done, updated: Date())
        if let data = try? JSONEncoder().encode(marks) { defaults.set(data, forKey: prefix + "progress") }
    }

    var latest: [String: WatchMark] {
        // Match the episode offered by Resume, even after finishing another episode.
        Dictionary(marks.values.map { ($0.titleID, $0) }) { first, second in
            if first.completed != second.completed { return first.completed ? second : first }
            return first.updated > second.updated ? first : second
        }
    }

    func preferredSection(_ current: LibraryKind) -> LibraryKind {
        if !enabled(current).isEmpty { return current }
        return LibraryKind.allCases.first { !enabled($0).isEmpty }
            ?? LibraryKind.allCases.first { categories[$0]?.isEmpty == false } ?? current
    }

    func enabled(_ kind: LibraryKind) -> [LibraryCategory] {
        (categories[kind] ?? []).filter { selected.contains($0.id) }
    }

    func library(_ kind: LibraryKind) -> [LibraryTitle] {
        var seen = Set<String>()
        return enabled(kind).flatMap { titles[$0.id] ?? [] }.filter { seen.insert($0.id).inserted }
    }

    func loadCategories(_ kind: LibraryKind) async {
        let key = "categories.\(kind.rawValue)"
        loading.insert(kind)
        defer { loading.remove(kind) }
        errors[kind] = nil
        if categories[kind] == nil { categories[kind] = await cache.read([LibraryCategory].self, key: key) }
        do {
            let result = try await client.libraryCategories(kind)
            try Task.checkCancellation()
            categories[kind] = result
            do { try await cache.write(result, key: key) } catch { cacheWarning = true }
        } catch {
            if !Task.isCancelled { errors[kind] = "Couldn’t refresh \(kind.label)." }
        }
    }

    func refresh(_ kind: LibraryKind) async {
        let groups = enabled(kind)
        loading.insert(kind)
        defer { loading.remove(kind) }
        for group in groups where titles[group.id] == nil {
            guard !Task.isCancelled else { return }
            titles[group.id] = await cache.read([LibraryTitle].self, key: group.id)
        }
        for group in groups {
            guard !Task.isCancelled else { return }
            do {
                let result = try await client.libraryTitles(group)
                try Task.checkCancellation()
                guard selected.contains(group.id) else { return }
                titles[group.id] = result
                do { try await cache.write(result, key: group.id) } catch { cacheWarning = true }
            } catch {
                if !Task.isCancelled { errors[kind] = "Some \(kind.label) categories couldn’t refresh." }
            }
        }
    }
}
