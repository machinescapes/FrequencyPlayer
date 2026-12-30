import SwiftUI

struct OnDemandView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var library: OnDemandLibrary
    @State private var choosing: Bool
    @State private var selected = Set<String>()
    @State private var loaded = false
    @State private var kind = LibraryKind.movie
    @State private var query = ""
    @State private var search = false
    @State private var retries: [LibraryKind: Int] = [:]
    @State private var revision = 0
    let setup: Bool

    init(account: XCAccount, setup: Bool = false) {
        let model = OnDemandLibrary(account: account)
        _library = State(initialValue: model)
        _choosing = State(initialValue: setup || !model.configured)
        self.setup = setup
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                header
                if library.cacheWarning { Text("This device couldn’t cache the catalogue.").foregroundStyle(.orange) }
                ForEach(LibraryKind.allCases, id: \.self) { section in
                    if let error = library.errors[section] {
                        HStack {
                            Text(error)
                            Button("Retry") { retries[section, default: 0] += 1 }
                                .buttonStyle(ControlStyle())
                        }
                    }
                }
                if !loaded {
                    ProgressView("Loading categories…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if choosing {
                    categoryPicker
                } else if search {
                    TextField("Search movies and TV shows", text: $query)
                        .padding().background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityIdentifier("vod.search")
                    TitleGrid(library: library, titles: results, marks: library.latest)
                } else {
                    shelves
                }
            }
            .padding()
            .background(Palette.background.ignoresSafeArea())
            .navigationDestination(for: LibraryTitle.self) { title in
                TitleDetails(library: library, title: title)
            }
            .navigationDestination(for: LibraryCategory.self) { group in
                TitleGrid(library: library, titles: group.number.isEmpty ? recent : library.titles[group.id] ?? [],
                          marks: library.latest)
                    .padding().navigationTitle(group.name)
                    .background(Palette.background.ignoresSafeArea())
            }
        }
        .preferredColorScheme(.dark)
        .tint(Palette.accent)
        #if os(macOS)
        .frame(minWidth: 680, idealWidth: 960, minHeight: 500, idealHeight: 690)
        #endif
        .task {
            async let films: Void = library.loadCategories(.movie)
            async let shows: Void = library.loadCategories(.series)
            _ = await (films, shows)
            guard !Task.isCancelled else { return }
            selected = library.configured ? library.selected : defaults
            kind = library.preferredSection(kind)
            loaded = true
        }
        .background {
            if loaded {
                ForEach(LibraryKind.allCases, id: \.self) { section in
                    Color.clear.task(id: "\(revision)-\(retries[section, default: 0])") {
                        if retries[section, default: 0] > 0 {
                            await library.loadCategories(section)
                            if choosing && !library.configured {
                                selected.formUnion(defaults.filter { $0.hasPrefix(section.rawValue + ":") })
                            }
                        }
                        if library.configured && !setup { await library.refresh(section) }
                    }
                }
            }
        }
    }

    private var defaults: Set<String> {
        Set(library.categories.values.flatMap { $0 }.filter { !$0.adult }.map(\.id))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(choosing ? "On Demand categories" : "On Demand").font(.title2.bold())
                Spacer()
                if !library.loading.isEmpty { ProgressView().controlSize(.small) }
                if !choosing {
                    Button { search.toggle() } label: {
                        Image(systemName: search ? "xmark" : "magnifyingglass")
                    }
                    .accessibilityLabel(search ? "Close search" : "Search")
                    .accessibilityIdentifier("vod.find")
                    Button { selected = library.selected; choosing = true } label: {
                        Image(systemName: "slider.horizontal.3")
                    }.accessibilityLabel("Categories")
                }
                Button("Done") { dismiss() }.accessibilityIdentifier("vod.done")
            }
            if !choosing && !search {
                HStack {
                    ForEach(LibraryKind.allCases, id: \.self) { section in
                        if !(library.categories[section] ?? []).isEmpty {
                            Button(section.label) { kind = section }.buttonStyle(ControlStyle(selected: section == kind))
                                .accessibilityIdentifier("vod." + section.rawValue)
                        }
                    }
                }
            }
        }
        .buttonStyle(ControlStyle())
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 14) {
            if library.categories.values.allSatisfy(\.isEmpty) {
                emptyMessage
            } else {
                Text("Choose the categories to include on this device.").foregroundStyle(Palette.muted)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(LibraryKind.allCases, id: \.self) { section in
                            if let groups = library.categories[section], !groups.isEmpty {
                                Text(section.label).font(.headline).padding(.top, 12)
                                ForEach(groups) { group in
                                    Button {
                                        if !selected.insert(group.id).inserted { selected.remove(group.id) }
                                    } label: {
                                        HStack {
                                            Image(systemName: selected.contains(group.id) ? "checkmark.circle.fill" : "circle")
                                            Text(group.name)
                                            Spacer()
                                        }
                                    }
                                    .buttonStyle(ControlStyle(selected: selected.contains(group.id)))
                                    .accessibilityValue(selected.contains(group.id) ? "Included" : "Excluded")
                                    .accessibilityIdentifier("vod.category." + group.id)
                                }
                            }
                        }
                    }
                }
                HStack {
                    Button("Save categories") {
                        library.configure(selected)
                        if setup { dismiss(); return }
                        kind = library.preferredSection(kind)
                        choosing = false
                        revision += 1
                    }.buttonStyle(ControlStyle(primary: true)).accessibilityIdentifier("vod.save")
                    if library.configured && !setup {
                        Button("Cancel") { choosing = false }.buttonStyle(ControlStyle())
                    }
                }
            }
        }
    }

    private var emptyMessage: some View {
        Text(library.errors.isEmpty ? "Your provider has no on-demand categories for this account." :
                "The catalogue is unavailable. Retry the failed sections above.")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var all: [LibraryTitle] { LibraryKind.allCases.flatMap { library.library($0) } }
    private var results: [LibraryTitle] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(term) }
    }
    private var recent: [LibraryTitle] {
        library.library(kind).filter { $0.added != nil }.sorted { $0.added! > $1.added! }
    }

    private var shelves: some View {
        let marks = library.latest
        let continuing = all.filter { marks[$0.id]?.completed == false }
            .sorted { marks[$0.id]!.updated > marks[$1.id]!.updated }
        let added = recent
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                if !continuing.isEmpty { shelf("Continue Watching", titles: continuing, marks: marks) }
                if !added.isEmpty {
                    shelf("Recently Added", titles: added, marks: marks,
                          group: LibraryCategory(kind: kind, number: "", name: "Recently Added"))
                }
                ForEach(library.enabled(kind)) { group in
                    if let titles = library.titles[group.id], !titles.isEmpty {
                        shelf(group.name, titles: titles, marks: marks, group: group)
                    }
                }
                if library.categories.values.allSatisfy(\.isEmpty) { emptyMessage }
                else if library.enabled(kind).isEmpty {
                    Text("Choose categories to see titles here.").foregroundStyle(Palette.muted)
                } else if library.library(kind).isEmpty {
                    Text(library.loading.contains(kind) ? "Loading titles…" : "No titles in these categories.")
                }
            }.padding(.vertical)
        }
    }

    private func shelf(_ label: String, titles: [LibraryTitle], marks: [String: WatchMark],
                       group: LibraryCategory? = nil) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label).font(.title3.bold())
                Spacer()
                if let group { NavigationLink("See all", value: group).buttonStyle(ControlStyle()) }
            }
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(titles.prefix(group == nil ? titles.count : 20)) { title in
                        PosterCard(title: title, mark: marks[title.id], wide: group == nil)
                    }
                }.padding(4)
            }
        }
    }
}

private struct TitleGrid: View {
    let library: OnDemandLibrary
    let titles: [LibraryTitle]
    let marks: [String: WatchMark]
    @State private var sort = "Provider"
    private var sorted: [LibraryTitle] {
        switch sort {
        case "Title": titles.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case "Date": titles.sorted { ($0.added ?? .distantPast) > ($1.added ?? .distantPast) }
        default: titles
        }
    }

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                ForEach(["Provider", "Title", "Date"], id: \.self) { order in
                    if order != "Date" || titles.contains(where: { $0.added != nil }) {
                        Button(order) { sort = order }.buttonStyle(ControlStyle(selected: sort == order))
                    }
                }
            }
            if titles.isEmpty { Text("No matching titles.").foregroundStyle(Palette.muted) }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: PosterCard.width), spacing: 12)], spacing: 16) {
                    ForEach(sorted) { title in PosterCard(title: title, mark: marks[title.id]) }
                }.padding(.vertical)
            }
        }
    }
}

private struct PosterCard: View {
    let title: LibraryTitle
    let mark: WatchMark?
    var wide = false
    #if os(tvOS)
    static let width: CGFloat = 236
    #else
    static let width: CGFloat = 142
    #endif
    var body: some View {
        NavigationLink(value: title) {
            VStack(alignment: .leading, spacing: 6) {
                Poster(title: title, url: title.artwork)
                    .frame(width: wide ? Self.width * 1.65 : Self.width, height: Self.width * (wide ? 0.92 : 1.4))
                if let mark { ProgressView(value: mark.fraction).tint(Palette.accent) }
                Text(title.name).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                Text(title.kind.label).font(.caption).foregroundStyle(Palette.muted)
            }
            .frame(width: wide ? Self.width * 1.65 : Self.width, alignment: .leading)
            .padding(6)
        }
        .buttonStyle(ControlStyle(squareTile: true))
        .accessibilityIdentifier("vod.title." + title.id)
    }
}

struct Poster: View {
    let title: LibraryTitle
    let url: URL?
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.selected, Palette.raised], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let image {
                GeometryReader { area in
                    Image(decorative: image, scale: 1).resizable().scaledToFill()
                        .frame(width: area.size.width, height: area.size.height)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: title.kind == .movie ? "film" : "tv").foregroundStyle(Palette.accent)
                    Text(title.name).font(.headline).lineLimit(3).multilineTextAlignment(.center)
                }.padding()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
        .task(id: url) {
            image = nil
            if let url { image = await ChannelArtwork.shared.load(url) }
        }
    }
}
