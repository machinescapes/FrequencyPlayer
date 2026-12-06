import SwiftUI
#if !os(tvOS)
import UniformTypeIdentifiers

struct XCSetupFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var value: XCLineup

    init(_ value: XCLineup) { self.value = value }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw XCLineupError.invalid }
        value = try XCLineup.decode(data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try value.encoded())
    }
}

actor XCSetupFolder {
    static let shared = XCSetupFolder()
    private static let bookmarkKey = "frequency.xc.folder"
    private let filename = "Frequency Setup.json"

    static var isConnected: Bool {
        XCLineupStore.preferences.data(forKey: bookmarkKey) != nil
    }

    func disconnect() {
        XCLineupStore.preferences.removeObject(forKey: Self.bookmarkKey)
    }

    func setFolder(_ url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        #if os(macOS)
        let options: URL.BookmarkCreationOptions = .withSecurityScope
        #else
        let options: URL.BookmarkCreationOptions = .minimalBookmark
        #endif
        let data = try url.bookmarkData(options: options, includingResourceValuesForKeys: nil, relativeTo: nil)
        XCLineupStore.preferences.set(data, forKey: Self.bookmarkKey)
    }

    func newerSetup(than local: XCLineup?) throws -> XCLineup? {
        try withFile { file in
            guard FileManager.default.fileExists(atPath: file.path) else { return nil }
            let coordinator = NSFileCoordinator()
            var readError: NSError?
            var result: Result<XCLineup, Error>?
            coordinator.coordinate(readingItemAt: file, options: [], error: &readError) { input in
                result = Result { try XCLineup.decode(Data(contentsOf: input, options: .mappedIfSafe)) }
            }
            if let readError { throw readError }
            guard let result else { throw XCLineupError.unavailableFile }
            let remote = try result.get()
            guard let local else { return remote }
            guard remote.portal == local.portal, remote.username == local.username else {
                throw XCLineupError.differentAccount
            }
            return remote.updatedAt > local.updatedAt ? remote : nil
        }
    }

    func write(_ lineup: XCLineup) throws {
        _ = try withFile { file -> Bool? in
            let coordinator = NSFileCoordinator()
            var coordinationError: NSError?
            var result: Result<Void, Error>?
            coordinator.coordinate(writingItemAt: file, options: .forReplacing, error: &coordinationError) { destination in
                result = Result {
                    if FileManager.default.fileExists(atPath: destination.path) {
                        let existing = try XCLineup.decode(Data(contentsOf: destination, options: .mappedIfSafe))
                        guard existing.portal == lineup.portal, existing.username == lineup.username else {
                            throw XCLineupError.differentAccount
                        }
                        if existing.updatedAt > lineup.updatedAt { throw XCLineupError.newerSetup }
                    }
                    try lineup.encoded().write(to: destination, options: .atomic)
                }
            }
            if let coordinationError { throw coordinationError }
            guard let result else { throw XCLineupError.unavailableFile }
            try result.get()
            return true
        }
    }

    private func withFile<T>(_ action: (URL) throws -> T?) throws -> T? {
        guard let data = XCLineupStore.preferences.data(forKey: Self.bookmarkKey) else { return nil }
        var stale = false
        #if os(macOS)
        let options: URL.BookmarkResolutionOptions = [.withoutUI, .withSecurityScope]
        #else
        let options: URL.BookmarkResolutionOptions = .withoutUI
        #endif
        let folder = try URL(resolvingBookmarkData: data, options: options, relativeTo: nil, bookmarkDataIsStale: &stale)
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        if stale { try setFolder(folder) }
        return try action(folder.appendingPathComponent(filename))
    }
}
#endif
