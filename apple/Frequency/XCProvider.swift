import CryptoKit
import Foundation
import Security

struct XCAccount: Codable, Equatable, Sendable {
    let portal: URL
    let username: String
    let password: String
    let userAgent: String?

    var usesHTTP: Bool { portal.scheme == "http" }

    init(portal value: String, username: String, password: String, userAgent: String? = nil) throws {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let username = username.trimmingCharacters(in: .whitespacesAndNewlines)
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
        let agent = userAgent?.trimmingCharacters(in: .whitespaces)
        if let agent, !agent.isEmpty {
            guard agent.utf8.count <= 512,
                  agent.utf8.allSatisfy({ (32...126).contains($0) }) else { throw XCError.invalidUserAgent }
            self.userAgent = agent
        } else {
            self.userAgent = nil
        }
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

enum XCRequestStage: String {
    case signIn = "sign-in", channels = "live channel", guide = "guide"
}

enum XCResponseIssue: Equatable {
    case webPage, playlist, unexpectedData, empty, tooLarge
}

enum XCError: LocalizedError {
    case invalidAccount, invalidUserAgent, rejected, invalidResponse, noChannels, keychain, invalidGuide
    case response(XCRequestStage, XCResponseIssue)
    case network(XCRequestStage)
    case http(XCRequestStage, Int)
    case redirect(XCRequestStage)

    var errorDescription: String? {
        switch self {
        case .invalidAccount: "Enter the portal address, username, and password."
        case .invalidUserAgent: "Enter a single line of up to 512 plain-text characters for the User-Agent."
        case .rejected: "The provider rejected these credentials or the account is inactive."
        case .invalidResponse: "Frequency could not prepare the provider data."
        case .noChannels: "This provider returned no live TV channels."
        case .keychain: "Frequency could not access the saved sign-in."
        case .invalidGuide: "The provider did not return a usable XMLTV guide."
        case .network(let stage): "Could not complete the XC \(stage.rawValue) request. Check the portal address and your connection."
        case .http(let stage, 403): "The XC \(stage.rawValue) request was denied (HTTP 403). Check whether your provider requires a specific User-Agent."
        case .http(let stage, let status): "The XC \(stage.rawValue) request returned HTTP \(status). Check the portal address, scheme, and port."
        case .redirect(let stage): "The XC \(stage.rawValue) request redirected outside the configured portal. Enter the exact XC portal address supplied by your provider."
        case .response(let stage, .webPage): "The XC \(stage.rawValue) request returned a web page. Check the portal address, port, and any required User-Agent."
        case .response(let stage, .playlist): "The XC \(stage.rawValue) request returned an M3U playlist. Use the XC portal address supplied by the provider."
        case .response(let stage, .unexpectedData): "The XC \(stage.rawValue) request returned an unrecognized response."
        case .response(let stage, .empty): "The XC \(stage.rawValue) request returned an empty response."
        case .response(let stage, .tooLarge): "The XC \(stage.rawValue) response is too large to import."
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
        let user = (try? response.nestedContainer(keyedBy: Keys.self, forKey: .userInfo)) ?? response
        let flag = (try? user.decode(String.self, forKey: .auth))?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let status = (try? user.decode(String.self, forKey: .status))?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let status, ["banned", "blocked", "disabled", "expired", "inactive"].contains(status) {
            accepted = false
        } else if let auth = try? user.decode(Bool.self, forKey: .auth) {
            accepted = auth
        } else if let auth = try? user.decode(Int.self, forKey: .auth) {
            accepted = auth == 1
        } else if let flag, ["0", "1", "false", "true"].contains(flag) {
            accepted = ["1", "true"].contains(flag)
        } else {
            throw XCError.response(.signIn, .unexpectedData)
        }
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
        guard let item = try? decoder.container(keyedBy: Keys.self) else {
            id = 0
            name = ""
            guideID = nil
            return
        }
        id = (try? item.decode(Int.self, forKey: .id))
            ?? (try? item.decode(String.self, forKey: .id)).flatMap(Int.init) ?? 0
        name = (try? item.decode(String.self, forKey: .name))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let guide = (try? item.decode(String.self, forKey: .guideID))?.trimmingCharacters(in: .whitespacesAndNewlines)
        guideID = guide.flatMap { $0.isEmpty || $0.lowercased() == "null" ? nil : $0 }
    }
}

private struct XCChannelList: Decodable {
    let rows: [XCChannel]

    enum Keys: String, CodingKey { case data, streams, liveStreams = "live_streams" }

    init(from decoder: Decoder) throws {
        if let list = try? decoder.singleValueContainer().decode([XCChannel].self) {
            rows = list
            return
        }
        if let list = try? decoder.singleValueContainer().decode([String: XCChannel].self),
           !list.isEmpty, list.keys.allSatisfy({ Int($0) != nil }) {
            rows = list.values.sorted { $0.id < $1.id }
            return
        }
        let object = try decoder.container(keyedBy: Keys.self)
        for key in [Keys.data, .streams, .liveStreams] {
            if let list = try? object.decode([XCChannel].self, forKey: key) {
                rows = list
                return
            }
        }
        throw XCError.response(.channels, .unexpectedData)
    }
}

struct XCClient {
    let account: XCAccount

    func channels() async throws -> [XCChannel] {
        do {
            let auth: XCAuthentication = try await decode("player_api.php", stage: .signIn, parameters: [])
            guard auth.accepted else { throw XCError.rejected }
        } catch XCError.response(.signIn, .unexpectedData), XCError.response(.signIn, .webPage),
                XCError.response(.signIn, .empty), XCError.http(.signIn, 404), XCError.http(.signIn, 405) {
            // Some XC gateways implement explicit actions without the account-information response.
        }
        let response: XCChannelList = try await decode(
            "player_api.php", stage: .channels, parameters: [URLQueryItem(name: "action", value: "get_live_streams")]
        )
        var seen = Set<Int>()
        let live = response.rows.filter { $0.id > 0 && !$0.name.isEmpty && seen.insert($0.id).inserted }
        guard !live.isEmpty else { throw XCError.noChannels }
        guard live.count <= 20_000 else { throw XCError.response(.channels, .tooLarge) }
        return live
    }

    func downloadGuide() async throws -> URL {
        try await download("xmltv.php", stage: .guide, parameters: [], limit: 100_000_000)
    }

    func shortGuide(channelID: String, streamID: Int) async throws -> [Programme] {
        let response: XCShortGuide = try await decode("player_api.php", stage: .guide, parameters: [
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

    private func decode<T: Decodable>(_ endpoint: String, stage: XCRequestStage, parameters: [URLQueryItem]) async throws -> T {
        let file = try await download(endpoint, stage: stage, parameters: parameters, limit: 30_000_000)
        defer { try? FileManager.default.removeItem(at: file) }
        let data = try Data(contentsOf: file, options: .mappedIfSafe)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            // Identify formats by their prefix without recording any content or credential-bearing URL.
            let prefix = String(decoding: data.prefix(2048), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
                .lowercased()
            if prefix.hasPrefix("#extm3u") { throw XCError.response(stage, .playlist) }
            if prefix.hasPrefix("<") { throw XCError.response(stage, .webPage) }
            throw XCError.response(stage, .unexpectedData)
        }
    }

    private func download(_ endpoint: String, stage: XCRequestStage, parameters: [URLQueryItem], limit: Int) async throws -> URL {
        guard let url = account.endpoint(endpoint, parameters: parameters) else { throw XCError.invalidAccount }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 25
        let session = URLSession(configuration: config, delegate: SamePortalRedirects(origin: account.portal), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        do {
            var request = URLRequest(url: url)
            if let userAgent = account.userAgent { request.setValue(userAgent, forHTTPHeaderField: "User-Agent") }
            let (location, response) = try await session.download(for: request)
            guard let http = response as? HTTPURLResponse else { throw XCError.response(stage, .unexpectedData) }
            if http.statusCode == 401 { throw XCError.rejected }
            if (300..<400).contains(http.statusCode) { throw XCError.redirect(stage) }
            guard http.statusCode == 200 else { throw XCError.http(stage, http.statusCode) }
            let size = try location.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size > 0 else { throw XCError.response(stage, .empty) }
            guard size <= limit else { throw XCError.response(stage, .tooLarge) }
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.moveItem(at: location, to: copy)
            return copy
        } catch let error as XCError {
            throw error
        } catch {
            try Task.checkCancellation()
            throw XCError.network(stage)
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
