import Foundation

struct XCProgramme {
    let channel: String
    let start: Int64
    let end: Int64
    let title: String
    let summary: String
}

final class XCGuideParser: NSObject, XMLParserDelegate {
    private let channels: Set<String>
    private let append: (XCProgramme) throws -> Void
    private let clock: Int64
    private let timestamp = DateFormatter()
    private var current: (channel: String, start: Int64, end: Int64)?
    private var title = ""
    private var summary = ""
    private var field = ""
    private var depth = 0
    private var isGuide = false
    private var failure: Error?
    private(set) var count = 0

    init(channels: Set<String>, append: @escaping (XCProgramme) throws -> Void) {
        self.channels = channels
        self.append = append
        clock = Int64(Date.now.timeIntervalSince1970)
        timestamp.locale = Locale(identifier: "en_US_POSIX")
        timestamp.timeZone = TimeZone(secondsFromGMT: 0)
        timestamp.dateFormat = "yyyyMMddHHmmss Z"
    }

    func parse(_ url: URL) throws {
        guard let input = InputStream(url: url) else { throw XCError.invalidGuide }
        let parser = XMLParser(stream: input)
        parser.delegate = self
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        let valid = parser.parse()
        if let failure { throw failure }
        guard valid, isGuide, count > 0 else { throw XCError.invalidGuide }
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        depth += 1
        if depth == 1 { isGuide = name == "tv" }
        if depth == 2, name == "programme", let channel = attributes["channel"], channels.contains(channel),
           let start = date(attributes["start"]), let end = date(attributes["stop"]),
           end > start, end >= clock - 86400, start <= clock + 8 * 86400 {
            current = (channel, start, end)
            title = ""
            summary = ""
        } else if depth == 3, current != nil {
            if name == "title" && title.isEmpty { field = "title" }
            if name == "desc" && summary.isEmpty { field = "desc" }
        }
        if Task.isCancelled || depth > 32 { abort(parser) }
    }

    func parser(_ parser: XMLParser, foundCharacters text: String) {
        if field == "title", title.utf8.count < 4096 {
            title += String(text.prefix(1024))
        }
        if field == "desc", summary.utf8.count < 16_384 {
            summary += String(text.prefix(4096))
        }
    }

    func parser(_ parser: XMLParser, foundCDATA data: Data) {
        if let text = String(data: data, encoding: .utf8) { self.parser(parser, foundCharacters: text) }
    }

    func parser(_ parser: XMLParser, foundInternalEntityDeclarationWithName name: String, value: String?) {
        abort(parser)
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        defer { depth -= 1 }
        if depth == 3 { field = "" }
        guard depth == 2, name == "programme", let item = current else { return }
        current = nil
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        do {
            try Task.checkCancellation()
            guard count < 400_000 else { throw XCError.invalidGuide }
            try append(XCProgramme(channel: item.channel, start: item.start, end: item.end,
                                   title: name, summary: summary.trimmingCharacters(in: .whitespacesAndNewlines)))
            count += 1
        } catch {
            failure = error
            parser.abortParsing()
        }
    }

    private func abort(_ parser: XMLParser) {
        failure = Task.isCancelled ? CancellationError() : XCError.invalidGuide
        parser.abortParsing()
    }

    private func date(_ value: String?) -> Int64? {
        guard let value else { return nil }
        let fields = value.split(whereSeparator: \.isWhitespace)
        guard let date = fields.first, date.count == 14 else { return nil }
        let zone = fields.count > 1 ? fields[1] : "+0000"
        guard let time = timestamp.date(from: "\(date) \(zone)") else { return nil }
        return Int64(time.timeIntervalSince1970)
    }
}
