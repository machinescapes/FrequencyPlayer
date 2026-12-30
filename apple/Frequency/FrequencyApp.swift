import SwiftUI
#if os(macOS)
import AppKit
#endif
#if !os(tvOS)
import UniformTypeIdentifiers
#endif

@main
struct FrequencyApp: App {
    init() {
        #if DEBUG
        if CommandLine.arguments.contains("--xc-fixture") && CommandLine.arguments.contains("--reset-preview-audio-fixture") {
            XCLineupStore.preferences.removeObject(forKey: "frequency.channels.previewAudio")
        }
        #endif
        #if os(macOS)
        if CommandLine.arguments.contains("--recorder-agent") {
            RecorderAgent.run()
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            FrequencyRoot()
                .preferredColorScheme(.dark)
        }
        #if os(macOS)
        .defaultSize(width: 1200, height: 800)
        .windowStyle(.hiddenTitleBar)
        .commands { RecordingCommands() }
        #endif
    }
}

#if os(macOS)
private struct ShowLibraryKey: FocusedValueKey {
    typealias Value = () -> Void
}

private extension FocusedValues {
    var showLibrary: (() -> Void)? {
        get { self[ShowLibraryKey.self] }
        set { self[ShowLibraryKey.self] = newValue }
    }
}

private struct RecordingCommands: Commands {
    @FocusedValue(\.showLibrary) var showLibrary
    var body: some Commands {
        CommandGroup(after: .windowArrangement) {
            Button("My Recordings") { showLibrary?() }
                .keyboardShortcut("3", modifiers: .command)
                .disabled(showLibrary == nil)
        }
    }
}
#endif

private enum Destination {
    case channels, guide, recordings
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
    @State private var lineup: XCLineup?
    @State private var categoryFilter: ChannelFilter = .all
    @State private var guideFilter: ChannelFilter = .all
    @State private var guideNowNext = false
    #if !os(tvOS)
    @State private var showingRecordings = false
    @State private var recording: Recording?
    @State private var recordingActionFocused = false
    @State private var recorder = RecorderClient()
    #endif
    @State private var showingSetup = false
    @State private var showingDemand = false
    private var providerOnly: Bool {
        #if os(macOS) && DEBUG
        XCLocalProvider.file != nil
        #else
        false
        #endif
    }
    @State private var needsProvider = false
    @State private var catalogueGeneration = UUID()
    @State private var catalogue: Catalogue?
    @Environment(\.scenePhase) private var scenePhase
    @State private var clock: GuideTime?
    @State private var failure: String?
    @State private var destination: Destination = initialDestination
    private static var initialDestination: Destination {
        let args = CommandLine.arguments
        #if DEBUG && os(macOS)
        if args.contains("--recordings") { return .recordings }
        #endif
        if args.contains("--guide") { return .guide }
        return .channels
    }

    @State private var favouriteIDs: Set<String> = []
    @State private var favouriteKey = "frequency.favourites.uk"
    @State private var favouriteOrder: [String] = []
    private var favouriteOrderKey: String { favouriteKey + ".order" }
    @State private var addingFavourites = false
    @State private var pendingRemoval: Channel?

    private func loadFavourites(for account: XCAccount?) {
        let source = account?.selectingCategory(nil).cacheKey ?? "uk"
        favouriteKey = "frequency.favourites." + source
        #if DEBUG
        if CommandLine.arguments.contains("--xc-fixture") && CommandLine.arguments.contains("--reset-home-fixture"),
           let fixture = UserDefaults(suiteName: "wtf.frequency.xc.fixture") {
            fixture.removeObject(forKey: favouriteKey)
            fixture.removeObject(forKey: favouriteOrderKey)
        }
        #endif
        favouriteIDs = Set(XCLineupStore.preferences.stringArray(forKey: favouriteKey) ?? [])
        // Older favourites were stored as an unordered set. Use the lineup until the first drag is saved.
        favouriteOrder = XCLineupStore.preferences.stringArray(forKey: favouriteOrderKey) ?? []
    }

    private func defaultGuideFilter(_ catalogue: Catalogue) -> ChannelFilter {
        catalogue.channels.contains { favouriteIDs.contains($0.id) } ? .favourites : .all
    }

    private func saveFavouriteOrder(_ ids: [String]) {
        favouriteOrder = ids
        XCLineupStore.preferences.set(ids, forKey: favouriteOrderKey)
    }

    private func saveFavourites(_ ids: Set<String>) {
        if !favouriteOrder.isEmpty {
            saveFavouriteOrder(favouriteOrder.filter(ids.contains))
        }
        favouriteIDs = ids
        if let catalogue {
            let preferred = defaultGuideFilter(catalogue)
            if destination != .guide || (guideFilter == .favourites && preferred == .all) {
                guideFilter = preferred
            }
        }
        XCLineupStore.preferences.set(Array(ids), forKey: favouriteKey)
        if categoryFilter == .favourites, let catalogue {
            if defaultGuideFilter(catalogue) == .all {
                categoryFilter = .all
            } else if let previewChannel, !ids.contains(previewChannel.id) {
                self.previewChannel = nil
                channelFocus = nil
                if destination == .channels { focusChannelFilter() }
            }
        }
    }
    @State private var selectedChannel: Channel?
    @State private var previewChannel: Channel?
    @AppStorage("frequency.channels.previewAudio", store: XCLineupStore.preferences) private var previewAudioEnabled = true

    private var previewSuspended: Bool {
        #if !os(tvOS)
        if showingRecordings || destination == .recordings { return true }
        #endif
        return showingDemand || scenePhase == .background || showingSetup || addingFavourites || pendingRemoval != nil
    }

    private struct PreviewRequest: Equatable {
        let channel: String?
        let now: Int64?
    }
    @State private var previewProgramme: Programme?
    @State private var previewNext: Programme?
    @State private var playback = ChannelPlayback()
    #if os(macOS)
    @State private var popOut = PreviewPopOut()
    @FocusState private var channelsPopOutFocused: Bool
    @State private var restoringGuidePopOut = false
    #endif
    @FocusState private var channelFocus: String?
    @FocusState private var sourceTabFocused: Bool
    @State private var scrollToChannel: String?
    @State private var channelScroll = ScrollPosition()
    @State private var gridColumns = 1
    @FocusState private var channelFilterFocused: Bool
    @State private var focusFirstAfterFilter = false
    @State private var keyboardFilterIndex: Int?
    @State private var orderDraft: [Channel]?
    @State private var movingChannel: String?
    @State private var orderSelection: String?
    @State private var orderError: String?
    @State private var savingOrder = false

    private static let ukOrderKey = "frequency.uk.channelOrder"
    @State private var keyboardTarget: KeyboardTarget = initialDestination == .guide ? .guideTab : .channelsTab
    @State private var keyboardInUse = false
    @State private var guideKey: GuideKeyEvent?

    private enum KeyboardTarget { case channelsTab, guideTab, demandTab, recordingsTab, sourceTab, channelFilter, addFavourites, reorder, showAll, grid, previewAudio, previewFullScreen, previewPopOut, guide, guideRail }
    @State private var detail: Selection?
    @State private var playing: Selection?
    @FocusState private var guideTabFocused: Bool
    @FocusState private var channelsTabFocused: Bool
    private enum DetailControl: Hashable { case close, player, audio, popOut }
    @FocusState private var detailFocus: DetailControl?
    #if !os(macOS)
    @State private var guidePreviewAudioFocused = false
    #endif

    private var animated: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.22) }

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 900
            let margin: CGFloat = geometry.size.width < 590 ? 15 : 28
            ZStack {
                Palette.background.ignoresSafeArea()
                if destination == .recordings {
                    #if !os(tvOS)
                    VStack(spacing: 0) {
                        header(margin: margin)
                        Divider()
                        RecordingsView(client: recorder, playing: $recording) { showingRecordings = true }
                    }
                    .accessibilityHidden(recording != nil)
                    .allowsHitTesting(recording == nil)
                    if let recording, let source = recorder.source(for: recording) {
                        RecordingPlayer(job: recording, source: source) { self.recording = nil }
                            .zIndex(3)
                    }
                    #endif
                } else if let catalogue, let clock {
                    VStack(spacing: 0) {
                        header(margin: margin)
                        Rectangle().fill(Palette.border).frame(height: 1)
                        HStack(spacing: 0) {
                            browser(catalogue: catalogue, clock: clock, margin: margin, wide: wide)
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
                } else if needsProvider {
                    ContentUnavailableView {
                        Label("Choose your channels", systemImage: "tv")
                    } description: {
                        Text(failure ?? "Sign in to your provider and save a channel list.")
                    } actions: {
                        Button("Source setup") { showingSetup = true }
                            .buttonStyle(ControlStyle(primary: true))
                            .accessibilityIdentifier("xc.openSetup")
                    }
                } else if let failure {
                    ContentUnavailableView("Guide unavailable", systemImage: "tv.slash", description: Text(failure))
                } else {
                    ProgressView("Loading channels")
                        .tint(Palette.accent)
                }
                #if !os(tvOS)
                if destination != .recordings && (catalogue == nil || clock == nil) {
                    VStack {
                        recorderButton(compact: false)
                        Spacer()
                    }.padding()
                }
                #endif
            }
        }
        .foregroundStyle(Palette.text)
        .animation(animated, value: destination)
        .animation(animated, value: detail)
        .animation(animated, value: playing)
        .animation(animated, value: previewChannel != nil)
        #if os(macOS)
        .focusedSceneValue(\.showLibrary, libraryCommand)
        .sheet(isPresented: $showingRecordings, onDismiss: {
            Task { await recorder.refresh() }
        }) { RecorderSettings() }
        #elseif os(iOS)
        .onChange(of: recorder.link) { _, link in
            if link == nil && destination == .recordings {
                recording = nil
                destination = .channels
                keyboardTarget = .channelsTab
            }
        }
        .sheet(isPresented: $showingRecordings) {
            RecorderPairing(client: recorder)
                .preferredColorScheme(.dark)
        }
        #endif
        #if os(macOS)
        .sheet(isPresented: $showingDemand) { demandView }
        #else
        .fullScreenCover(isPresented: $showingDemand) { demandView }
        #endif
        .sheet(isPresented: $showingSetup) {
            XCSetup(account: account, lineup: lineup, savedChannels: catalogue?.channels ?? [],
                    connect: saveLineup, signOut: signOut, providerOnly: providerOnly)
        }
        .sheet(isPresented: $addingFavourites) {
            if let catalogue {
                FavouritePicker(channels: catalogue.channels, selection: favouriteIDs, save: saveFavourites)
            }
        }
        .alert("Remove from favourites?", isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        ), presenting: pendingRemoval) { channel in
            Button("Remove", role: .destructive) {
                saveFavourites(favouriteIDs.subtracting([channel.id]))
            }.accessibilityIdentifier("channels.removeFavourite")
            Button("Cancel", role: .cancel) {}
        } message: { channel in
            Text("\(channel.title) will still be available in Channels and Guide.")
        }
        .onDisappear {
            #if os(macOS)
            popOut.close(restore: false)
            #endif
            playback.stop()
        }
        .onChange(of: playing) { _, selection in
            if let selection {
                #if os(macOS)
                popOut.close(restore: false)
                detailFocus = nil
                #else
                guidePreviewAudioFocused = false
                #endif
                playback.tune(selection.channel, store: store, preview: false)
            } else {
                resumePreview()
                #if os(tvOS)
                if destination != .guide { channelFocus = previewChannel?.id }
                #endif
            }
        }
        .onChange(of: destination) { _, new in
            keyboardFilterIndex = nil
            if new == .guide, detail == nil, let catalogue { guideFilter = defaultGuideFilter(catalogue) }
            resumePreview()
        }
        .onChange(of: detail?.channel.id) { _, _ in
            #if os(macOS)
            if detail == nil { detailFocus = nil }
            #else
            guidePreviewAudioFocused = false
            #endif
            if detail == nil && keyboardTarget == .guideRail { keyboardTarget = .guide }
            if destination == .guide { resumePreview() }
        }
        .onChange(of: guideFilter) { _, filter in
            #if os(macOS)
            if restoringGuidePopOut { restoringGuidePopOut = false; return }
            #endif
            if let selectedChannel, !filter.includes(selectedChannel, favourites: favouriteIDs) {
                self.selectedChannel = nil
            }
            if destination == .guide { detail = nil }
        }
        .onChange(of: categoryFilter) { _, _ in
            keyboardFilterIndex = nil
            guard let catalogue, destination == .channels else { return }
            let first = channelSections(catalogue).first?.channels.first
            if orderDraft == nil {
                if focusFirstAfterFilter, let first {
                    focusGridChannel(first)
                    scrollToChannel = "channels.top"
                } else {
                    if let previewChannel, !visibleChannels(catalogue).contains(where: { $0.id == previewChannel.id }) {
                        self.previewChannel = nil
                        resumePreview()
                    }
                    scrollToChannel = "channels.top"
                    focusChannelFilter()
                }
            }
            focusFirstAfterFilter = false
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                let current = Date.now
                if let catalogue, let live = clock?.live {
                    clock = GuideTime(snapshot: catalogue.snapshot, current: current, live: live)
                }
                let seconds = current.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                do { try await Task.sleep(for: .seconds(60 - seconds)) }
                catch { return }
            }
        }
        .onChange(of: previewChannel?.id) { _, id in
            previewProgramme = nil
            previewNext = nil
            if id == nil && keyboardTargetIsPreview { focusChannelFilter() }
            if destination == .channels { resumePreview() }
        }
        .onChange(of: previewAudioEnabled) { _, enabled in
            if playing == nil { playback.setPreviewAudioEnabled(enabled) }
        }
        .onChange(of: previewSuspended) { _, _ in resumePreview() }
        .task(id: PreviewRequest(channel: previewChannel?.id, now: clock?.now)) {
            guard let channel = previewChannel, let clock else { return }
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
            if destination != .guide, playing == nil, orderDraft == nil, let id,
               let channel = catalogue?.channels.first(where: { $0.id == id }) {
                previewChannel = channel
            }
        }
        #endif
        .task { await restoreCatalogue() }
        #if !os(tvOS)
        .background {
            HardwareKeyboard(active: !showingDemand && !recordingActionFocused && destination != .recordings && !showingSetup && !showingRecordings && !addingFavourites && pendingRemoval == nil, handle: handleKeyboard)
                .frame(width: 1, height: 1)
                .accessibilityHidden(true)
        }
        #endif
        #if os(tvOS)
        .defaultFocus($channelsTabFocused, true)
        .onExitCommand {
            if playing != nil { playing = nil }
            else if detail != nil { detail = nil }
            else if movingChannel != nil { movingChannel = nil }
            else if orderDraft != nil { discardOrder() }
            else { destination = .channels; channelsTabFocused = true }
        }
        #endif
    }

    #if !os(tvOS)
    #if os(macOS)
    private var libraryCommand: (() -> Void)? {
        guard !previewSuspended, orderDraft == nil, playing == nil else { return nil }
        return openRecorder
    }
    #endif

    private func openRecorder() {
        guard recorder.source() != nil else { showingRecordings = true; return }
        #if os(macOS)
        popOut.close(restore: false)
        #endif
        detail = nil
        destination = .recordings
        keyboardInUse = false
        keyboardTarget = .recordingsTab
    }

    private func recorderButton(compact: Bool) -> some View {
        #if os(macOS)
        let compact = false
        #endif
        let paired = recorder.source() != nil
        let title = paired ? "My Recordings" : "Recorder settings"
        return Button(action: openRecorder) {
            if compact || !paired {
                Image(systemName: paired ? "play.rectangle.on.rectangle" : "record.circle")
            } else {
                Text(title)
            }
        }
        .buttonStyle(ControlStyle(selected: destination == .recordings,
                                  keyboardFocus: keyboardInUse && keyboardTarget == .recordingsTab))
        .accessibilityLabel(title)
        .accessibilityIdentifier(paired ? "nav.recordings" : "nav.recorderSettings")
        .accessibilityAddTraits(destination == .recordings ? .isSelected : [])
        .disabled(orderDraft != nil || savingOrder)
    }
    #endif

    private func restoreCatalogue() async {
        guard catalogue == nil else { return }
        #if DEBUG && os(iOS) && targetEnvironment(simulator)
        if CommandLine.arguments.contains("--recorder-trial"),
           let data = try? Data(contentsOf: URL.documentsDirectory.appendingPathComponent("trial.json")),
           let link = try? JSONDecoder().decode(RecorderLink.self, from: data) {
            do {
                recorder.link = link
                let fixture = try XCAccount(portal: "http://127.0.0.1:44187/agent", username: "demo",
                                            password: "demo-pass", userAgent: "Frequency Fixture Client/1.0")
                let provider = try GuideStore.provider(for: fixture)
                let channels = try await XCClient(account: fixture).channels()
                try await provider.installProvider(channels: channels, guide: nil)
                let local = try await provider.catalogue()
                account = fixture
                activate(provider, catalogue: local, live: true)
                if let channel = local.channels.first(where: { $0.id == "xc:911" }),
                   let programme = try await XCClient(account: fixture).shortGuide(channelID: channel.id, streamID: 911).first {
                    detail = Selection(channel: channel, programme: programme)
                }
            } catch { failure = error.localizedDescription }
            return
        }
        #endif
        #if DEBUG
        if CommandLine.arguments.contains("--xc-fixture") && CommandLine.arguments.contains("--od-fixture") {
            do {
                let port = ProcessInfo.processInfo.environment["FREQUENCY_XC_FIXTURE_PORT"] ?? "44187"
                let fixture = try XCAccount(portal: "http://127.0.0.1:\(port)/agent", username: "demo",
                                            password: "demo-pass", userAgent: "Frequency Fixture Client/1.0")
                let provider = try GuideStore.provider(for: fixture)
                try await provider.installProvider(channels: XCClient(account: fixture).channels(), guide: nil)
                account = fixture
                activate(provider, catalogue: try await provider.catalogue(), live: true)
                if CommandLine.arguments.contains("--od-open") { openDemand() }
            } catch { failure = error.localizedDescription }
            return
        }
        #endif
        let review = ProcessInfo.processInfo.arguments.contains("--offline-review")
        let saved = review ? nil : try? XCKeychain.load()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--xc-live-debug") {
            showingSetup = true
        }
        #endif
        if !providerOnly {
            do {
                let result = try await store.catalogue()
                clock = GuideTime(snapshot: result.snapshot)
                loadFavourites(for: nil)
                catalogue = orderedCatalogue(result, live: false)
                categoryFilter = defaultGuideFilter(result)
                guideFilter = defaultGuideFilter(result)
            } catch {
                failure = error.localizedDescription
            }
        }
        guard let saved else {
            if providerOnly {
                needsProvider = true
                showingSetup = true
            }
            return
        }
        account = saved
        lineup = XCLineupStore.load(for: saved)
        if let provider = try? GuideStore.provider(for: saved),
           let cached = try? await provider.catalogue() {
            activate(provider, catalogue: orderedCatalogue(cached, live: true), live: true)
            if lineup == nil, let categoryID = saved.categoryID,
               !cached.channels.contains(where: \.hasGuide),
               let categories = try? await XCClient(account: saved).categories(),
               let category = categories.first(where: { $0.id == categoryID }),
               !showingSetup, playing == nil {
                var migrated = XCLineup(account: saved)
                migrated.groups = [.init(id: categoryID, name: category.name, included: nil)]
                migrated.order = cached.channels.compactMap { Int($0.id.dropFirst(3)) }
                try? await saveLineup(saved, migrated)
            }
        } else {
            do {
                if let lineup {
                    try await saveLineup(saved, lineup)
                } else if saved.categoryID != nil {
                    try await connectProvider(saved)
                } else {
                    needsProvider = true
                    showingSetup = true
                }
            } catch {
                if providerOnly {
                    needsProvider = true
                    failure = "Could not restore your channel list. Open Source setup to reconnect."
                }
            }
        }
    }

    @ViewBuilder private var demandView: some View {
        if let account { OnDemandView(account: account).id(account.cacheKey) }
    }

    private func openDemand() {
        guard account != nil, orderDraft == nil, playing == nil else { return }
        #if os(macOS)
        popOut.close(restore: false)
        #endif
        playback.stop()
        showingDemand = true
    }

    private func header(margin: CGFloat) -> some View {
        HStack(spacing: 9) {
            if margin > 15 && (account == nil || margin > 24) {
                Image("FrequencyWordmark")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 144, maxHeight: 27, alignment: .leading)
                    .accessibilityLabel("Frequency")
            }
            Spacer(minLength: 2)
            Button("Channels") { destination = .channels; detail = nil; keyboardTarget = .channelsTab }
                .buttonStyle(ControlStyle(selected: destination == .channels,
                                          keyboardFocus: keyboardInUse && keyboardTarget == .channelsTab))
                .accessibilityIdentifier("nav.channels")
                .disabled(orderDraft != nil || savingOrder)
                #if os(tvOS)
                .focused($channelsTabFocused)
                #endif
                .accessibilityAddTraits(destination == .channels ? .isSelected : [])
                #if os(tvOS)
                .onMoveCommand { direction in
                    if direction == .down, destination == .channels {
                        channelFocus = previewChannel?.id ?? catalogue.flatMap { channelSections($0).first?.channels.first?.id }
                    }
                }
                #endif
            Button("Guide") { destination = .guide; keyboardTarget = .guide }
                .buttonStyle(ControlStyle(selected: destination == .guide,
                                          keyboardFocus: keyboardInUse && keyboardTarget == .guideTab))
                .accessibilityIdentifier("nav.guide")
                .disabled(orderDraft != nil || savingOrder)
                #if os(tvOS)
                .focused($guideTabFocused)
                #endif
                .accessibilityAddTraits(destination == .guide ? .isSelected : [])
            if account != nil {
                Button(action: openDemand) {
                    if margin <= 15 { Image(systemName: "film.stack") }
                    else { Text("On Demand") }
                }
                .buttonStyle(ControlStyle(keyboardFocus: keyboardInUse && keyboardTarget == .demandTab))
                .accessibilityIdentifier("nav.demand")
                .accessibilityLabel("On Demand")
                .disabled(orderDraft != nil || savingOrder)
            }
            #if !os(tvOS)
            recorderButton(compact: margin <= 15)
            #endif
            Button { showingSetup = true } label: {
                Image(systemName: "person.crop.circle")
                    .accessibilityLabel("Source setup")
            }
            .buttonStyle(ControlStyle(keyboardFocus: keyboardInUse && keyboardTarget == .sourceTab))
            .accessibilityIdentifier("nav.source")
            .disabled(orderDraft != nil || savingOrder)

        }
        .padding(.horizontal, margin)
        .padding(.top, 9)
        .padding(.bottom, 12)
    }

    private func connectProvider(_ credentials: XCAccount) async throws {
        let client = XCClient(account: credentials)
        let channels = try await client.channels()
        try await installProvider(credentials, channels: channels)
    }

    private func saveLineup(_ credentials: XCAccount, _ lineup: XCLineup) async throws {
        let merged = credentials.selectingCategory(nil)
        let channels = try await lineup.resolve(with: merged)
        try await installProvider(merged, channels: channels)
        try XCLineupStore.save(lineup)
        self.lineup = lineup

    }

    private func installProvider(_ credentials: XCAccount, channels: [XCChannel]) async throws {
        let client = XCClient(account: credentials)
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

    private func signOut() throws {
        try XCKeychain.remove()
        #if os(macOS)
        popOut.close(restore: false)
        #endif
        playback.stop()
        account = nil
        lineup = nil
        if providerOnly {
            catalogue = nil
            clock = nil
            store = GuideStore()
            needsProvider = true
            failure = nil
            return
        }
        Task {
            let builtIn = GuideStore()
            if let result = try? await builtIn.catalogue() {
                activate(builtIn, catalogue: result, live: false)
            }
        }
    }

    private func activate(_ store: GuideStore, catalogue: Catalogue, live: Bool) {
        needsProvider = false
        failure = nil
        #if os(macOS)
        popOut.close(restore: false)
        #endif
        playback.stop()
        detail = nil
        playing = nil
        previewChannel = nil
        previewProgramme = nil
        selectedChannel = nil
        loadFavourites(for: live ? account : nil)
        categoryFilter = defaultGuideFilter(catalogue)
        guideFilter = defaultGuideFilter(catalogue)
        guideNowNext = false
        self.store = store
        self.catalogue = live ? catalogue : orderedCatalogue(catalogue, live: false)
        clock = GuideTime(snapshot: catalogue.snapshot, live: live)
        catalogueGeneration = UUID()
        if destination != .recordings {
            destination = Self.initialDestination
            keyboardTarget = destination == .guide ? .guideTab : .channelsTab
        }
    }

    private func browser(catalogue: Catalogue, clock: GuideTime, margin: CGFloat, wide: Bool) -> some View {
        let filtered = guideFilter.channels(in: catalogue, favourites: favouriteIDs, favouriteOrder: favouriteOrder)
        let guide = Catalogue(channels: filtered, snapshot: catalogue.snapshot)
        return ZStack {
            channelBrowser(catalogue, margin: margin)
                .opacity(destination == .guide ? 0 : 1)
                .accessibilityHidden(destination == .guide)
                .allowsHitTesting(destination != .guide)
                .disabled(destination == .guide || playing != nil)

            GuideView(catalogue: guide, clock: clock, store: store,
                      filter: $guideFilter, categories: catalogue.categoryNames, nowNext: $guideNowNext,
                      addFavourites: { addingFavourites = true },
                      selectedChannel: $selectedChannel,
                      isActive: destination == .guide && (detail == nil || (wide && keyboardTarget == .guideRail)) && playing == nil,
                      railFocused: wide && keyboardTarget == .guideRail,
                      selectRail: { channel, programme in
                          // A persistent sidebar previews the row; only a modal sheet owns input.
                          detailFocus = nil
                          keyboardTarget = wide ? .guideRail : .guide
                          selectedChannel = channel
                          detail = Selection(channel: channel, programme: programme)
                      },
                      keyboardEvent: guideKey,
                      focusTabs: { guideTabFocused = true; keyboardTarget = .guideTab }) { channel, programme in
                keyboardTarget = .guide
                selectedChannel = channel
                detail = Selection(channel: channel, programme: programme)
            }
            .onChange(of: wide) { _, expanded in
                if !expanded && keyboardTarget == .guideRail { keyboardTarget = .guide }
            }
            // Window row ranges can be identical even when every channel in them changed.
            .id(guideFilter)
            .id(guideFilter == .favourites ? filtered.map(\.id) : [])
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

    private var channelTitleFont: Font {
        #if os(tvOS)
        .title3.weight(.bold)
        #else
        .headline.weight(.bold)
        #endif
    }

    private var channelSectionFont: Font {
        #if os(tvOS)
        .title3.weight(.semibold)
        #else
        .headline
        #endif
    }

    private func resumePreview() {
        guard playing == nil else { return }
        #if os(macOS)
        guard popOut.channelID == nil else { return }
        #endif
        if orderDraft != nil || previewSuspended {
            playback.stop()
            return
        }
        let channel = destination == .guide ? detail?.channel : previewChannel
        if let channel {
            playback.tune(channel, store: store, preview: true,
                          previewAudioEnabled: previewAudioEnabled)
        } else {
            playback.stop()
        }
    }

    private func chooseChannel(_ channel: Channel) {
        selectedChannel = channel
        keyboardFilterIndex = nil
        keyboardTarget = .grid
        keyboardInUse = false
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

    #if !os(tvOS)
    private func handleKeyboard(_ key: FrequencyKey) -> Bool {
        guard !showingDemand, !showingSetup, !showingRecordings, !addingFavourites, pendingRemoval == nil else { return false }
        if savingOrder { return true }
        keyboardInUse = true
        if let orderDraft {
            if key == .escape { discardOrder(); return true }
            guard let current = orderDraft.firstIndex(where: { $0.id == (movingChannel ?? orderSelection) }) else { return true }
            if key == .activate {
                movingChannel = movingChannel == nil ? orderDraft[current].id : nil
                return true
            }
            let step = key == .up ? -gridColumns : key == .down ? gridColumns : key == .left ? -1 : 1
            let next = min(max(0, current + step), orderDraft.count - 1)
            if let movingChannel {
                moveChannel(movingChannel, to: orderDraft[next].id, scroll: true)
            } else {
                orderSelection = orderDraft[next].id
                scrollToChannel = orderSelection
            }
            return true
        }
        if playing != nil {
            switch key {
            case .escape: playing = nil
            case .activate: playback.togglePlayback()
            case .left: playback.skip(seconds: -10)
            case .right: playback.skip(seconds: 10)
            default: return false
            }
            return true
        }
        if destination == .guide, keyboardTarget == .guideRail, detail != nil, detailFocus == nil {
            switch key {
            case .up, .down: guideKey = GuideKeyEvent(key: key)
            case .right, .escape:
                keyboardTarget = .guide
                detail = nil
            case .activate: playing = detail
            case .left: break // The channel column is the left edge.
            }
            return true
        }
        if let detail {
            #if os(macOS)
            // AppKit's key monitor runs before the focused SwiftUI button. Use
            // the same focus for native Tab, directional keys and activation.
            switch key {
            case .escape: self.detail = nil
            case .right:
                if detailFocus != .popOut { detailFocus = detailFocus == .audio ? .popOut : .audio }
            case .left: detailFocus = detailFocus == .popOut ? .audio : .player
            case .activate:
                switch detailFocus {
                case .close: self.detail = nil
                case .audio: previewAudioEnabled.toggle()
                case .popOut: showPopOut(detail, from: .guide)
                case .player, nil: playing = detail
                }
            default: return false
            }
            #else
            switch key {
            case .escape: self.detail = nil
            case .right: guidePreviewAudioFocused = true
            case .left: guidePreviewAudioFocused = false
            case .activate:
                if guidePreviewAudioFocused { previewAudioEnabled.toggle() }
                else { playing = detail }
            default: return false
            }
            #endif
            return true
        }
        if keyboardTarget == .guide && destination == .guide {
            if key == .escape { keyboardTarget = .guideTab }
            else { guideKey = GuideKeyEvent(key: key) }
            return true
        }
        if destination == .channels, let catalogue, let index = keyboardFilterIndex {
            let options = channelFilterOptions(catalogue)
            let current = min(index, options.count - 1)
            switch key {
            case .activate: chooseChannelFilter(options[current].filter)
            case .escape, .left, .right:
                keyboardFilterIndex = nil
                scrollToChannel = "channels.top"
            case .up, .down:
                let next = min(max(0, current + (key == .up ? -1 : 1)), options.count - 1)
                keyboardFilterIndex = next
                scrollToChannel = "channels.filter.\(next)"
            }
            return true
        }
        if destination == .channels && keyboardTargetIsPreview {
            #if os(macOS)
            if keyboardTarget == .previewPopOut {
                switch key {
                case .activate:
                    if let previewChannel {
                        showPopOut(Selection(channel: previewChannel, programme: currentPreviewProgramme(for: previewChannel)), from: .channels)
                    }
                    return true
                case .left: keyboardTarget = .previewFullScreen; return true
                case .right: return true
                default: break
                }
            } else if keyboardTarget == .previewFullScreen && key == .right {
                keyboardTarget = .previewPopOut
                return true
            }
            #endif
            switch key {
            case .activate:
                if keyboardTarget == .previewAudio { previewAudioEnabled.toggle() }
                else if let previewChannel { watch(previewChannel) }
            case .left where keyboardTarget == .previewFullScreen: keyboardTarget = .previewAudio
            case .left, .escape, .up, .down:
                keyboardTarget = .grid
                if key == .up || key == .down { return handleKeyboard(key) }
            case .right: keyboardTarget = .previewFullScreen
            }
            return true
        }
        if keyboardTarget == .grid, destination == .channels, let catalogue {
            let rows = channelSections(catalogue).flatMap { section in
                stride(from: 0, to: section.channels.count, by: gridColumns).map {
                    Array(section.channels[$0..<min($0 + gridColumns, section.channels.count)])
                }
            }
            guard let first = rows.first?.first else { focusChannelFilter(); return true }
            guard let row = rows.firstIndex(where: { $0.contains(where: { $0.id == previewChannel?.id }) }),
                  let column = rows[row].firstIndex(where: { $0.id == previewChannel?.id }) else {
                if key == .activate { watch(first) } else { focusGridChannel(first) }
                return true
            }
            switch key {
            case .activate: watch(rows[row][column])
            case .escape: keyboardTarget = .channelsTab
            case .up where row == 0: focusChannelFilter(); scrollToChannel = "channels.top"
            case .down where row == rows.count - 1 && categoryFilter == .favourites:
                keyboardTarget = .showAll
                scrollToChannel = "channels.footer"
            case .up: focusGridChannel(rows[row - 1][min(column, rows[row - 1].count - 1)])
            case .down where row + 1 < rows.count:
                focusGridChannel(rows[row + 1][min(column, rows[row + 1].count - 1)])
            case .left where column > 0: focusGridChannel(rows[row][column - 1])
            case .right where column + 1 < rows[row].count: focusGridChannel(rows[row][column + 1])
            case .right: keyboardTarget = .previewAudio
            default: break
            }
            return true
        }
        switch (keyboardTarget, key) {
        case (.channelsTab, .right): keyboardTarget = .guideTab; guideTabFocused = true
        case (.guideTab, .right): keyboardTarget = account == nil ? .recordingsTab : .demandTab
        case (.demandTab, .activate), (.demandTab, .down): openDemand()
        case (.demandTab, .left): keyboardTarget = .guideTab; guideTabFocused = true
        case (.demandTab, .right), (.sourceTab, .left): keyboardTarget = .recordingsTab
        case (.recordingsTab, .activate): openRecorder()
        case (.recordingsTab, .right): keyboardTarget = .sourceTab; sourceTabFocused = true
        case (.recordingsTab, .left):
            keyboardTarget = account == nil ? .guideTab : .demandTab
            guideTabFocused = account == nil
        case (.guideTab, .left): keyboardTarget = .channelsTab; channelsTabFocused = true
        case (.channelsTab, .activate): destination = .channels
        case (.guideTab, .activate), (.guideTab, .down):
            destination = .guide
            keyboardTarget = .guide
        case (.sourceTab, .activate): showingSetup = true
        case (.channelsTab, .down), (.channelFilter, .down):
            destination = .channels
            if let catalogue, let first = channelSections(catalogue).first?.channels.first {
                focusGridChannel(first)
            } else if keyboardTarget == .channelFilter && categoryFilter == .favourites {
                keyboardTarget = .showAll
                scrollToChannel = "channels.footer"
            } else { focusChannelFilter() }
        case (.channelFilter, .activate):
            guard let catalogue else { return false }
            let index = channelFilterOptions(catalogue).firstIndex { $0.filter == categoryFilter } ?? 0
            keyboardFilterIndex = index
            scrollToChannel = "channels.filter.\(index)"
        case (.channelFilter, .up): keyboardTarget = .addFavourites
        case (.channelFilter, .escape), (.addFavourites, .up), (.reorder, .up): keyboardTarget = .channelsTab
        case (.addFavourites, .down), (.reorder, .down): focusChannelFilter()
        case (.addFavourites, .activate): addingFavourites = true
        case (.addFavourites, .right):
            if let catalogue, canReorder(visibleChannels(catalogue).count) { keyboardTarget = .reorder }
        case (.reorder, .left): keyboardTarget = .addFavourites
        case (.reorder, .activate):
            if let catalogue { startOrder(catalogue, startingAt: previewChannel?.id) }
        case (.showAll, .activate): showAllChannels()
        case (.showAll, .up):
            if let catalogue, let last = channelSections(catalogue).last?.channels.last { focusGridChannel(last) }
            else { focusChannelFilter(); scrollToChannel = "channels.top" }
        case (.showAll, .escape): focusChannelFilter(); scrollToChannel = "channels.top"
        default: return false
        }
        return true
    }
    #endif

    private func watch(_ channel: Channel) {
        selectedChannel = channel
        previewChannel = channel
        playing = Selection(channel: channel, programme: currentPreviewProgramme(for: channel))
    }

    private func channelFilterOptions(_ catalogue: Catalogue) -> [(title: String, filter: ChannelFilter)] {
        [("All channels", .all), ("Favourites", .favourites)] +
            Set(catalogue.channels.map(\.browserCategory)).sorted().map { ($0, .category($0)) }
    }

    private func chooseChannelFilter(_ filter: ChannelFilter) {
        keyboardFilterIndex = nil
        categoryFilter = filter
        focusChannelFilter()
        scrollToChannel = "channels.top"
    }

    private func showAllChannels() {
        focusFirstAfterFilter = true
        categoryFilter = .all
    }

    private func canReorder(_ count: Int) -> Bool { count > 1 || categoryFilter != .favourites }

    private func focusChannelFilter() {
        keyboardTarget = .channelFilter
        #if os(tvOS)
        channelFilterFocused = true
        #endif
    }

    private func focusGridChannel(_ channel: Channel) {
        keyboardTarget = .grid
        previewChannel = channel
        scrollToChannel = channel.id
        #if os(tvOS)
        channelFocus = channel.id
        #endif
    }

    private func channelSections(_ catalogue: Catalogue) -> [(name: String, channels: [Channel])] {
        let groups = Dictionary(grouping: visibleChannels(catalogue), by: \.browserCategory)
        return groups.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { ($0, groups[$0, default: []]) }
    }

    private func visibleChannels(_ catalogue: Catalogue) -> [Channel] {
        if case .category(let name) = categoryFilter { return catalogue.channels.filter { $0.browserCategory == name } }
        return categoryFilter.channels(in: catalogue, favourites: favouriteIDs, favouriteOrder: favouriteOrder)
    }

    private func channelBrowser(_ catalogue: Catalogue, margin: CGFloat) -> some View {
        GeometryReader { geometry in
            if geometry.size.width >= 770 {
                HStack(spacing: 0) {
                    channels(catalogue, margin: margin)
                        #if os(tvOS)
                        .focusSection()
                        #endif
                    Group {
                        if let previewChannel, playing == nil, orderDraft == nil {
                            previewSidebar(previewChannel, compact: false)
                                #if os(tvOS)
                                .focusSection()
                                #endif
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: geometry.size.width >= 1400 ? 405 : 310)
                }
            } else {
                VStack(spacing: 0) {
                    channels(catalogue, margin: margin)
                    if let previewChannel, playing == nil, orderDraft == nil {
                        previewSidebar(previewChannel, compact: true)
                    }
                }
            }
        }
    }

    private var keyboardTargetIsPreview: Bool {
        keyboardTarget == .previewAudio || keyboardTarget == .previewFullScreen || keyboardTarget == .previewPopOut
    }

    #if os(macOS)
    private func showPopOut(_ selection: Selection, from origin: Destination) {
        if popOut.channelID != nil { popOut.bringForward(); return }
        let originalCategory = categoryFilter
        let originalGuideFilter = guideFilter
        let originalGeneration = catalogueGeneration
        // Resume only if the inline picture has not already tuned this channel.
        if playback.channelID != selection.channel.id { resumePreview() }
        popOut.show(channel: selection.channel, playback: playback, owner: NSApp.keyWindow) {
            guard catalogueGeneration == originalGeneration else { return }
            if orderDraft != nil || previewSuspended { resumePreview(); return }
            destination = origin
            if origin == .guide {
                restoringGuidePopOut = guideFilter != originalGuideFilter
                guideFilter = originalGuideFilter
                keyboardTarget = .guide
                selectedChannel = selection.channel
                detail = selection
                detailFocus = .popOut
            } else {
                focusFirstAfterFilter = false
                categoryFilter = originalCategory
                selectedChannel = selection.channel
                previewChannel = selection.channel
                keyboardTarget = .previewPopOut
                channelsPopOutFocused = true
            }
        }
    }

    private func popOutButton(for selection: Selection, from origin: Destination) -> some View {
        let guide = origin == .guide
        let detached = popOut.channelID != nil
        let title = detached ? "Show preview window" : "Pop out preview"
        let button = Button {
            showPopOut(selection, from: origin)
        } label: {
            Image(systemName: "macwindow.on.rectangle")
        }
        .buttonStyle(PreviewIconStyle(keyboardFocus: keyboardInUse && (guide ? detailFocus == .popOut : keyboardTarget == .previewPopOut)))
        .accessibilityLabel(title)
        .accessibilityIdentifier(guide ? "details.popOut" : "preview.popOut")
        return Group {
            if guide { button.focusable().focused($detailFocus, equals: .popOut) }
            else { button.focused($channelsPopOutFocused) }
        }
    }
    #endif

    private var previewIsDetached: Bool {
        #if os(macOS)
        popOut.channelID != nil
        #else
        false
        #endif
    }

    private func previewPicture<Controls: View>(_ channel: Channel, id: String,
                                                 @ViewBuilder controls: () -> Controls) -> some View {
        Group {
            if previewIsDetached {
                Color.black.overlay(alignment: .top) {
                    Text("Preview in separate window")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                        .padding(4)
                }
            } else {
                ChannelPicture(playback: playback, channel: channel,
                               controlsInset: PreviewIconStyle.target + 2 * PreviewIconStyle.overlayPadding)
            }
        }
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .accessibilityIdentifier(id)
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: 4, content: controls)
                    .padding(PreviewIconStyle.overlayPadding)
            }
    }

    private func previewAudioButton(keyboardFocus: Bool, id: String) -> some View {
        Button {
            if keyboardTarget == .guideRail { keyboardTarget = .guide }
            previewAudioEnabled.toggle()
        } label: {
            Image(systemName: previewAudioEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
        }
        .buttonStyle(PreviewIconStyle(selected: previewAudioEnabled, keyboardFocus: keyboardFocus))
        .accessibilityLabel("Preview audio")
        .accessibilityValue(previewAudioEnabled ? "On" : "Off")
        .accessibilityIdentifier(id)
    }

    private func previewFullScreenButton(keyboardFocus: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
        }
        .buttonStyle(PreviewIconStyle(keyboardFocus: keyboardFocus))
        .accessibilityLabel("Open full screen")
        .accessibilityIdentifier(id)
    }

    private func previewSidebar(_ channel: Channel, compact: Bool) -> some View {
        let picture = previewPicture(channel, id: "preview.thumbnail") {
            previewAudioButton(keyboardFocus: keyboardInUse && keyboardTarget == .previewAudio, id: "preview.audio")
            previewFullScreenButton(keyboardFocus: keyboardInUse && keyboardTarget == .previewFullScreen, id: "preview.watch") {
                watch(channel)
            }
            #if os(macOS)
            popOutButton(for: Selection(channel: channel, programme: currentPreviewProgramme(for: channel)), from: .channels)
            #endif
        }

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
                    info
                    Spacer(minLength: 0)
                    picture.frame(width: 150)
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

    private func orderedCatalogue(_ catalogue: Catalogue, live: Bool) -> Catalogue {
        let ids = live ? (lineup?.order ?? []).map { "xc:\($0)" }
            : XCLineupStore.preferences.stringArray(forKey: Self.ukOrderKey) ?? []
        return Catalogue(channels: catalogue.channels.ordered(by: ids), snapshot: catalogue.snapshot)
    }

    private func startOrder(_ catalogue: Catalogue, startingAt id: String? = nil) {
        guard orderDraft == nil, !savingOrder else { return }
        orderError = nil
        if categoryFilter != .favourites, let account, lineup == nil {
            savingOrder = true
            Task {
                defer { savingOrder = false }
                do {
                    let categories = try await XCClient(account: account).categories()
                    var recovered = XCLineup(account: account)
                    recovered.restoreSelection(from: catalogue.channels, categories: categories, legacyCategoryID: account.categoryID)
                    guard !recovered.groups.isEmpty else {
                        orderError = "Save your channel list in Source setup before reordering."
                        return
                    }
                    try XCLineupStore.save(recovered)
                    lineup = recovered
                    editOrder(catalogue, startingAt: id)
                } catch {
                    orderError = error.localizedDescription
                }
            }
        } else {
            editOrder(catalogue, startingAt: id)
        }
    }

    private func editOrder(_ catalogue: Catalogue, startingAt id: String?) {
        if categoryFilter != .favourites { categoryFilter = .all }
        let editable = visibleChannels(catalogue)
        guard editable.count > 1 else { return }
        orderDraft = editable
        let start = editable.first(where: { $0.id == id }) ?? editable.first
        orderSelection = start?.id
        #if os(macOS)
        if popOut.channelID == nil { playback.stop() }
        #else
        playback.stop()
        #endif
        #if os(tvOS)
        channelFocus = start?.id
        #endif
    }

    private func discardOrder() {
        guard !savingOrder else { return }
        orderDraft = nil
        movingChannel = nil
        orderSelection = nil
        orderError = nil
        resumePreview()
    }

    private func moveChannel(_ id: String, to target: String, scroll: Bool = false) {
        guard id != target, var order = orderDraft,
              let from = order.firstIndex(where: { $0.id == id }),
              let to = order.firstIndex(where: { $0.id == target }) else { return }
        order.insert(order.remove(at: from), at: to)
        withAnimation(animated) { orderDraft = order }
        if scroll { scrollToChannel = id }
    }

    private func saveOrder() {
        guard let orderDraft, let catalogue, !savingOrder else { return }
        let ids = orderDraft.map(\.id)
        if categoryFilter == .favourites {
            // This is a device-local subset. Never replace the provider lineup with just the stars.
            if ids != visibleChannels(catalogue).map(\.id) { saveFavouriteOrder(ids) }
            discardOrder()
            return
        }
        guard ids != catalogue.channels.map(\.id) else { discardOrder(); return }
        savingOrder = true
        orderError = nil
        Task {
            do {
                if var lineup {
                    #if !os(tvOS)
                    let newer = try await XCSetupFolder.shared.newerSetup(than: lineup)
                    if newer != nil { throw XCLineupError.newerSetup }
                    #endif
                    lineup.order = ids.compactMap { Int($0.dropFirst(3)) }
                    lineup.updatedAt = .now
                    #if !os(tvOS)
                    try await XCSetupFolder.shared.write(lineup)
                    #endif
                    try XCLineupStore.save(lineup)
                    self.lineup = lineup
                } else {
                    XCLineupStore.preferences.set(ids, forKey: Self.ukOrderKey)
                }
                self.catalogue = Catalogue(channels: orderDraft, snapshot: catalogue.snapshot)
                catalogueGeneration = UUID()
                savingOrder = false
                discardOrder()
            } catch {
                savingOrder = false
                orderError = error.localizedDescription
            }
        }
    }

    private func channels(_ catalogue: Catalogue, margin: CGFloat) -> some View {
        let sourceTitle = catalogue.channels.first?.id.hasPrefix("xc:") == true ? "Provider channels" : "UK channels"
        let sections = channelSections(catalogue)
        let visible = orderDraft ?? visibleChannels(catalogue)
        return ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(categoryFilter == .favourites ? "Favourites" : sourceTitle)
                            .font(.system(.largeTitle, weight: .bold))
                            .tracking(-0.8)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 8)
                        Text(visible.count.formatted())
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Palette.muted)
                            .accessibilityLabel("\(visible.count) channels")
                    }
                    .id("channels.top")
                    if orderDraft == nil {
                        let options = channelFilterOptions(catalogue)
                        if let keyboardFilterIndex {
                            LazyVStack(alignment: .leading, spacing: 4) {
                                ForEach(options.indices, id: \.self) { index in
                                    Button(options[index].title) { chooseChannelFilter(options[index].filter) }
                                        .buttonStyle(ControlStyle(selected: categoryFilter == options[index].filter,
                                                                  keyboardFocus: keyboardFilterIndex == index))
                                        .id("channels.filter.\(index)")
                                }
                            }
                        }
                    }
                    if categoryFilter == .favourites && visible.isEmpty && orderDraft == nil {
                        VStack(spacing: 14) {
                            Image(systemName: "star").font(.largeTitle).foregroundStyle(Palette.accent)
                            Text("Choose your favourite channels").font(.headline)
                            Button("Add favourites") { addingFavourites = true }
                                .buttonStyle(ControlStyle(primary: true))
                                .accessibilityIdentifier("channels.addFavourites")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18))
                    }
                    if let orderError {
                        Text(orderError).foregroundStyle(Palette.muted)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: channelCardWidth), spacing: 9)], spacing: 9) {
                        if orderDraft == nil {
                            ForEach(sections, id: \.name) { group in
                                Section {
                                    ForEach(group.channels) { channel in
                                        channelCard(channel, catalogue: catalogue, visible: visible)
                                            .id(channel.id)
                                    }
                                } header: {
                                    Text(group.name)
                                        .font(channelSectionFont)
                                        .foregroundStyle(Palette.accent)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 6)
                                        .accessibilityAddTraits(.isHeader)
                                }
                            }
                        } else {
                            ForEach(visible) { channel in
                                channelCard(channel, catalogue: catalogue, visible: visible)
                                    .id(channel.id)
                            }
                        }
                    }
                    .onGeometryChange(for: Int.self) { proxy in
                        max(1, Int((proxy.size.width + 9) / (channelCardWidth + 9)))
                    } action: { gridColumns = $0 }
                    if categoryFilter == .favourites && orderDraft == nil {
                        Button("Show all channels", action: showAllChannels)
                            .buttonStyle(ControlStyle(keyboardFocus: keyboardInUse && keyboardTarget == .showAll))
                            .accessibilityIdentifier("channels.showAll")
                            .id("channels.footer")
                    }
                }
                .padding(.horizontal, margin)
                .padding(.vertical, 20)
            }
            .scrollPosition($channelScroll)
            .accessibilityIdentifier("channels.list")
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        if orderDraft == nil {
                            Button { addingFavourites = true } label: {
                                Label("Add favourites", systemImage: "star.badge.plus")
                            }
                            .buttonStyle(ControlStyle(keyboardFocus: keyboardInUse && keyboardTarget == .addFavourites))
                            .accessibilityIdentifier("channels.add")
                        }
                        if orderDraft != nil {
                            Button("Cancel") { discardOrder() }
                                .buttonStyle(ControlStyle())
                                .accessibilityIdentifier("channels.reorder.cancel")
                            Button("Done") { saveOrder() }
                                .buttonStyle(ControlStyle(primary: true))
                                .accessibilityIdentifier("channels.reorder.done")
                                #if !os(tvOS)
                                .keyboardShortcut(.return, modifiers: .command)
                                #endif
                        } else if canReorder(visible.count) {
                            Button("Reorder") { startOrder(catalogue, startingAt: previewChannel?.id) }
                                .buttonStyle(ControlStyle(keyboardFocus: keyboardInUse && keyboardTarget == .reorder))
                                .accessibilityIdentifier("channels.reorder")
                        }
                        if savingOrder { ProgressView().tint(Palette.accent) }
                    }
                    if orderDraft == nil {
                        let options = channelFilterOptions(catalogue)
                        ChannelFilterPicker(selection: $categoryFilter,
                                            categories: options.compactMap { option in
                                                if case .category(let name) = option.filter { return name }
                                                return nil
                                            }, allTitle: "All channels")
                            .accessibilityIdentifier("channels.category")
                            #if os(tvOS)
                            .focused($channelFilterFocused)
                            #else
                            .overlay {
                                if keyboardInUse && keyboardTarget == .channelFilter && keyboardFilterIndex == nil {
                                    RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.accent, lineWidth: 2)
                                        .allowsHitTesting(false)
                                }
                            }
                            #endif
                    }
                }
                #if os(tvOS)
                .disabled(savingOrder || movingChannel != nil)
                #else
                .disabled(savingOrder)
                #endif
                .padding(.horizontal, margin)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.background)
            }
            .onChange(of: scrollToChannel) { _, id in
                if let id {
                    if id == "channels.top" { channelScroll.scrollTo(edge: .top) }
                    else { reader.scrollTo(id) }
                    scrollToChannel = nil
                }
            }
        }
    }

    @ViewBuilder
    private func channelActions(_ channel: Channel, catalogue: Catalogue, visibleCount: Int) -> some View {
        if destination == .channels && (categoryFilter != .favourites || visibleCount > 1) {
            Button("Reorder") { startOrder(catalogue, startingAt: channel.id) }
        }
        if favouriteIDs.contains(channel.id) {
            Button(role: .destructive) { pendingRemoval = channel } label: {
                Label("Remove from favourites", systemImage: "star.slash")
            }
        } else {
            Button { saveFavourites(favouriteIDs.union([channel.id])) } label: {
                Label("Add to favourites", systemImage: "star")
            }
        }
    }

    private func channelCard(_ channel: Channel, catalogue: Catalogue, visible: [Channel]) -> some View {
        let button = Button {
            if pendingRemoval != nil { return }
            if orderDraft == nil { chooseChannel(channel) }
            else {
                #if os(tvOS)
                movingChannel = movingChannel == nil ? channel.id : nil
                #endif
            }
        } label: {
            Color.clear.aspectRatio(1, contentMode: .fit)
                .overlay {
                    VStack(alignment: .leading, spacing: 8) {
                        ChannelMark(channel: channel, fillsTile: true)
                        Text(channel.title)
                            .font(channelTitleFont)
                            .foregroundStyle(Palette.text)
                            .lineLimit(3)
                            .minimumScaleFactor(0.85)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 5)
                            .padding(.bottom, 3)
                    }
                    .padding(9)
                }
                .overlay(alignment: .topTrailing) {
                    if orderDraft != nil || favouriteIDs.contains(channel.id) {
                        Image(systemName: orderDraft != nil ? "line.3.horizontal" : "star.fill")
                            .foregroundStyle(orderDraft != nil ? Palette.muted : Palette.accent)
                            .padding(6)
                            .background(Palette.background.opacity(0.9), in: Circle())
                            .padding(11)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlStyle(
            selected: orderDraft == nil ? previewChannel?.id == channel.id : movingChannel == channel.id,
            keyboardFocus: keyboardInUse && (orderDraft == nil
                ? keyboardTarget == .grid && previewChannel?.id == channel.id
                : orderSelection == channel.id),
            squareTile: true
        ))
        .accessibilityIdentifier("channel.\(channel.id)")
        .accessibilityLabel(channel.title)
        .accessibilityValue(movingChannel == channel.id ? "Picked up" : (favouriteIDs.contains(channel.id) ? "Favourite" : ""))
        #if os(tvOS)
        .focused($channelFocus, equals: channel.id)
        .disabled(movingChannel != nil && movingChannel != channel.id)
        #endif

        #if os(tvOS)
        return button
            .disabled(savingOrder)
            .contextMenu {
                if orderDraft == nil {
                    channelActions(channel, catalogue: catalogue, visibleCount: visible.count)
                }
            }
            .onMoveCommand { direction in
                guard movingChannel == channel.id else { return }
                switch direction {
                case .up: moveChannel(channel, by: -gridColumns, in: visible)
                case .down: moveChannel(channel, by: gridColumns, in: visible)
                case .left: moveChannel(channel, by: -1, in: visible)
                case .right: moveChannel(channel, by: 1, in: visible)
                @unknown default: break
                }
            }
        #else
        return Group {
            if orderDraft != nil {
                button
                    .contentShape(Rectangle())
                    .onDrag {
                        movingChannel = channel.id
                        return NSItemProvider(object: channel.id as NSString)
                    }
                    .onDrop(of: [UTType.text], delegate: ChannelOrderDrop(
                        target: channel.id, moving: $movingChannel,
                        move: { moveChannel($0, to: channel.id) }
                    ))
                    .accessibilityActions {
                        Button("Move earlier") { moveChannel(channel, by: -1, in: visible) }
                        Button("Move later") { moveChannel(channel, by: 1, in: visible) }
                    }
            } else {
                button.contextMenu {
                    channelActions(channel, catalogue: catalogue, visibleCount: visible.count)
                }
            }
        }
        .disabled(savingOrder)
        #endif
    }

    private func moveChannel(_ channel: Channel, by step: Int, in order: [Channel]) {
        guard let index = order.firstIndex(where: { $0.id == channel.id }) else { return }
        let destination = min(max(0, index + step), order.count - 1)
        moveChannel(channel.id, to: order[destination].id, scroll: true)
    }

    private var guidePlayerHighlight: Bool {
        #if os(macOS)
        keyboardInUse && keyboardTarget != .guideRail && (detailFocus == nil || detailFocus == .player)
        #else
        keyboardInUse && keyboardTarget != .guideRail && !guidePreviewAudioFocused
        #endif
    }

    private func details(_ selection: Selection, close: Bool) -> some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack {
                ChannelMark(channel: selection.channel)
                Text(selection.channel.title)
                    .accessibilityIdentifier("details.channel")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                Spacer(minLength: 0)
                if close {
                    Button { detail = nil } label: {
                        Image(systemName: "xmark").accessibilityLabel("Close details")
                    }
                    .buttonStyle(ControlStyle())
                    .accessibilityIdentifier("details.close")
                    #if os(macOS)
                    .focusable()
                    .focused($detailFocus, equals: .close)
                    #endif
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    previewPicture(selection.channel, id: "details.thumbnail") {
                        previewFullScreenButton(keyboardFocus: guidePlayerHighlight, id: "details.player") {
                            playing = selection
                        }
                        #if os(macOS)
                        .focusable()
                        #endif
                        .focused($detailFocus, equals: .player)
                        #if os(tvOS)
                        .onAppear { detailFocus = .player }
                        #endif
                        #if os(macOS)
                        previewAudioButton(keyboardFocus: keyboardInUse && detailFocus == .audio, id: "details.previewAudio")
                            .focusable()
                            .focused($detailFocus, equals: .audio)
                        popOutButton(for: selection, from: .guide)
                        #else
                        previewAudioButton(keyboardFocus: keyboardInUse && guidePreviewAudioFocused, id: "details.previewAudio")
                        #endif
                    }
                    Text(selection.programme?.title ?? selection.channel.title)
                        .font(.title.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    if let programme = selection.programme {
                        Text(programme.timeRange)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Palette.muted)
                        #if !os(tvOS)
                        if let account, selection.channel.id.hasPrefix("xc:"),
                           programme.end > Int64(Date.now.timeIntervalSince1970) {
                            RecordAction(client: recorder, job: Recording(
                                provider: account.recordingProvider, channel: selection.channel.id,
                                station: selection.channel.title, title: programme.title,
                                start: programme.start, end: programme.end
                            ), open: openRecorder, handlingKeys: $recordingActionFocused)
                            .id(programme.id)
                        }
                        #endif
                        if !programme.summary.isEmpty {
                            Text(programme.summary)
                                .font(.body)
                                .foregroundStyle(Palette.muted)
                        }
                    } else {
                        Text("No programme listing").font(.subheadline).foregroundStyle(Palette.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(18)
        .background(Palette.surface)
        #if os(macOS)
        .onChange(of: detailFocus) { _, control in
            if control != nil && keyboardTarget == .guideRail { keyboardTarget = .guide }
        }
        #endif
    }

    private func player(_ selection: Selection, margin: CGFloat) -> some View {
        FullScreenPlayer(playback: playback, channel: selection.channel, margin: margin,
                         backTitle: destination == .guide ? "Back to guide" : "Back to channels") {
            playing = nil
        }
            .onDisappear {
                if detail != nil {
                    detailFocus = keyboardTarget == .guideRail ? nil : .player
                }
            }
    }
}


#if !os(tvOS)
private struct ChannelOrderDrop: DropDelegate {
    let target: String
    @Binding var moving: String?
    let move: (String) -> Void

    // iOS asks whether a destination accepts the drag before SwiftUI has
    // published the source binding. Validate the item type, then move local IDs only.
    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [UTType.text])
    }

    func dropEntered(info: DropInfo) {
        if let moving, moving != target { move(moving) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        guard moving != nil else { return false }
        moving = nil
        return true
    }
}
#endif


private extension Channel {
    var browserCategory: String { category.isEmpty ? "Other" : category }
}

private struct FavouritePicker: View {
    let channels: [Channel]
    @State private var selection: Set<String>
    let save: (Set<String>) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    init(channels: [Channel], selection: Set<String>, save: @escaping (Set<String>) -> Void) {
        self.channels = channels
        _selection = State(initialValue: selection)
        self.save = save
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Add favourites").font(.title2.bold())
                Spacer()
                Button("Done") {
                    save(selection)
                    dismiss()
                }
                .buttonStyle(ControlStyle(primary: true))
                .accessibilityIdentifier("favourites.done")
            }
            TextField("Search channels or categories", text: $query)
                .accessibilityIdentifier("favourites.search")
                .padding(12)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 9))
            ScrollView {
                LazyVStack(spacing: 8) {
                    let matches = channels.filter {
                        query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)
                            || $0.category.localizedCaseInsensitiveContains(query)
                    }
                    if matches.isEmpty { Text("No matching channels").foregroundStyle(Palette.muted) }
                    ForEach(matches) { channel in
                        let selected = selection.contains(channel.id)
                        Button {
                            if selected { selection.remove(channel.id) }
                            else { selection.insert(channel.id) }
                        } label: {
                            HStack {
                                ChannelMark(channel: channel)
                                VStack(alignment: .leading) {
                                    Text(channel.title)
                                    Text(channel.category).font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer()
                                Image(systemName: selected ? "star.fill" : "star")
                            }
                        }
                        .buttonStyle(ControlStyle(selected: selected))
                        .accessibilityIdentifier("favourite.\(channel.id)")
                        .accessibilityValue(selected ? "Favourite" : "Add")
                    }
                }
            }
        }
        .padding(22)
        .foregroundStyle(Palette.text)
        .background(Palette.background)
        #if os(macOS)
        .frame(minWidth: 450, minHeight: 480)
        #endif
    }
}
