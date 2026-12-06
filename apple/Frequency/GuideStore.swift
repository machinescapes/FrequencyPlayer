import Foundation
import SQLite3

struct Channel: Identifiable, Hashable, Sendable {
    let ordinal: Int
    let id: String
    let title: String
    let category: String
    let hasGuide: Bool

    var callSign: String {
        let words = title.split(separator: " ").prefix(3)
        if words.count == 1 { return String(title.prefix(4)).uppercased() }
        return words.map { word in
            word == "BBC" || word == "ITV" ? String(word) : String(word.prefix(1)).uppercased()
        }.joined(separator: " ")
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

struct Catalogue: Sendable {
    let channels: [Channel]
    let snapshot: Int64
}

struct GuideWindow: Equatable, Sendable {
    let rows: Range<Int>
    let start: Int64
    let end: Int64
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

    init(fixture: URL? = Bundle.main.url(forResource: "UK", withExtension: "sqlite")) {
        self.fixture = fixture
    }

    func catalogue() throws -> Catalogue {
        try withDatabase { db in
            let channels = try query(db, """
                SELECT ordinal, id, title, category, guide_id IS NOT NULL
                FROM channel ORDER BY ordinal
                """) { row in
                    Channel(ordinal: Int(sqlite3_column_int64(row, 0)),
                            id: text(row, 1), title: text(row, 2),
                            category: text(row, 3), hasGuide: sqlite3_column_int(row, 4) != 0)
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

    func streams(for channelID: String) throws -> [URL] {
        try withDatabase { db in
            try query(db, "SELECT url FROM channel_stream WHERE channel_id = ? ORDER BY priority",
                      textBinding: channelID) { row in
                URL(string: text(row, 0))
            }.compactMap { $0 }
        }
    }

    func listings(in window: GuideWindow) throws -> [String: [Programme]] {
        try Task.checkCancellation()
        return try withDatabase { db in
            let programmes = try query(db, """
                SELECT c.id, p.start, p.end, p.title, p.summary
                FROM channel c
                JOIN programme p
                  ON p.source = 'freeview' AND p.channel = c.guide_id
                WHERE c.ordinal >= ? AND c.ordinal < ? AND p.start < ? AND p.end > ?
                ORDER BY c.ordinal, p.start
                """, bindings: [Int64(window.rows.lowerBound), Int64(window.rows.upperBound),
                                 window.end, window.start]) { row in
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

    init(snapshot: Int64, current: Date = .now) {
        let liveClock = Int64(current.timeIntervalSince1970)
        // Keep the frozen review build useful after its sample week has passed.
        // Replay its captured date using the review device's current UK time of day.
        let demoClock: Int64
        if abs(liveClock - snapshot) < 86400 {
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
