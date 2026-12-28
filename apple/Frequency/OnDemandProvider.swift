import Foundation
import OSLog

enum LibraryKind: String, CaseIterable, Codable, Sendable {
    case movie, series
    var label: String { self == .movie ? "Movies" : "TV Shows" }
}

struct LibraryCategory: Codable, Identifiable, Hashable, Sendable {
    let kind: LibraryKind
    let number: String
    let name: String
    var id: String { "\(kind.rawValue):\(number)" }
    var adult: Bool {
        name.range(of: #"(?i)\b(adults?|xxx|porn(?:ography)?|erotic[as]?)\b|18\s*\+|\+\s*18|🔞"#,
                   options: .regularExpression) != nil
    }
}

struct LibraryTitle: Codable, Identifiable, Hashable, Sendable {
    let kind: LibraryKind
    let number: Int
    let name: String
    let artwork: URL?
    let added: Date?
    let format: String?
    var id: String { "\(kind.rawValue):\(number)" }
}

struct LibraryVideo: Identifiable, Hashable, Sendable {
    let number: Int
    let name: String
    let format: String?
    var season: Int?
    var episode: Int?
    var id: String { "\(season == nil ? "movie" : "episode"):\(number)" }
    var label: String {
        guard let season else { return name }
        return "S\(season) E\(episode ?? 0) · \(name)"
    }
}

struct LibraryDetails: Sendable {
    let synopsis: String
    let facts: [String]
    let credits: [String]
    let artwork: URL?
    let videos: [LibraryVideo]
}

private typealias Object = [String: Any]

private extension Dictionary where Key == String, Value == Any {
    func text(_ keys: String...) -> String? {
        for key in keys {
            if let n = self[key] as? NSNumber { return n.stringValue }
            if let v = self[key] as? String {
                let s = v.trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty && s != "null" { return s }
            }
        }
        return nil
    }

    var poster: URL? {
        guard let value = text("cover", "stream_icon", "movie_image"),
              let url = URL(string: value), ["https", "http"].contains(url.scheme),
              url.host != nil, url.user == nil, url.password == nil else { return nil }
        return url
    }
}

extension XCAccount {
    func onDemandStream(_ video: LibraryVideo) -> ChannelStream? {
        guard video.number > 0, let format = video.format,
              format.range(of: #"^[A-Za-z0-9]{1,12}$"#, options: .regularExpression) != nil,
              var parts = URLComponents(url: portal, resolvingAgainstBaseURL: false) else { return nil }
        let path = video.season == nil ? "movie" : "series"
        parts.percentEncodedPath += "/\(path)/\(escape(username))/\(escape(password))/\(video.number).\(format)"
        return parts.url.map { ChannelStream(url: $0, userAgent: effectiveUserAgent) }
    }
}

extension XCClient {
    private func libraryRequest(_ action: String, _ parameters: [URLQueryItem] = []) async throws -> Any {
        let file = try await download("player_api.php", stage: .onDemand,
                                      parameters: [URLQueryItem(name: "action", value: action)] + parameters,
                                      limit: 64_000_000)
        defer { try? FileManager.default.removeItem(at: file) }
        try Task.checkCancellation()
        let body = try JSONSerialization.jsonObject(with: Data(contentsOf: file, options: .mappedIfSafe))
        if let object = body as? Object, object["user_info"] != nil { throw XCError.rejected }
        return body
    }

    private func rows(_ body: Any) throws -> [Object] {
        if let array = body as? [Any] { return array.compactMap { $0 as? Object } }
        if let object = body as? Object {
            for key in ["data", "categories", "movies", "series", "streams"] {
                if let array = object[key] as? [Any] { return array.compactMap { $0 as? Object } }
            }
            if object.keys.allSatisfy({ Int($0) != nil }) {
                return object.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
                    .compactMap { object[$0] as? Object }
            }
        }
        throw XCError.invalidResponse
    }

    func libraryCategories(_ kind: LibraryKind) async throws -> [LibraryCategory] {
        let body = try await libraryRequest(kind == .movie ? "get_vod_categories" : "get_series_categories")
        let list = try rows(body)
        var seen = Set<String>()
        let result = list.compactMap { row -> LibraryCategory? in
            guard let id = row.text("category_id"), let name = row.text("category_name"),
                  seen.insert(id).inserted else { return nil }
            return LibraryCategory(kind: kind, number: id, name: name)
        }
        if result.isEmpty && !list.isEmpty { throw XCError.invalidResponse }
        return result
    }

    func libraryTitles(_ category: LibraryCategory) async throws -> [LibraryTitle] {
        let movie = category.kind == .movie
        let body = try await libraryRequest(movie ? "get_vod_streams" : "get_series",
                                            [URLQueryItem(name: "category_id", value: category.number)])
        let list = try rows(body)
        var seen = Set<Int>()
        let result = list.compactMap { row -> LibraryTitle? in
            if let id = row.text("category_id"), id != category.number { return nil }
            guard let number = Int(row.text(movie ? "stream_id" : "series_id") ?? ""), number > 0,
                  let name = row.text("name", "title"), seen.insert(number).inserted else { return nil }
            let timestamp = Double(row.text("added") ?? "") ?? 0
            let date = (946684800...Date.now.timeIntervalSince1970).contains(timestamp)
                ? Date(timeIntervalSince1970: timestamp) : nil
            return LibraryTitle(kind: category.kind, number: number, name: name, artwork: row.poster,
                                added: date, format: row.text("container_extension"))
        }
        if result.isEmpty && !list.isEmpty { throw XCError.invalidResponse }
        Logger(subsystem: "wtf.frequency", category: "OnDemand")
            .notice("Loaded \(result.count) titles, \(result.filter { $0.artwork != nil }.count) with artwork")
        return result
    }

    func libraryDetails(_ title: LibraryTitle) async throws -> LibraryDetails {
        let movie = title.kind == .movie
        let body = try await libraryRequest(movie ? "get_vod_info" : "get_series_info",
                                            [URLQueryItem(name: movie ? "vod_id" : "series_id", value: String(title.number))])
        guard let object = body as? Object else { throw XCError.invalidResponse }
        let info = object["info"] as? Object ?? [:]
        var videos: [LibraryVideo] = []
        if movie {
            let data = object["movie_data"] as? Object
            videos = [LibraryVideo(number: title.number, name: title.name,
                                   format: data?.text("container_extension") ?? title.format)]
        } else {
            var seen = Set<Int>()
            func append(_ row: Object, season: Int?) {
                guard let id = Int(row.text("id", "stream_id") ?? ""), id > 0,
                      let season = Int(row.text("season") ?? "") ?? season, season >= 0,
                      seen.insert(id).inserted else { return }
                let number = Int(row.text("episode_num") ?? "") ?? 0
                videos.append(LibraryVideo(number: id, name: row.text("title", "name") ?? "Episode \(number)",
                                           format: row.text("container_extension"), season: season, episode: number))
            }
            if let seasons = object["episodes"] as? Object {
                for (key, entries) in seasons {
                    for row in try rows(entries) { append(row, season: Int(key)) }
                }
            } else if let entries = object["episodes"] as? [Any] {
                for (index, entry) in entries.enumerated() {
                    if let row = entry as? Object { append(row, season: nil) }
                    else if let season = entry as? [Object] {
                        for row in season { append(row, season: index) }
                    }
                }
            } else { throw XCError.invalidResponse }
            videos.sort { ($0.season ?? 0, $0.episode ?? 0, $0.number) < ($1.season ?? 0, $1.episode ?? 0, $1.number) }
        }
        let facts = [info.text("year", "releaseDate", "releasedate", "release_date"),
                     info.text("genre"), info.text("duration", "episode_run_time"),
                     info.text("rating").map { "★ \($0)" }].compactMap { $0 }
        let credits = [info.text("director").map { "Director  \($0)" }, info.text("cast", "actors")].compactMap { $0 }
        return LibraryDetails(synopsis: info.text("plot", "description") ?? "", facts: facts,
                              credits: credits, artwork: info.poster ?? title.artwork, videos: videos)
    }
}
