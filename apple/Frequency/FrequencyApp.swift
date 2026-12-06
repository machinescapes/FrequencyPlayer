import SwiftUI

@main
struct FrequencyApp: App {
    var body: some Scene {
        WindowGroup {
            FrequencyRoot()
                .preferredColorScheme(.dark)
        }
        #if os(macOS)
        .defaultSize(width: 1200, height: 800)
        .windowStyle(.hiddenTitleBar)
        #endif
    }
}

private enum Destination {
    case channels, guide
}

private struct Selection: Equatable {
    let channel: Channel
    let programme: Programme?
}

private struct FrequencyRoot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var store = GuideStore()
    @State private var account: XCAccount?
    @State private var showingSetup = false
    @State private var catalogueGeneration = UUID()
    @State private var catalogue: Catalogue?
    @State private var clock: GuideTime?
    @State private var failure: String?
    @State private var destination: Destination = CommandLine.arguments.contains("--guide") ? .guide : .channels
    @State private var selectedChannel: Channel?
    @State private var previewChannel: Channel?
    @State private var previewProgramme: Programme?
    @State private var previewNext: Programme?
    @State private var playback = ChannelPlayback()
    @FocusState private var channelFocus: String?
    @State private var detail: Selection?
    @State private var playing: Selection?
    @FocusState private var playerClose: Bool
    @FocusState private var guideTabFocused: Bool
    @FocusState private var channelsTabFocused: Bool
    @FocusState private var detailPlayFocused: Bool

    private var animated: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.22) }

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 900
            let margin: CGFloat = geometry.size.width < 590 ? 15 : 28
            ZStack {
                Palette.background.ignoresSafeArea()
                if let catalogue, let clock {
                    VStack(spacing: 0) {
                        header(margin: margin)
                        Rectangle().fill(Palette.border).frame(height: 1)
                        HStack(spacing: 0) {
                            browser(catalogue: catalogue, clock: clock, margin: margin)
                                .id(catalogueGeneration)
                            if wide && destination == .guide, let detail {
                                Rectangle().fill(Palette.border).frame(width: 1)
                                details(detail, close: true)
                                    .frame(width: geometry.size.width > 1400 ? 340 : 285)
                                    .transition(.move(edge: .trailing).combined(with: .opacity))
                            }
                        }
                    }
                    .accessibilityHidden(playing != nil || (!wide && detail != nil))
                    .allowsHitTesting(playing == nil && (wide || detail == nil))

                    if !wide, let detail, playing == nil {
                        ZStack(alignment: .bottom) {
                            Color.black.opacity(0.65).ignoresSafeArea()
                                .onTapGesture { self.detail = nil }
                                .accessibilityHidden(true)
                            details(detail, close: true)
                                .frame(maxWidth: 560, maxHeight: min(geometry.size.height - 24, typeSize.isAccessibilitySize ? 530 : 370))
                                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 21))
                                .padding(12)
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                        .zIndex(2)
                    }
                    if let playing {
                        player(playing, margin: margin)
                            .transition(.opacity.combined(with: .scale(scale: 0.985)))
                            .zIndex(3)
                    }
                } else if let failure {
                    ContentUnavailableView("Guide unavailable", systemImage: "tv.slash", description: Text(failure))
                } else {
                    ProgressView("Loading UK channels")
                        .tint(Palette.accent)
                }
            }
        }
        .foregroundStyle(Palette.text)
        .animation(animated, value: destination)
        .animation(animated, value: detail)
        .animation(animated, value: playing)
        .animation(animated, value: previewChannel != nil)
        .sheet(isPresented: $showingSetup) {
            XCSetup(account: account, connect: connectProvider, useUK: useBundledChannels)
        }
        .onDisappear { playback.stop() }
        .onChange(of: playing) { _, selection in
            if let selection {
                playback.tune(selection.channel, store: store, preview: false)
            } else {
                resumePreview()
                #if os(tvOS)
                if destination == .channels { channelFocus = previewChannel?.id }
                #endif
            }
        }
        .onChange(of: destination) { _, _ in resumePreview() }
        .task(id: previewChannel?.id) {
            previewProgramme = nil
            previewNext = nil
            guard let channel = previewChannel, let clock else { return }
            resumePreview()
            guard let listings = try? await store.previewListings(for: channel, now: clock.now),
                  !Task.isCancelled else { return }
            previewProgramme = listings.first { $0.start <= clock.now && $0.end > clock.now }
            previewNext = listings.first { $0.start > clock.now }
        }
        .task(id: detail?.channel.id) {
            guard let selection = detail, selection.programme == nil, let clock else { return }
            guard let listings = try? await store.previewListings(for: selection.channel, now: clock.now),
                  !Task.isCancelled else { return }
            if let current = listings.first(where: { $0.start <= clock.now && $0.end > clock.now }) {
                detail = Selection(channel: selection.channel, programme: current)
            }
        }
        #if os(tvOS)
        .onChange(of: channelFocus) { _, id in
            if destination == .channels, playing == nil, let id,
               let channel = catalogue?.channels.first(where: { $0.id == id }) {
                previewChannel = channel
            }
        }
        #endif
        .task {
            guard catalogue == nil else { return }
            do {
                let result = try await store.catalogue()
                clock = GuideTime(snapshot: result.snapshot)
                catalogue = result
            } catch {
                failure = error.localizedDescription
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--xc-live-debug") {
                showingSetup = true
            }
            #endif
            guard !ProcessInfo.processInfo.arguments.contains("--offline-review"),
                  let saved = try? XCKeychain.load() else { return }
            account = saved
            if let provider = try? GuideStore.provider(for: saved),
               let cached = try? await provider.catalogue() {
                activate(provider, catalogue: cached, live: true)
            } else if saved.categoryID != nil {
                try? await connectProvider(saved)
            } else {
                showingSetup = true
            }
        }
        #if os(tvOS)
        .defaultFocus($channelsTabFocused, true)
        .onExitCommand {
            if playing != nil { playing = nil }
            else if detail != nil { detail = nil }
            else { destination = .channels }
        }
        #endif
    }

    private func header(margin: CGFloat) -> some View {
        HStack(spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "waveform")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
                Text("Frequency")
                    .font(.system(.title3, design: .default, weight: .bold))
                    .tracking(-0.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 2)
            Button("Channels") { destination = .channels; detail = nil }
                .buttonStyle(ControlStyle(selected: destination == .channels))
                .accessibilityIdentifier("nav.channels")
                .focused($channelsTabFocused)
                .accessibilityAddTraits(destination == .channels ? .isSelected : [])
                #if os(tvOS)
                .onMoveCommand { direction in
                    if direction == .down, destination == .channels {
                        channelFocus = previewChannel?.id ?? catalogue?.channels.first?.id
                    }
                }
                #endif
            Button("Guide") { destination = .guide }
                .buttonStyle(ControlStyle(selected: destination == .guide))
                .accessibilityIdentifier("nav.guide")
                .focused($guideTabFocused)
                .accessibilityAddTraits(destination == .guide ? .isSelected : [])
            Button { showingSetup = true } label: {
                Image(systemName: "person.crop.circle")
                    .accessibilityLabel("Source setup")
            }
            .buttonStyle(ControlStyle())
            .accessibilityIdentifier("nav.source")
        }
        .padding(.horizontal, margin)
        .padding(.top, 9)
        .padding(.bottom, 12)
    }

    private func connectProvider(_ credentials: XCAccount) async throws {
        let client = XCClient(account: credentials)
        let channels = try await client.channels()
        let guide = try? await client.downloadGuide(for: channels)
        defer { if let guide { try? FileManager.default.removeItem(at: guide) } }
        try Task.checkCancellation()
        let provider = try GuideStore.provider(for: credentials)
        try await provider.installProvider(channels: channels, guide: guide)
        let result = try await provider.catalogue()
        try XCKeychain.save(credentials)
        account = credentials
        activate(provider, catalogue: result, live: true)
    }

    private func useBundledChannels() throws {
        try XCKeychain.remove()
        account = nil
        Task {
            let builtIn = GuideStore()
            if let result = try? await builtIn.catalogue() {
                activate(builtIn, catalogue: result, live: false)
            }
        }
    }

    private func activate(_ store: GuideStore, catalogue: Catalogue, live: Bool) {
        playback.stop()
        detail = nil
        playing = nil
        previewChannel = nil
        previewProgramme = nil
        selectedChannel = nil
        self.store = store
        self.catalogue = catalogue
        clock = GuideTime(snapshot: catalogue.snapshot, live: live)
        catalogueGeneration = UUID()
        destination = .channels
    }

    private func browser(catalogue: Catalogue, clock: GuideTime, margin: CGFloat) -> some View {
        ZStack {
            channelBrowser(catalogue, margin: margin)
                .opacity(destination == .channels ? 1 : 0)
                .accessibilityHidden(destination != .channels)
                .allowsHitTesting(destination == .channels)
                .disabled(destination != .channels || playing != nil)

            GuideView(catalogue: catalogue, clock: clock, store: store,
                      selectedChannel: $selectedChannel,
                      isActive: destination == .guide && detail == nil && playing == nil,
                      focusTabs: { guideTabFocused = true }) { channel, programme in
                selectedChannel = channel
                detail = Selection(channel: channel, programme: programme)
            }
            .opacity(destination == .guide ? 1 : 0)
            .accessibilityHidden(destination != .guide)
            .allowsHitTesting(destination == .guide)
            .disabled(destination != .guide || playing != nil)
        }
    }

    private var channelCardWidth: CGFloat {
        #if os(tvOS)
        270
        #else
        163
        #endif
    }

    private var channelCardHeight: CGFloat {
        #if os(tvOS)
        77
        #else
        57
        #endif
    }

    private func resumePreview() {
        guard playing == nil else { return }
        if destination == .channels, let previewChannel {
            playback.tune(previewChannel, store: store, preview: true)
        } else {
            playback.stop()
        }
    }

    private func chooseChannel(_ channel: Channel) {
        selectedChannel = channel
        #if os(tvOS)
        let programme = currentPreviewProgramme(for: channel)
        previewChannel = channel
        playing = Selection(channel: channel, programme: programme)
        #else
        if previewChannel?.id == channel.id {
            playing = Selection(channel: channel, programme: currentPreviewProgramme(for: channel))
        } else {
            previewChannel = channel
        }
        #endif
    }

    private func channelBrowser(_ catalogue: Catalogue, margin: CGFloat) -> some View {
        GeometryReader { geometry in
            if geometry.size.width >= 770 {
                HStack(spacing: 0) {
                    channels(catalogue, margin: margin)
                        #if os(tvOS)
                        .focusSection()
                        #endif
                    if reserveSidebar || previewChannel != nil {
                        Group {
                            if let previewChannel, playing == nil {
                                previewSidebar(previewChannel, compact: false)
                            } else {
                                Color.clear
                            }
                        }
                        .frame(width: geometry.size.width >= 1400 ? 405 : 310)
                    }
                }
            } else {
                VStack(spacing: 0) {
                    channels(catalogue, margin: margin)
                    if let previewChannel, playing == nil {
                        previewSidebar(previewChannel, compact: true)
                    }
                }
            }
        }
    }

    private var reserveSidebar: Bool {
        #if os(tvOS)
        true
        #else
        false
        #endif
    }

    private func previewSidebar(_ channel: Channel, compact: Bool) -> some View {
        let picture = ChannelPicture(playback: playback, channel: channel)
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10))

        let info = VStack(alignment: .leading, spacing: 6) {
            Text(channel.title)
                .font(compact ? .headline : .title2.weight(.semibold))
                .foregroundStyle(Palette.text)
                .accessibilityIdentifier("preview.channel")
            if let programme = currentPreviewProgramme(for: channel) {
                Text(programme.title)
                    .font(.subheadline)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(2)
            }
            if let previewNext, previewNext.channelID == channel.id {
                Text("Next  \(previewNext.title)")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }
        }
        return Group {
            if compact {
                HStack(spacing: 12) {
                    picture.frame(width: 143)
                    info
                    Spacer(minLength: 0)
                }
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    picture
                    info
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface)
    }

    private func currentPreviewProgramme(for channel: Channel) -> Programme? {
        previewProgramme?.channelID == channel.id ? previewProgramme : nil
    }

    private func channels(_ catalogue: Catalogue, margin: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text(catalogue.channels.first?.id.hasPrefix("xc:") == true ? "Provider channels" : "UK channels")
                        .font(.system(.largeTitle, weight: .bold))
                        .tracking(-0.8)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text(catalogue.channels.count.formatted())
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Palette.muted)
                        .accessibilityLabel("\(catalogue.channels.count) channels")
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: channelCardWidth), spacing: 9)], spacing: 9) {
                    ForEach(catalogue.channels) { channel in
                        Button {
                            chooseChannel(channel)
                        } label: {
                            HStack(spacing: 9) {
                                ChannelMark(channel: channel)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(channel.title).font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Palette.text)
                                    if !["General", "Undefined"].contains(channel.category) {
                                        Text(channel.category).font(.caption2)
                                            .foregroundStyle(Palette.muted)
                                            .lineLimit(1)
                                    }
                                }
                                .lineLimit(2)
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: channelCardHeight, alignment: .leading)
                        }
                        .buttonStyle(ControlStyle(selected: previewChannel?.id == channel.id))
                        .focused($channelFocus, equals: channel.id)
                        .accessibilityIdentifier("channel.\(channel.id)")
                    }
                }
            }
            .padding(.horizontal, margin)
            .padding(.vertical, 20)
        }
        .accessibilityIdentifier("channels.list")
    }

    private func details(_ selection: Selection, close: Bool) -> some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack {
                ChannelMark(channel: selection.channel)
                Text(selection.channel.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                Spacer(minLength: 0)
                if close {
                    Button { detail = nil } label: {
                        Image(systemName: "xmark").accessibilityLabel("Close details")
                    }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("details.close")
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    Text(selection.programme?.title ?? selection.channel.title)
                        .font(.title.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    if let programme = selection.programme {
                        Text(programme.timeRange)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Palette.muted)
                        if !programme.summary.isEmpty {
                            Text(programme.summary)
                                .font(.body)
                                .foregroundStyle(Palette.muted)
                        }
                    } else {
                        Text("No programme listing").font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    Button {
                        playing = selection
                    } label: {
                        Label("Watch channel", systemImage: "play.fill")
                    }
                    .buttonStyle(ControlStyle(primary: true))
                    .accessibilityIdentifier("details.player")
                    .focused($detailPlayFocused)
                    #if os(tvOS)
                    .onAppear { detailPlayFocused = true }
                    #endif
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(18)
        .background(Palette.surface)
    }

    private func player(_ selection: Selection, margin: CGFloat) -> some View {
        ChannelPicture(playback: playback, channel: selection.channel)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.ignoresSafeArea())
            .overlay(alignment: .topLeading) {
                HStack(spacing: 12) {
                    Button {
                        playing = nil
                    } label: {
                        Label(destination == .guide ? "Back to guide" : "Back to channels",
                              systemImage: "chevron.left")
                    }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("player.back")
                    .focused($playerClose)

                    Text(selection.channel.title)
                        .font(.subheadline.weight(.semibold))
                        .padding(10)
                        .background(Palette.background.opacity(0.8), in: RoundedRectangle(cornerRadius: 8))
                }
                .padding(margin)
            }
            .onAppear { playerClose = true }
            .onDisappear { detailPlayFocused = detail != nil }
    }
}
