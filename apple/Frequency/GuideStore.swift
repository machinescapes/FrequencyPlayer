import Foundation
import SQLite3

struct Channel: Identifiable, Hashable, Sendable {
    let ordinal: Int
    let id: String
    let title: String
    let category: String
    let hasGuide: Bool
    var logoURL: URL? = nil

    var callSign: String {
        let words = title.split(separator: " ").prefix(3)
        if words.count == 1 { return String(title.prefix(4)).uppercased() }
        return words.map { word in
            word == "BBC" || word == "ITV" ? String(word) : String(word.prefix(1)).uppercased()
        }.joined(separator: " ")
    }
}

extension Array where Element == Channel {
    func ordered(by ids: [String]) -> Self {
        guard !ids.isEmpty else { return self }
        var remaining = Dictionary(uniqueKeysWithValues: map { ($0.id, $0) })
        let ranked = ids.compactMap { remaining.removeValue(forKey: $0) }
        return ranked + filter { remaining[$0.id] != nil }
    }
}

struct Programme: Identifiable, Hashable, Sendable {
    let channelID: String
    let start: Int64
    let end: Int64
    let title: String
    let summary: String

    var id: String { "\(channelID):\(start)" }

    var timeRange: String {
        let start = Date(timeIntervalSince1970: TimeInterval(start))
        let end = Date(timeIntervalSince1970: TimeInterval(end))
        return "\(start.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))"
    }
}

enum ChannelFilter: Hashable, Sendable {
    case all, favourites, category(String)

    func includes(_ channel: Channel, favourites: Set<String>) -> Bool {
        switch self {
        case .all: true
        case .favourites: favourites.contains(channel.id)
        case .category(let name): channel.category == name
        }
    }

    func channels(in catalogue: Catalogue, favourites: Set<String>, favouriteOrder: [String] = []) -> [Channel] {
        if self == .all { return catalogue.channels }
        let matches = catalogue.channels.filter { includes($0, favourites: favourites) }
        return self == .favourites ? matches.ordered(by: favouriteOrder) : matches
    }
}

struct Catalogue: Sendable {
    let channels: [Channel]
    let snapshot: Int64

    var categoryNames: [String] {
        Set(channels.map(\.category).filter { !$0.isEmpty }).sorted()
    }
}

struct GuideWindow: Equatable, Sendable {
    let rows: Range<Int>
    let start: Int64
    let end: Int64
}

struct ChannelStream: Sendable {
    let url: URL
    var userAgent: String? = nil
}

enum GuideError: LocalizedError {
    case missingFixture
    case database(String)

    var errorDescription: String? {
        switch self {
        case .missingFixture: "The UK design fixture could not be found."
        case .database(let message): message
        }
    }
}

actor GuideStore {
    private let fixture: URL?
    private let account: XCAccount?
    private var lastShortGuide: (channelID: String, fetched: Date, programmes: [Programme])?

    init(fixture: URL? = Bundle.main.url(forResource: "UK", withExtension: "sqlite"), account: XCAccount? = nil) {
        self.fixture = fixture
        self.account = account
    }

    static func provider(for account: XCAccount) throws -> GuideStore {
        let directory = try FileManager.default.url(for: .cachesDirectory, in: .userDomainMask,
                                                    appropriateFor: nil, create: true)
            .appendingPathComponent("Frequency", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return GuideStore(fixture: directory.appendingPathComponent("xc-\(account.cacheKey).sqlite"), account: account)
    }

    func installProvider(channels: [XCChannel], guide: URL?) throws {
        guard let fixture, account != nil else { throw XCError.invalidResponse }
        try Task.checkCancellation()
        let staging = fixture.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".sqlite")
        defer { try? FileManager.default.removeItem(at: staging) }
        try buildProvider(at: staging, channels: channels, guide: guide, previous: fixture)
        try Task.checkCancellation()
        if FileManager.default.fileExists(atPath: fixture.path) {
            _ = try FileManager.default.replaceItemAt(fixture, withItemAt: staging)
        } else {
            try FileManager.default.moveItem(at: staging, to: fixture)
        }
    }

    private func buildProvider(at url: URL, channels: [XCChannel], guide: URL?, previous: URL) throws {
        var connection: OpaquePointer?
        let status = sqlite3_open_v2(url.path, &connection, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil)
        defer { sqlite3_close(connection) }
        guard status == SQLITE_OK, let db = connection else { throw XCError.invalidResponse }
        try execute(db, """
            CREATE TABLE metadata(key TEXT PRIMARY KEY, value INTEGER NOT NULL);
            CREATE TABLE channel(ordinal INTEGER PRIMARY KEY, id TEXT UNIQUE NOT NULL,
                                 title TEXT NOT NULL, category TEXT NOT NULL, guide_id TEXT, logo_url TEXT);
            CREATE TABLE programme(source TEXT NOT NULL, channel TEXT NOT NULL, start INTEGER NOT NULL,
                                   end INTEGER NOT NULL, title TEXT NOT NULL, summary TEXT NOT NULL,
                                   PRIMARY KEY(source, channel, start)) WITHOUT ROWID;
            BEGIN;
            """)
        let insertChannel = try prepare(db, "INSERT INTO channel VALUES (?, ?, ?, ?, ?, ?)")
        defer { sqlite3_finalize(insertChannel) }
        for (index, channel) in channels.enumerated() {
            try Task.checkCancellation()
            sqlite3_bind_int64(insertChannel, 1, Int64(index))
            bind("xc:\(channel.id)", to: insertChannel, at: 2)
            bind(channel.name, to: insertChannel, at: 3)
            bind(channel.category, to: insertChannel, at: 4)
            bind(channel.guideID, to: insertChannel, at: 5)
            bind(channel.logoURL?.absoluteString, to: insertChannel, at: 6)
            try run(insertChannel)
        }
        let snapshot = Int64(Date.now.timeIntervalSince1970)
        try execute(db, "INSERT INTO metadata VALUES ('snapshot', \(snapshot))")
        if let guide {
            try execute(db, "SAVEPOINT guide")
            do {
                let listing = try prepare(db, "INSERT OR IGNORE INTO programme VALUES ('xc', ?, ?, ?, ?, ?)")
                defer { sqlite3_finalize(listing) }
                let parser = XCGuideParser(channels: Set(channels.compactMap(\.guideID))) { programme in
                    self.bind(programme.channel, to: listing, at: 1)
                    sqlite3_bind_int64(listing, 2, programme.start)
                    sqlite3_bind_int64(listing, 3, programme.end)
                    self.bind(programme.title, to: listing, at: 4)
                    self.bind(programme.summary, to: listing, at: 5)
                    try self.run(listing)
                }
                try parser.parse(guide)
                try execute(db, "RELEASE guide; COMMIT;")
                return
            } catch {
                try Task.checkCancellation()
                try execute(db, "ROLLBACK TO guide; RELEASE guide;")
            }
        }
        if FileManager.default.fileExists(atPath: previous.path) {
            let attach = try prepare(db, "ATTACH DATABASE ? AS previous")
            defer { sqlite3_finalize(attach) }
            bind(previous.path, to: attach, at: 1)
            try run(attach)
            try execute(db, "INSERT INTO programme SELECT * FROM previous.programme")
        }
        try execute(db, "COMMIT")
    }

    private func execute(_ db: OpaquePointer, _ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw GuideError.database("Frequency could not save the provider guide.")
        }
    }

    private func prepare(_ db: OpaquePointer, _ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw GuideError.database("Frequency could not write the provider guide.")
        }
        return statement
    }

    private func bind(_ value: String?, to statement: OpaquePointer, at index: Int32) {
        if let value {
            value.withCString {
                _ = sqlite3_bind_text(statement, index, $0, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            }
        } else {
            sqlite3_bind_null(statement, index)
        }
    }

    private func run(_ statement: OpaquePointer) throws {
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw GuideError.database("Frequency could not import the provider data.")
        }
        sqlite3_reset(statement)
        sqlite3_clear_bindings(statement)
    }

    func catalogue() throws -> Catalogue {
        try withDatabase { db in
            let columns = try query(db, "PRAGMA table_info(channel)") { text($0, 1) }
            let logoColumn = columns.contains("logo_url") ? "logo_url" : "NULL"
            let channels = try query(db, """
                SELECT ordinal, id, title, category, guide_id IS NOT NULL, \(logoColumn)
                FROM channel ORDER BY ordinal
                """) { row in
                    Channel(ordinal: Int(sqlite3_column_int64(row, 0)),
                            id: text(row, 1), title: text(row, 2),
                            category: text(row, 3), hasGuide: sqlite3_column_int(row, 4) != 0,
                            logoURL: ChannelArtworkURL.parse(text(row, 5)))
                }
            let epochs = try query(db, "SELECT value FROM metadata WHERE key = 'snapshot'") {
                sqlite3_column_int64($0, 0)
            }
            guard let snapshot = epochs.first, !channels.isEmpty else {
                throw GuideError.database("The UK design fixture is empty.")
            }
            return Catalogue(channels: channels, snapshot: snapshot)
        }
    }

    func streams(for channelID: String) throws -> [ChannelStream] {
        if let account, channelID.hasPrefix("xc:"), let id = Int(channelID.dropFirst(3)) {
            return account.streamURLs(id: id).map { ChannelStream(url: $0, userAgent: account.effectiveUserAgent) }
        }
        return try withDatabase { db in
            try query(db, "SELECT url FROM channel_stream WHERE channel_id = ? ORDER BY priority",
                      textBinding: channelID) { row in
                URL(string: text(row, 0))
            }.compactMap { $0 }.map { ChannelStream(url: $0) }
        }
    }

    func previewListings(for channel: Channel, now: Int64) async throws -> [Programme] {
        let window = GuideWindow(rows: channel.ordinal..<(channel.ordinal + 1), start: now, end: now + 21600)
        let cached = try listings(in: window)[channel.id] ?? []
        guard !cached.contains(where: { $0.start <= now && now < $0.end }), let account,
              channel.id.hasPrefix("xc:"), let streamID = Int(channel.id.dropFirst(3)) else { return cached }
        if let recent = lastShortGuide, recent.channelID == channel.id, Date.now.timeIntervalSince(recent.fetched) < 300 {
            return recent.programmes
        }
        try await Task.sleep(for: .milliseconds(400))
        let short = try await XCClient(account: account).shortGuide(channelID: channel.id, streamID: streamID)
        try Task.checkCancellation()
        lastShortGuide = (channel.id, .now, short)
        return short.isEmpty ? cached : short
    }

    func listings(in window: GuideWindow, ordinals: [Int]? = nil) throws -> [String: [Programme]] {
        try Task.checkCancellation()
        let predicate: String
        let rowBindings: [Int64]
        if let ordinals {
            guard !ordinals.isEmpty else { return [:] }
            predicate = "c.ordinal IN (\(ordinals.map { _ in "?" }.joined(separator: ",")))"
            rowBindings = ordinals.map(Int64.init)
        } else {
            predicate = "c.ordinal >= ? AND c.ordinal < ?"
            rowBindings = [Int64(window.rows.lowerBound), Int64(window.rows.upperBound)]
        }
        return try withDatabase { db in
            let programmes = try query(db, """
                SELECT c.id, p.start, p.end, p.title, p.summary
                FROM channel c
                JOIN programme p
                  ON p.source = '\(account == nil ? "freeview" : "xc")' AND p.channel = c.guide_id
                WHERE \(predicate) AND p.start < ? AND p.end > ?
                ORDER BY c.ordinal, p.start
                """, bindings: rowBindings + [window.end, window.start]) { row in
                    Programme(channelID: text(row, 0), start: sqlite3_column_int64(row, 1),
                              end: sqlite3_column_int64(row, 2), title: text(row, 3),
                              summary: text(row, 4))
                }
            return Dictionary(grouping: programmes, by: \.channelID)
        }
    }

    private func withDatabase<T>(_ body: (OpaquePointer) throws -> T) throws -> T {
        guard let fixture else { throw GuideError.missingFixture }
        var connection: OpaquePointer?
        let result = sqlite3_open_v2(fixture.path, &connection, SQLITE_OPEN_READONLY, nil)
        defer { sqlite3_close(connection) }
        guard result == SQLITE_OK, let connection else {
            throw GuideError.database("Could not open the UK design fixture.")
        }
        sqlite3_exec(connection, "PRAGMA cache_size=-512", nil, nil, nil)
        return try body(connection)
    }

    private func query<T>(
        _ db: OpaquePointer, _ sql: String, bindings: [Int64] = [], textBinding: String? = nil,
        decode: (OpaquePointer) -> T
    ) throws -> [T] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw GuideError.database(String(cString: sqlite3_errmsg(db)))
        }
        if let textBinding {
            textBinding.withCString {
                _ = sqlite3_bind_text(statement, 1, $0, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            }
        }
        for (offset, value) in bindings.enumerated() {
            sqlite3_bind_int64(statement, Int32(offset + 1), value)
        }

        var rows: [T] = []
        while true {
            try Task.checkCancellation()
            switch sqlite3_step(statement) {
            case SQLITE_ROW: rows.append(decode(statement))
            case SQLITE_DONE: return rows
            default: throw GuideError.database(String(cString: sqlite3_errmsg(db)))
            }
        }
    }

    private func text(_ row: OpaquePointer, _ column: Int32) -> String {
        guard let value = sqlite3_column_text(row, column) else { return "" }
        return String(cString: value)
    }
}

struct GuideTime {
    let start: Int64
    let end: Int64
    let now: Int64

    init(snapshot: Int64, current: Date = .now, live: Bool = false) {
        let liveClock = Int64(current.timeIntervalSince1970)
        // Keep the frozen review build useful after its sample week has passed.
        // Replay its captured date using the review device's current UK time of day.
        let demoClock: Int64
        if live || abs(liveClock - snapshot) < 86400 {
            demoClock = liveClock
        } else {
            var calendar = Calendar(identifier: .gregorian)
            if let uk = TimeZone(identifier: "Europe/London") { calendar.timeZone = uk }
            let time = calendar.dateComponents([.hour, .minute, .second], from: current)
            let date = Date(timeIntervalSince1970: TimeInterval(snapshot))
            let clock = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0,
                                      second: time.second ?? 0, of: date) ?? date
            demoClock = Int64(clock.timeIntervalSince1970)
        }
        now = demoClock
        start = demoClock / 1800 * 1800 - 21600
        end = start + 86400 * 2
    }
}
