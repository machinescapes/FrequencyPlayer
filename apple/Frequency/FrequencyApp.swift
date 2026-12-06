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
    @State private var catalogue: Catalogue?
    @State private var clock: GuideTime?
    @State private var failure: String?
    @State private var destination: Destination = CommandLine.arguments.contains("--guide") ? .guide : .channels
    @State private var selectedChannel: Channel?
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
        .task {
            guard catalogue == nil else { return }
            do {
                let result = try await store.catalogue()
                clock = GuideTime(snapshot: result.snapshot)
                catalogue = result
            } catch {
                failure = error.localizedDescription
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
            Button("Guide") { destination = .guide }
                .buttonStyle(ControlStyle(selected: destination == .guide))
                .accessibilityIdentifier("nav.guide")
                .focused($guideTabFocused)
                .accessibilityAddTraits(destination == .guide ? .isSelected : [])
        }
        .padding(.horizontal, margin)
        .padding(.top, 9)
        .padding(.bottom, 12)
    }

    private func browser(catalogue: Catalogue, clock: GuideTime, margin: CGFloat) -> some View {
        ZStack {
            channels(catalogue, margin: margin)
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

    private func channels(_ catalogue: Catalogue, margin: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text("UK channels")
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
                            selectedChannel = channel
                            destination = .guide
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
                        .buttonStyle(ControlStyle(selected: selectedChannel == channel))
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
                        Label("Player preview", systemImage: "play.fill")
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
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Button {
                    playing = nil
                } label: {
                    Label("Back to guide", systemImage: "chevron.left")
                }
                .buttonStyle(ControlStyle())
                .accessibilityIdentifier("player.back")
                .focused($playerClose)
                Spacer()
            }
            Spacer(minLength: 0)
            VStack(spacing: 15) {
                Image(systemName: "tv")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
                Text("Player preview")
                    .font(.headline)
                    .foregroundStyle(Palette.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RadialGradient(colors: [Palette.selected, Palette.surface, Palette.background],
                               center: .center, startRadius: 0, endRadius: 440),
                in: RoundedRectangle(cornerRadius: 18)
            )
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.border) }
            Text(selection.programme?.title ?? selection.channel.title)
                .font(.title.weight(.bold))
            if selection.programme != nil {
                Text(selection.channel.title).font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
        .padding(margin)
        .background(Palette.background.ignoresSafeArea())
        .onAppear { playerClose = true }
        .onDisappear { detailPlayFocused = detail != nil }
    }
}
