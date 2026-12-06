import Foundation

struct XCLineup: Codable, Equatable {
    struct Group: Codable, Equatable, Identifiable {
        let id: String
        var name: String
        // nil includes the whole current and future group, except explicitly removed channels.
        var included: Set<Int>?
        var excluded: Set<Int> = []

        func contains(_ streamID: Int) -> Bool {
            (included?.contains(streamID) ?? true) && !excluded.contains(streamID)
        }
    }

    let version: Int
    let portal: URL
    let username: String
    let userAgent: String?
    var groups: [Group] = []
    var order: [Int] = []
    var updatedAt: Date = .now

    init(account: XCAccount) {
        version = 1
        portal = account.portal
        username = account.username
        userAgent = account.userAgent
    }

    func matches(_ account: XCAccount) -> Bool {
        portal == account.portal && username == account.username
    }

    mutating func setGroup(_ group: Group, streams: [Int]) {
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            if group.included?.isEmpty == true { groups.remove(at: index) }
            else { groups[index] = group }
        } else if group.included?.isEmpty != true {
            groups.append(group)
        }
        let groupIDs = Set(streams)
        order.removeAll { id in groupIDs.contains(id) && !group.contains(id) }
        let existing = Set(order)
        order.append(contentsOf: streams.filter { group.contains($0) && !existing.contains($0) })
    }

    mutating func remove(_ id: Int) {
        order.removeAll { $0 == id }
        for index in groups.indices {
            if groups[index].included != nil { groups[index].included?.remove(id) }
            else { groups[index].excluded.insert(id) }
        }
        groups.removeAll { $0.included?.isEmpty == true }
    }

    func resolve(with account: XCAccount) async throws -> [XCChannel] {
        guard matches(account) else { throw XCLineupError.differentAccount }
        var result: [XCChannel] = []
        var seen = Set<Int>()
        for group in groups {
            try Task.checkCancellation()
            let source = XCClient(account: account.selectingCategory(group.id.isEmpty ? nil : group.id))
            for var channel in try await source.channels() where group.contains(channel.id) {
                guard seen.insert(channel.id).inserted else { continue }
                channel.category = group.name
                result.append(channel)
                guard result.count <= 20_000 else { throw XCError.response(.channels, .tooLarge) }
            }
        }
        guard !result.isEmpty else { throw XCLineupError.empty }
        let byID = Dictionary(uniqueKeysWithValues: result.map { ($0.id, $0) })
        let ordered = Set(order)
        return order.compactMap { byID[$0] } + result.filter { !ordered.contains($0.id) }
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> XCLineup {
        guard data.count <= 2_000_000 else { throw XCLineupError.invalid }
        let setup = try JSONDecoder().decode(Self.self, from: data)
        guard setup.version == 1, setup.groups.count <= 500, setup.order.count <= 20_000,
              Set(setup.order).count == setup.order.count, setup.order.allSatisfy({ $0 > 0 }),
              Set(setup.groups.map(\.id)).count == setup.groups.count,
              setup.groups.allSatisfy({ $0.id.count <= 128 && $0.name.count <= 256
                  && $0.excluded.count <= 20_000 && ($0.included?.count ?? 0) <= 20_000 }),
              let validated = try? XCAccount(portal: setup.portal.absoluteString, username: setup.username,
                                             password: "validation", userAgent: setup.userAgent),
              validated.portal == setup.portal else { throw XCLineupError.invalid }
        return setup
    }
}

enum XCLineupError: LocalizedError {
    case invalid, differentAccount, empty, unavailableFile, newerSetup

    var errorDescription: String? {
        switch self {
        case .invalid: "Choose a valid Frequency setup file."
        case .differentAccount: "This setup belongs to a different portal or username."
        case .empty: "Choose at least one channel to save."
        case .unavailableFile: "Frequency could not access the setup file."
        case .newerSetup: "The shared folder has a newer setup. Sync to load it before saving here."
        }
    }
}

enum XCLineupStore {
    private static let key = "frequency.xc.lineup"

    static func load(for account: XCAccount) -> XCLineup? {
        guard let data = UserDefaults.standard.data(forKey: key),
              let lineup = try? XCLineup.decode(data), lineup.matches(account) else { return nil }
        return lineup
    }

    static func save(_ lineup: XCLineup) throws {
        UserDefaults.standard.set(try lineup.encoded(), forKey: key)
    }
}

enum ChannelArtworkURL {
    static func parse(_ value: String) -> URL? {
        let candidate = value.hasPrefix("//") ? "https:" + value : value
        guard let url = URL(string: candidate), let scheme = url.scheme?.lowercased(),
              ["https", "http"].contains(scheme), url.host != nil,
              url.user == nil, url.password == nil else { return nil }
        return url
    }
}
