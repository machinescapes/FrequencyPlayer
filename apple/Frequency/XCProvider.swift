import CryptoKit
import Foundation
import Security

struct XCAccount: Codable, Equatable, Sendable {
    let portal: URL
    let username: String
    let password: String

    var usesHTTP: Bool { portal.scheme == "http" }

    init(portal value: String, username: String, password: String) throws {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = value.contains("://") ? value : "https://\(value)"
        guard !value.isEmpty, !username.isEmpty, !password.isEmpty,
              var components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = components.host, !host.isEmpty, components.user == nil,
              components.password == nil, components.query == nil, components.fragment == nil,
              components.port.map({ (1...65535).contains($0) }) ?? true else {
            throw XCError.invalidAccount
        }
        components.scheme = scheme
        if let endpoint = components.path.split(separator: "/").last,
           ["player_api.php", "get.php", "xmltv.php"].contains(String(endpoint)) {
            components.path = String(components.path.dropLast(endpoint.count))
        }
        while components.percentEncodedPath.hasSuffix("/") { components.percentEncodedPath.removeLast() }
        guard let portal = components.url else { throw XCError.invalidAccount }
        self.portal = portal
        self.username = username
        self.password = password
    }

    private static let allowedComponent = CharacterSet(charactersIn:
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")

    private func escape(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: Self.allowedComponent) ?? ""
    }

    func endpoint(_ endpoint: String, parameters: [URLQueryItem] = []) -> URL? {
        guard var url = URLComponents(url: portal, resolvingAgainstBaseURL: false) else { return nil }
        url.percentEncodedPath += "/\(endpoint)"
        let items = [URLQueryItem(name: "username", value: username),
                     URLQueryItem(name: "password", value: password)] + parameters
        url.percentEncodedQuery = items.map { "\(escape($0.name))=\(escape($0.value ?? ""))" }.joined(separator: "&")
        return url.url
    }

    func streamURLs(id: Int) -> [URL] {
        guard var url = URLComponents(url: portal, resolvingAgainstBaseURL: false) else { return [] }
        // Encode each path segment separately, including slashes in passwords.
        url.percentEncodedPath += "/live/\(escape(username))/\(escape(password))/\(id)"
        return ["m3u8", "ts"].compactMap { suffix in
            var format = url
            format.percentEncodedPath += ".\(suffix)"
            return format.url
        }
    }

    var cacheKey: String {
        SHA256.hash(data: Data("\(portal.absoluteString)\n\(username)".utf8))
            .map { String(format: "%02x", $0) }.joined()
    }
}

enum XCError: LocalizedError {
    case invalidAccount, rejected, unreachable, invalidResponse, noChannels, keychain, invalidGuide

    var errorDescription: String? {
        switch self {
        case .invalidAccount: "Enter the portal address, username, and password."
        case .rejected: "The provider rejected these credentials or the account is inactive."
        case .unreachable: "Could not reach the portal. Check its address and your connection."
        case .invalidResponse: "The server did not return a compatible XC response."
        case .noChannels: "This provider returned no live TV channels."
        case .keychain: "Frequency could not access the saved sign-in."
        case .invalidGuide: "The provider did not return a usable XMLTV guide."
        }
    }
}

enum XCKeychain {
    private static var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: ProcessInfo.processInfo.arguments.contains("--xc-fixture")
                ? "wtf.frequency.xc.fixture" : "wtf.frequency.xc",
            kSecAttrAccount as String: "active-provider"
        ]
    }

    static func load() throws -> XCAccount? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw XCError.keychain }
        return try JSONDecoder().decode(XCAccount.self, from: data)
    }

    static func save(_ account: XCAccount) throws {
        let data = try JSONEncoder().encode(account)
        let attributes = [kSecValueData as String: data]
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var request = query
            request[kSecValueData as String] = data
            #if !os(macOS)
            request[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            #endif
            status = SecItemAdd(request as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw XCError.keychain }
    }

    static func remove() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw XCError.keychain }
    }
}

private struct XCAuthentication: Decodable {
    let accepted: Bool

    private enum Keys: String, CodingKey { case userInfo = "user_info", auth, status }
    init(from decoder: Decoder) throws {
        let response = try decoder.container(keyedBy: Keys.self)
        let user = try response.nestedContainer(keyedBy: Keys.self, forKey: .userInfo)
        let auth = (try? user.decode(Int.self, forKey: .auth)) == 1
            || (try? user.decode(String.self, forKey: .auth)) == "1"
            || (try? user.decode(Bool.self, forKey: .auth)) == true
        let status = (try? user.decode(String.self, forKey: .status))?.lowercased()
        accepted = auth && (status == nil || status == "active")
    }
}

struct XCChannel: Decodable, Sendable {
    let id: Int
    let name: String
    let guideID: String?

    private enum Keys: String, CodingKey {
        case id = "stream_id", name, guideID = "epg_channel_id"
    }

    init(from decoder: Decoder) throws {
        let item = try decoder.container(keyedBy: Keys.self)
        id = (try? item.decode(Int.self, forKey: .id))
            ?? (try? item.decode(String.self, forKey: .id)).flatMap(Int.init) ?? 0
        name = (try? item.decode(String.self, forKey: .name))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let guide = (try? item.decode(String.self, forKey: .guideID))?.trimmingCharacters(in: .whitespacesAndNewlines)
        guideID = guide.flatMap { $0.isEmpty || $0.lowercased() == "null" ? nil : $0 }
    }
}

struct XCClient {
    let account: XCAccount

    func channels() async throws -> [XCChannel] {
        let auth: XCAuthentication = try await decode("player_api.php", parameters: [])
        guard auth.accepted else { throw XCError.rejected }
        let rows: [XCChannel] = try await decode(
            "player_api.php", parameters: [URLQueryItem(name: "action", value: "get_live_streams")]
        )
        var seen = Set<Int>()
        let live = rows.filter { $0.id > 0 && !$0.name.isEmpty && seen.insert($0.id).inserted }
        guard !live.isEmpty else { throw XCError.noChannels }
        guard live.count <= 20_000 else { throw XCError.invalidResponse }
        return live
    }

    func downloadGuide() async throws -> URL {
        try await download("xmltv.php", parameters: [], limit: 100_000_000)
    }

    func shortGuide(channelID: String, streamID: Int) async throws -> [Programme] {
        let response: XCShortGuide = try await decode("player_api.php", parameters: [
            URLQueryItem(name: "action", value: "get_short_epg"),
            URLQueryItem(name: "stream_id", value: String(streamID)),
            URLQueryItem(name: "limit", value: "4")
        ])
        return response.rows.prefix(4).compactMap { row in
            guard row.end > row.start, !row.title.isEmpty else { return nil }
            return Programme(channelID: channelID, start: row.start, end: row.end,
                             title: row.title, summary: row.summary)
        }.sorted { $0.start < $1.start }
    }

    private func decode<T: Decodable>(_ endpoint: String, parameters: [URLQueryItem]) async throws -> T {
        let file = try await download(endpoint, parameters: parameters, limit: 30_000_000)
        defer { try? FileManager.default.removeItem(at: file) }
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: file, options: .mappedIfSafe))
        } catch {
            throw XCError.invalidResponse
        }
    }

    private func download(_ endpoint: String, parameters: [URLQueryItem], limit: Int) async throws -> URL {
        guard let url = account.endpoint(endpoint, parameters: parameters) else { throw XCError.invalidAccount }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 25
        let session = URLSession(configuration: config, delegate: SamePortalRedirects(origin: account.portal), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        do {
            let (location, response) = try await session.download(from: url)
            guard let http = response as? HTTPURLResponse else { throw XCError.invalidResponse }
            if [401, 403].contains(http.statusCode) { throw XCError.rejected }
            guard http.statusCode == 200 else { throw XCError.unreachable }
            let size = try location.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard (1...limit).contains(size) else { throw XCError.invalidResponse }
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.moveItem(at: location, to: copy)
            return copy
        } catch let error as XCError {
            throw error
        } catch {
            try Task.checkCancellation()
            throw XCError.unreachable
        }
    }
}

private struct XCShortGuide: Decodable {
    let rows: [Row]

    enum CodingKeys: String, CodingKey { case rows = "epg_listings" }

    struct Row: Decodable {
        let title: String
        let summary: String
        let start: Int64
        let end: Int64

        enum Keys: String, CodingKey {
            case title, summary = "description", start = "start_timestamp", end = "stop_timestamp"
        }

        init(from decoder: Decoder) throws {
            let entry = try decoder.container(keyedBy: Keys.self)
            func time(_ key: Keys) -> Int64 {
                (try? entry.decode(Int64.self, forKey: key))
                    ?? (try? entry.decode(String.self, forKey: key)).flatMap(Int64.init) ?? 0
            }
            func text(_ key: Keys) -> String {
                guard let value = try? entry.decode(String.self, forKey: key) else { return "" }
                if let bytes = Data(base64Encoded: value), let decoded = String(data: bytes, encoding: .utf8),
                   !decoded.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) {
                    return decoded
                }
                return value
            }
            start = time(.start)
            end = time(.end)
            title = text(.title)
            summary = text(.summary)
        }
    }
}

final class SamePortalRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    let origin: URL

    init(origin: URL) { self.origin = origin }

    func allows(_ other: URL) -> Bool {
        func port(_ url: URL) -> Int { url.port ?? (url.scheme == "https" ? 443 : 80) }
        return origin.scheme == other.scheme && origin.host?.lowercased() == other.host?.lowercased()
            && port(origin) == port(other) && other.user == nil && other.password == nil
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(request.url.map(allows) == true ? request : nil)
    }
}
