import Foundation

@main
struct OnDemandProbe {
    @MainActor static func main() async throws {
        let port = ProcessInfo.processInfo.environment["FREQUENCY_XC_FIXTURE_PORT"] ?? "44187"
        func account(_ mode: String) throws -> XCAccount {
            try XCAccount(portal: "http://127.0.0.1:\(port)/\(mode)", username: "demo", password: "demo-pass",
                          userAgent: "Frequency Fixture Client/1.0")
        }
        let source = try account("agent")
        let client = XCClient(account: source)
        let categories = try await client.libraryCategories(.movie)
        let series = try await client.libraryCategories(.series)
        precondition(categories.map(\.adult) == [false, true] && series.count == 1)
        let films = try await client.libraryTitles(categories[0])
        let shows = try await client.libraryTitles(series[0])
        precondition(films.count == 3 && films[0].id != shows[0].id && films[0].added != nil)
        let movie = try await client.libraryDetails(films[0])
        let show = try await client.libraryDetails(shows[0])
        precondition(show.videos.map(\.number) == [20, 21, 22, 23])
        precondition(show.videos.map(\.season) == [0, 1, 1, 2])
        precondition(source.onDemandStream(show.videos[1])?.url.path.hasSuffix("/series/demo/demo-pass/21.ts") == true)
        let unsupported = try await client.libraryDetails(films[1])
        precondition(source.onDemandStream(unsupported.videos[0]) == nil)
        let other = try account("large")
        let large = try await XCClient(account: other).libraryTitles(categories[0])
        precondition(large.count == 5000)
        let empty = try await XCClient(account: account("action-only")).libraryCategories(.movie)
        precondition(empty.isEmpty)
        do {
            _ = try await XCClient(account: account("invalid-streams")).libraryCategories(.movie)
            fatalError("Expected section failure")
        } catch XCError.http(.onDemand, 503) {}
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try await LibraryCache(account: source, directory: directory).write(large, key: categories[0].id)
        let restored = await LibraryCache(account: source, directory: directory).read([LibraryTitle].self, key: categories[0].id)
        let isolated = await LibraryCache(account: other, directory: directory).read([LibraryTitle].self, key: categories[0].id)
        precondition(restored == large && isolated == nil)
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = OnDemandLibrary(account: source, defaults: defaults)
        await library.loadCategories(.movie)
        library.configure([categories[0].id])
        await library.refresh(.movie)
        precondition(library.library(.movie) == films)
        library.save(title: films[0], video: movie.videos[0], position: 31, duration: 100, ended: false)
        library.save(title: films[0], video: movie.videos[0], position: 0, duration: 0, ended: false)
        let reopened = OnDemandLibrary(account: source.selectingCategory("100"), defaults: defaults)
        precondition(reopened.latest[films[0].id]?.seconds == 31 && reopened.configured)
        precondition(OnDemandLibrary(account: other, defaults: defaults).marks.isEmpty)
        reopened.save(title: films[0], video: movie.videos[0], position: 95, duration: 100, ended: false)
        precondition(reopened.latest[films[0].id]?.completed == true)
        reopened.configure([series[0].id])
        let seriesOnly = OnDemandLibrary(account: source, defaults: defaults)
        await seriesOnly.loadCategories(.movie)
        await seriesOnly.loadCategories(.series)
        precondition(seriesOnly.preferredSection(.movie) == .series)
        seriesOnly.save(title: shows[0], video: show.videos[1], position: 42, duration: 100, ended: false)
        seriesOnly.save(title: shows[0], video: show.videos[2], position: 100, duration: 100, ended: true)
        precondition(seriesOnly.latest[shows[0].id]?.seconds == 42)
        seriesOnly.save(title: shows[0], video: show.videos[1], position: 96, duration: 100, ended: false)
        precondition(seriesOnly.latest[shows[0].id]?.completed == true)
        print("Passed XC movie, series, specials, category defaults, 5000-title SQLite, account isolation, progress and error checks.")
    }
}
