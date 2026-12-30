import SwiftUI

struct TitleDetails: View {
    let library: OnDemandLibrary
    let title: LibraryTitle
    @State private var details: LibraryDetails?
    @State private var failed = false
    @State private var attempt = 0
    @State private var season = 1
    @State private var selection: PlaybackSelection?

    private struct PlaybackSelection: Identifiable {
        let video: LibraryVideo
        let resume: Double
        var id: String { video.id }
    }

    private func play(_ video: LibraryVideo, restart: Bool = false) {
        let mark = library.marks[video.id]
        let position = !restart && mark?.completed == false ? mark?.seconds ?? 0 : 0
        selection = PlaybackSelection(video: video, resume: position)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 24) {
                        artwork
                        information.frame(minWidth: 320)
                    }
                    VStack(alignment: .leading, spacing: 16) { artwork; information }
                }
                if failed {
                    Text("Couldn’t load details for this title.")
                    Button("Retry") { attempt += 1 }.buttonStyle(ControlStyle())
                } else if let details {
                    if details.videos.isEmpty {
                        Text("No episodes available.")
                    } else if title.kind == .series {
                        episodes(details.videos)
                    }
                } else { ProgressView() }
            }.padding(24).frame(maxWidth: 1080, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .background(Palette.background.ignoresSafeArea())
        .navigationTitle(title.kind.label)
        .task(id: attempt) {
            failed = false
            do {
                let value = try await library.client.libraryDetails(title)
                try Task.checkCancellation()
                details = value
                season = suggested(value.videos)?.season ?? value.videos.first?.season ?? 1
            } catch { if !Task.isCancelled { failed = true } }
        }
        #if os(macOS)
        .sheet(item: $selection) { item in player(item).frame(minWidth: 680, minHeight: 440) }
        #else
        .fullScreenCover(item: $selection) { item in player(item) }
        #endif
    }

    private func player(_ item: PlaybackSelection) -> some View {
        DemandPlayer(library: library, title: title, videos: details?.videos ?? [],
                     video: item.video, resume: item.resume)
    }

    private var artwork: some View {
        Poster(title: title, url: details?.artwork ?? title.artwork).frame(width: 170, height: 242)
    }

    private var information: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title.name).font(.largeTitle.bold())
            if let details {
                Text(details.facts.joined(separator: "  ·  ")).foregroundStyle(Palette.accent)
                if let video = suggested(details.videos) { actions(video) }
                if !details.synopsis.isEmpty { Text(details.synopsis) }
                ForEach(details.credits.indices, id: \.self) { index in
                    Text(details.credits[index]).font(.subheadline).foregroundStyle(Palette.muted)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func suggested(_ videos: [LibraryVideo]) -> LibraryVideo? {
        let started = videos.filter { library.marks[$0.id]?.completed == false }
        if let latest = started.max(by: {
            (library.marks[$0.id]?.updated ?? .distantPast) < (library.marks[$1.id]?.updated ?? .distantPast)
        }) { return latest }
        return videos.first { $0.season != 0 && library.marks[$0.id]?.completed != true }
            ?? videos.first { library.marks[$0.id]?.completed != true } ?? videos.first
    }

    private func actions(_ video: LibraryVideo) -> some View {
        let resume = library.marks[video.id]?.completed == false
        let suffix = video.season.map { " S\($0) E\(video.episode ?? 0)" } ?? ""
        return HStack {
            Button((resume ? "Resume" : "Play") + suffix) { play(video) }
                .buttonStyle(ControlStyle(primary: true)).accessibilityIdentifier("vod.play")
            if resume {
                Button("Start Over") { play(video, restart: true) }.buttonStyle(ControlStyle())
            }
        }
    }

    private func episodes(_ videos: [LibraryVideo]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) {
                HStack {
                    ForEach(Set(videos.compactMap(\.season)).sorted(), id: \.self) { number in
                        Button(number == 0 ? "Specials" : "Season \(number)") { season = number }
                            .buttonStyle(ControlStyle(selected: season == number))
                    }
                }.padding(4)
            }
            LazyVStack(spacing: 8) {
                ForEach(videos.filter { $0.season == season }) { video in
                    HStack {
                        Button { play(video) } label: {
                            HStack {
                                Image(systemName: library.marks[video.id]?.completed == true ? "checkmark.circle" : "play.circle")
                                Text(video.label).lineLimit(2)
                                Spacer()
                                if let mark = library.marks[video.id] {
                                    ProgressView(value: mark.fraction).frame(width: 80)
                                }
                            }
                        }.buttonStyle(ControlStyle()).accessibilityIdentifier("vod." + video.id)
                        if library.marks[video.id]?.completed == false {
                            Button("Start Over") { play(video, restart: true) }.buttonStyle(ControlStyle())
                        }
                    }
                }
            }
        }
    }
}

private struct DemandPlayer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let library: OnDemandLibrary
    let title: LibraryTitle
    let videos: [LibraryVideo]
    @State var video: LibraryVideo
    @State var resume: Double
    @State private var playback = ChannelPlayback()

    private var channel: Channel {
        Channel(ordinal: 0, id: video.id, title: video.label, category: title.kind.label, hasGuide: false)
    }

    private var next: LibraryVideo? {
        guard let index = videos.firstIndex(of: video), videos.indices.contains(index + 1) else { return nil }
        return videos[index + 1]
    }

    private func start() {
        guard let stream = library.client.account.onDemandStream(video) else { return }
        playback.playTitle(channel, stream: stream, resume: resume)
    }

    private func save() {
        guard let clock = playback.progress else { return }
        library.save(title: title, video: video, position: clock.position,
                     duration: clock.duration, ended: playback.ended)
        if clock.position > 0 { resume = clock.position }
    }

    private func advance() {
        guard let next else { return }
        save()
        playback.stop()
        video = next
        resume = library.marks[next.id]?.completed == false ? library.marks[next.id]?.seconds ?? 0 : 0
        start()
    }

    var body: some View {
        Group {
            if library.client.account.onDemandStream(video) != nil {
                FullScreenPlayer(playback: playback, channel: channel, margin: 18,
                                 backTitle: "Back", retryTitle: start,
                                 nextEpisode: next == nil ? nil : advance, close: { dismiss() })
            } else {
                VStack(spacing: 18) {
                    Text("No usable video format was provided for this title.")
                    Button("Back") { dismiss() }.buttonStyle(ControlStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { start() }
        .onDisappear { save(); playback.stop() }
        .onChange(of: phase) { _, phase in
            if phase != .active {
                save()
                if playback.action == .pause { playback.togglePlayback() }
            }
        }
        .onChange(of: playback.action) { _, action in if action != .pause { save() } }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
                save()
            }
        }
        #if os(tvOS)
        .onExitCommand { dismiss() }
        #endif
    }
}
