#if !os(tvOS)
import CryptoKit
import Foundation
import Network
import Security

struct Recording: Codable, Identifiable, Sendable {
    enum Status: String, Codable {
        case scheduled, recording, completed, partial, failed, missed, cancelled
    }

    let provider: String
    let channel: String
    let station: String
    let title: String
    let start: Int64
    let end: Int64
    var status: Status = .scheduled
    var reason: String?
    var segments = 0
    // Missing metadata means a pre-MP4 recording. Never migrate it on load.
    struct Output: Codable, Sendable {
        var filename: String
        var bytes: Int64?
        var retryAt: Int64?
        var attempts = 0
        var failure: String?
    }
    var output: Output?
    var finalising: Bool { playable && output != nil && output?.bytes == nil && output?.failure == nil }
    var label: String {
        if finalising { return "Finalising" }
        if output?.failure != nil { return "MP4 failed" }
        if output?.bytes != nil { return status == .completed ? "Ready" : "Partial" }
        return status.rawValue.capitalized
    }

    var id: String { "\(provider)-\(channel)-\(start)" }
    var from: Int64 { start - 120 }
    var until: Int64 { end + 120 }
    var active: Bool { status == .scheduled || status == .recording }
    var playable: Bool { !active && segments > 0 }
    var time: String {
        let a = Date(timeIntervalSince1970: Double(start))
        let b = Date(timeIntervalSince1970: Double(end))
        return "\(a.formatted(date: .abbreviated, time: .shortened)) – \(b.formatted(date: .omitted, time: .shortened))"
    }
}

extension XCAccount {
    var recordingProvider: String {
        SHA256.hash(data: Data("\(portal.absoluteString)\n\(username)".utf8))
            .map { String(format: "%02x", $0) }.joined()
    }
}

struct RecorderIssue: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
    static let offline = RecorderIssue("Mac unreachable. Check Wi-Fi, Local Network access and Mac pairing.")
    static let unavailable = RecorderIssue("The recording is unavailable.")
}

enum RecorderRequest: Codable {
    case list
    case schedule(Recording)
    case cancel(String)
    case delete([String])
    case media(String, String)
    case mp4(String, offset: Int64, count: Int)
}

struct RecorderReply: Codable {
    var jobs: [Recording] = []
    var data: Data?
    var error: String?
    var supportsDelete: Bool?
    var failedIDs: [String]?
}

struct RecorderLink: Codable, Equatable, Sendable {
    static let type = "_freq-dvr._tcp"
    let service: String
    let name: String
    let secret: Data

    #if os(macOS)
    static func create() -> Self {
        Self(service: "Frequency-" + UUID().uuidString, name: ProcessInfo.processInfo.hostName,
             secret: SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
    }

    #endif

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "wtf.frequency.recordings",
         kSecAttrAccount as String: "home-mac"]
    }

    static func saved() -> Self? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    static func save(_ link: Self?) throws {
        var status: OSStatus
        if let link {
            let fields = [kSecValueData as String: try JSONEncoder().encode(link),
                          kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly] as [String: Any]
            status = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
            if status == errSecItemNotFound {
                status = SecItemAdd(query.merging(fields) { _, new in new } as CFDictionary, nil)
            }
        } else {
            status = SecItemDelete(query as CFDictionary)
            if status == errSecItemNotFound { return }
        }
        guard status == errSecSuccess else { throw RecorderIssue("Could not update recorder pairing in Keychain.") }
    }

    // A random 256-bit key is transferred only by scanning the Mac display.
    var parameters: NWParameters {
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_set_max_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_append_tls_ciphersuite(options, tls_ciphersuite_t(rawValue: 0x00A8)!)
        let key = secret.withUnsafeBytes { DispatchData(bytes: $0) }
        let label = Data(service.utf8).withUnsafeBytes { DispatchData(bytes: $0) }
        sec_protocol_options_add_pre_shared_key(options, key as __DispatchData, label as __DispatchData)
        return NWParameters(tls: tls)
    }

    func request(_ command: RecorderRequest) async throws -> RecorderReply {
        let endpoint = NWEndpoint.service(name: service, type: Self.type, domain: "local.", interface: nil)
        return try await request(command, at: endpoint)
    }

    func request(_ command: RecorderRequest, at endpoint: NWEndpoint) async throws -> RecorderReply {
        let connection = NWConnection(to: endpoint, using: parameters)
        let timeout = Task {
            try await Task.sleep(for: .seconds(15))
            connection.cancel()
        }
        defer { timeout.cancel() }
        connection.start(queue: .global())
        defer { connection.cancel() }
        do {
            return try await withTaskCancellationHandler {
                try await connection.sendFrame(command)
                let response: RecorderReply = try await connection.frame(limit: 48 * 1024 * 1024)
                if let error = response.error { throw RecorderIssue(error) }
                return response
            } onCancel: { connection.cancel() }
        } catch let issue as RecorderIssue {
            throw issue
        } catch {
            throw RecorderIssue.offline
        }
    }
}

extension NWConnection {
    func sendFrame<T: Encodable>(_ value: T) async throws {
        let data = try JSONEncoder().encode(value)
        var size = UInt32(data.count).bigEndian
        try await writeBytes(withUnsafeBytes(of: &size) { Data($0) } + data)
    }

    func writeBytes(_ data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            send(content: data, completion: .contentProcessed { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            })
        }
    }

    func frame<T: Decodable>(limit: Int) async throws -> T {
        let header = try await bytes(4)
        let size = header.reduce(0) { $0 * 256 + Int($1) }
        guard size > 0, size <= limit else { throw RecorderIssue.unavailable }
        return try JSONDecoder().decode(T.self, from: await bytes(size))
    }

    func bytes(_ count: Int) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            receive(minimumIncompleteLength: count, maximumLength: count) { data, _, _, error in
                if let data, data.count == count { continuation.resume(returning: data) }
                else { continuation.resume(throwing: error ?? NWError.posix(.ECONNRESET)) }
            }
        }
    }
}
#endif
