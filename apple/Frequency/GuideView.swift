import SwiftUI

struct ChannelFilterPicker: View {
    @Binding var selection: ChannelFilter
    let categories: [String]
    var allTitle = "All categories"

    var body: some View {
        Picker("Category", selection: $selection) {
            Text(allTitle).tag(ChannelFilter.all)
            Label("Favourites", systemImage: "star.fill").tag(ChannelFilter.favourites)
            Divider()
            ForEach(categories, id: \.self) { name in
                Text(name).tag(ChannelFilter.category(name))
            }
        }
        .pickerStyle(.menu)
        .lineLimit(1)
        .truncationMode(.tail)
    }
}

struct GuideView: View {
    let catalogue: Catalogue
    let clock: GuideTime
    let store: GuideStore
    @Binding var filter: ChannelFilter
    let categories: [String]
    @Binding var nowNext: Bool
    let addFavourites: () -> Void
    @Binding var selectedChannel: Channel?
    let isActive: Bool
    let railFocused: Bool
    let selectRail: (Channel, Programme?) -> Void
    let keyboardEvent: GuideKeyEvent?
    let focusTabs: () -> Void
    let showProgramme: (Channel, Programme?) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var timePosition = ScrollPosition()
    @State private var rowPosition = ScrollPosition()
    @State private var offset: CGPoint = .zero
    @State private var listings: [String: [Programme]] = [:]
    @State private var loadedWindow: GuideWindow?
    @State private var placed = false
    @State private var failure: String?
    @State private var focusedRow = 0
    @State private var focusedTime: Int64?
    @FocusState private var guideFocused: Bool
    #if os(tvOS)
    @FocusState private var categoryFocused: Bool
    #endif

    private let rulerHeight: CGFloat = 40
    private var hourWidth: CGFloat {
        #if os(tvOS)
        336
        #else
        212
        #endif
    }
    private var wideSidebar: CGFloat {
        #if os(tvOS)
        246
        #else
        191
        #endif
    }
    private var rowHeight: CGFloat {
        #if os(tvOS)
        return 74
        #else
        return typeSize.isAccessibilitySize ? 82 : 58
        #endif
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 590
            let sidebar: CGFloat = compact ? 102 : wideSidebar
            let width = max(1, geometry.size.width - sidebar)
            VStack(spacing: 0) {
                toolbar(compact: compact)
                if catalogue.channels.isEmpty {
                    ContentUnavailableView {
                        Label("No favourites yet", systemImage: "star")
                    } actions: {
                        Button("Add favourites", action: addFavourites)
                            .buttonStyle(ControlStyle(primary: true))
                            .accessibilityIdentifier("guide.addFavourites")
                    }
                } else if compact && nowNext {
                    nowNextList
                } else {
                    GeometryReader { grid in
                        let height = max(1, grid.size.height - rulerHeight)
                        let window = windowFor(width: width, height: height)
                        timeline(sidebar: sidebar, width: width, height: height)
                            .task(id: window) {
                                do {
                                    let result = try await store.listings(in: window, ordinals: catalogue.channels[window.rows].map(\.ordinal))
                                    try Task.checkCancellation()
                                    listings = result
                                    loadedWindow = window
                                    failure = nil
                                } catch is CancellationError {
                                } catch {
                                    failure = error.localizedDescription
                                }
                            }
                    }
                }
            }
        }
    }

    private func toolbar(compact: Bool) -> some View {
        HStack(spacing: 9) {
            ChannelFilterPicker(selection: $filter, categories: categories)
                .labelsHidden()
                .frame(maxWidth: compact ? .infinity : 340, alignment: .leading)
                .accessibilityIdentifier("guide.category")
                #if os(tvOS)
                .focused($categoryFocused)
                .onMoveCommand { direction in
                    if direction == .down && !catalogue.channels.isEmpty { guideFocused = true }
                    if direction == .up { focusTabs() }
                }
                #endif
            if !compact {
                Text(Date(timeIntervalSince1970: Double(clock.now)), format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if compact {
                Button(nowNext ? "Timeline" : "Now/Next") { nowNext.toggle() }
                    .buttonStyle(ControlStyle(selected: nowNext))
                    .accessibilityIdentifier("guide.mode")
                    .disabled(catalogue.channels.isEmpty)
            }
            Button {
                nowNext = false
                focusedTime = clock.now
                let y = offset.y
                scroll(x: nowOffset, y: y)
            } label: {
                Label("Now", systemImage: "clock")
            }
            .buttonStyle(ControlStyle(selected: true))
            .disabled(catalogue.channels.isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Palette.background)
    }

    private func timeline(sidebar: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        let visible = visibleRows(height: height)

        return ZStack(alignment: .topLeading) {
            timelineGrid(width: width, height: height, rows: visible)
                .offset(x: sidebar, y: rulerHeight)
            // Both columns share the native vertical scroll view. Only the schedule
            // is inside the horizontal scroll view, so a drag on the rail cannot scrub time.
            ScrollView(.vertical) {
                HStack(spacing: 0) {
                    channelRail(visible: visible, width: sidebar, height: contentHeight)
                    ScrollView(.horizontal) {
                        ZStack(alignment: .topLeading) {
                            ForEach(visible, id: \.self) { index in
                                let channel = catalogue.channels[index]
                                programmeRow(channel, width: width, index: index)
                                    .offset(y: CGFloat(index) * rowHeight)
                            }
                        }
                        .frame(width: x(clock.end), height: contentHeight, alignment: .topLeading)
                    }
                    .scrollPosition($timePosition)
                    .scrollIndicators(.hidden)
                    .onScrollGeometryChange(for: CGFloat.self) { geometry in
                        max(0, geometry.contentOffset.x + geometry.contentInsets.leading)
                    } action: { _, x in
                        offset.x = x
                    }
                    .frame(width: width, height: contentHeight)
                }
            }
            .scrollPosition($rowPosition)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                max(0, geometry.contentOffset.y + geometry.contentInsets.top)
            } action: { _, y in
                offset.y = y
            }
            .frame(width: sidebar + width, height: height)
            .clipped()
            .offset(y: rulerHeight)
            .accessibilityIdentifier("guide.timeline")
            .onAppear {
                if !placed {
                    placed = true
                    timePosition.scrollTo(x: nowOffset)
                    focusedTime = clock.now
                }
            }
            .onChange(of: clock.start) { old, new in
                // Preserve the visible time when the half-hour window advances.
                let shifted = offset.x + CGFloat(old - new) / 3600 * hourWidth
                if shifted < 0 || shifted >= x(clock.end) {
                    focusedTime = clock.now
                    timePosition.scrollTo(x: nowOffset)
                } else {
                    timePosition.scrollTo(x: shifted)
                }
            }
            .onChange(of: selectedChannel?.id) { _, selected in
                guard let selected,
                      let index = catalogue.channels.firstIndex(where: { $0.id == selected }),
                      !visible.contains(index) else { return }
                focusedRow = index
                scroll(x: offset.x, y: CGFloat(index) * rowHeight)
            }

            ruler(width: width)
                .offset(x: sidebar)
                .allowsHitTesting(false)
            Text("Channel")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.muted)
                .frame(width: sidebar, height: rulerHeight)
                .background(Palette.surface)
                .overlay(alignment: .bottom) { Rectangle().fill(Palette.border).frame(height: 1) }

            if let failure {
                Text(failure)
                    .font(.callout)
                    .padding(12)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 8))
                    .offset(x: sidebar + 10, y: rulerHeight + 10)
            }
        }
        .frame(width: sidebar + width, height: rulerHeight + height, alignment: .topLeading)
        .background(Palette.background)
        #if os(tvOS)
        .accessibilityHidden(true)
        .overlay(alignment: .topLeading) {
            let rowY = CGFloat(focusedRow) * rowHeight - offset.y
            let programmeX = x(focusedProgramme?.start ?? focusedTime ?? clock.now) - offset.x
            let targetX = min(max(programmeX, 0), max(width - 110, 0))
            let targetY = min(max(rowY, 0), max(height - rowHeight, 0))
            Button(action: openFocused) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Palette.accent.opacity(guideFocused ? 0.05 : 0.012))
                    .frame(width: 106, height: rowHeight - 6)
            }
            .buttonStyle(RemoteCellStyle())
            .focusEffectDisabled()
            .focused($guideFocused)
            .disabled(!isActive)
            .accessibilityLabel(focusedLabel)
            .accessibilityIdentifier("guide.remote")
            .offset(x: sidebar + targetX + 1, y: rulerHeight + targetY + 3)
        }
        .focusSection()
        .defaultFocus($guideFocused, true)
        .onMoveCommand { direction in
            if guideFocused {
                switch direction {
                case .up: move(.up, width: width, height: height)
                case .down: move(.down, width: width, height: height)
                case .left: move(.left, width: width, height: height)
                case .right: move(.right, width: width, height: height)
                @unknown default: break
                }
            }
        }
        .onPlayPauseCommand { if guideFocused { openFocused() } }
        .task(id: isActive) {
            guard isActive else { return }
            // Let the view transition finish before asking the focus engine to move.
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled else { return }
            if let selectedChannel, let row = catalogue.channels.firstIndex(where: { $0.id == selectedChannel.id }) { focusedRow = row }
            guideFocused = true
        }
        #else
        .onChange(of: keyboardEvent) { _, event in
            guard isActive, let event else { return }
            if railFocused {
                guard event.key == .up || event.key == .down else { return }
                let row = focusedRow + (event.key == .up ? -1 : 1)
                guard catalogue.channels.indices.contains(row) else { return }
                selectRailRow(row)
                // Move the linked columns together without changing the time being browsed.
                let top = CGFloat(row) * rowHeight
                if top < offset.y { scroll(x: offset.x, y: top) }
                else if top + rowHeight > offset.y + height {
                    scroll(x: offset.x, y: top + rowHeight - height)
                }
                return
            }
            switch event.key {
            case .up: move(.up, width: width, height: height)
            case .down: move(.down, width: width, height: height)
            case .left: move(.left, width: width, height: height)
            case .right: move(.right, width: width, height: height)
            case .activate: openFocused()
            case .escape: break
            }
        }
        .onChange(of: railFocused) { _, onRail in
            if !onRail && isActive { timePosition.scrollTo(x: nowOffset) }
        }
        .onChange(of: isActive, initial: true) { _, active in
            if active, let selectedChannel, let row = catalogue.channels.firstIndex(where: { $0.id == selectedChannel.id }) { focusedRow = row }
        }
        #endif
    }

    private func timelineGrid(width: CGFloat, height: CGFloat, rows: Range<Int>) -> some View {
        Canvas { context, size in
            var rules = Path()
            let halfHour = hourWidth / 2
            let first = Int(offset.x / halfHour)
            let last = first + Int(ceil(width / halfHour)) + 1
            for column in first...last {
                let edge = CGFloat(column) * halfHour - offset.x
                rules.move(to: CGPoint(x: edge, y: 0))
                rules.addLine(to: CGPoint(x: edge, y: size.height))
            }
            for row in rows {
                let edge = CGFloat(row) * rowHeight - offset.y
                rules.move(to: CGPoint(x: 0, y: edge))
                rules.addLine(to: CGPoint(x: size.width, y: edge))
            }
            context.stroke(rules, with: .color(Palette.border.opacity(0.55)), lineWidth: 1)
            let now = x(clock.now) - offset.x
            var marker = Path()
            marker.move(to: CGPoint(x: now, y: 0))
            marker.addLine(to: CGPoint(x: now, y: size.height))
            context.stroke(marker, with: .color(Palette.accent), lineWidth: 2)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func ruler(width: CGFloat) -> some View {
        let first = max(0, Int(offset.x / (hourWidth / 2)))
        let last = min(96, first + Int(ceil(width / (hourWidth / 2))) + 1)
        return ZStack(alignment: .topLeading) {
            ForEach(first..<max(first, last), id: \.self) { slot in
                let time = Date(timeIntervalSince1970: Double(clock.start + Int64(slot) * 1800))
                let labelX = CGFloat(slot) * hourWidth / 2 - offset.x + 8
                if labelX >= 0 && labelX < width - 58 {
                    Text(time, format: .dateTime.hour().minute())
                        .font(.caption.monospacedDigit().weight(.medium))
                        .fixedSize()
                        .foregroundStyle(Palette.muted)
                        .offset(x: labelX, y: 10)
                        .accessibilityIdentifier("guide.time.\(slot)")
                }
            }
            let marker = x(clock.now) - offset.x
            if marker >= 0 && marker <= width {
                Capsule().fill(Palette.accent)
                    .frame(width: 9, height: 9)
                    .offset(x: marker - 4.5, y: rulerHeight - 7)
            }
        }
        .frame(width: width, height: rulerHeight, alignment: .topLeading)
        .background(Palette.surface)
        .clipped()
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.border).frame(height: 1) }
    }

    private var contentHeight: CGFloat { CGFloat(catalogue.channels.count) * rowHeight }

    private func channelRail(visible: Range<Int>, width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(visible, id: \.self) { index in
                let channel = catalogue.channels[index]
                railRow(channel, index: index, compact: width < 120)
                    .frame(width: width, height: rowHeight, alignment: .leading)
                    .offset(y: CGFloat(index) * rowHeight)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .background(Palette.surface)
        .clipped()
        .overlay(alignment: .trailing) { Rectangle().fill(Palette.border).frame(width: 1) }
    }

    @ViewBuilder
    private func railRow(_ channel: Channel, index: Int, compact: Bool) -> some View {
        #if os(tvOS)
        railLabel(channel, compact: compact).accessibilityHidden(true)
        #else
        Button {
            selectRailRow(index)
        } label: {
            railLabel(channel, compact: compact)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("guide.channel.\(channel.id)")
        .accessibilityAddTraits(selectedChannel?.id == channel.id ? .isSelected : [])
        #endif
    }

    private func selectRailRow(_ index: Int) {
        focusedRow = index
        focusedTime = clock.now
        let channel = catalogue.channels[index]
        selectRail(channel, focusedProgramme)
    }

    private func railLabel(_ channel: Channel, compact: Bool) -> some View {
        HStack(spacing: 8) {
            if !compact { ChannelMark(channel: channel) }
            Text(channel.title)
                .font(.caption.weight(.semibold))
                .lineLimit(2)
                .foregroundStyle(Palette.text)
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(selectedChannel?.id == channel.id ? Palette.selected : Palette.surface)
        .overlay {
            if (guideFocused || (isActive && (railFocused || keyboardEvent != nil))) &&
                catalogue.channels[focusedRow].id == channel.id && (railFocused || focusedProgramme == nil) {
                Rectangle().strokeBorder(Palette.accent, lineWidth: 2)
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.border).frame(height: 1) }
    }

    private func programmeRow(_ channel: Channel, width: CGFloat, index: Int) -> some View {
        let left = max(0, offset.x - 3)
        let right = offset.x + width + 3
        let programmes = (listings[channel.id] ?? []).filter { x($0.end) > left && x($0.start) < right }
        return ZStack(alignment: .topLeading) {
            ForEach(programmes) { programme in
                let start = max(x(programme.start), left)
                let end = min(x(programme.end), right)
                let cellWidth = max(0, end - start - 3)
                programmeCell(programme, channel: channel, index: index, width: cellWidth)
                    .frame(width: cellWidth, height: rowHeight - 6)
                    .offset(x: start + 1, y: 3)
            }
            if programmes.isEmpty && (!channel.hasGuide || containsVisibleTime(loadedWindow)) {
                Text(channel.hasGuide ? "No listing at this time" : "No schedule")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .padding(.leading, 10)
                    .frame(height: rowHeight)
                    .offset(x: offset.x)
            }
        }
        .frame(width: x(clock.end), height: rowHeight, alignment: .topLeading)
    }

    @ViewBuilder
    private func programmeCell(_ programme: Programme, channel: Channel, index: Int, width: CGFloat) -> some View {
        #if os(tvOS)
        cellLabel(programme, index: index, width: width)
        #else
        Button {
            focusedRow = index
            focusedTime = programme.start
            selectedChannel = channel
            showProgramme(channel, programme)
        } label: {
            cellLabel(programme, index: index, width: width)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(channel.title), \(programme.title), \(programme.timeRange)")
        .accessibilityIdentifier("programme.\(programme.id)")
        #endif
    }

    private func cellLabel(_ programme: Programme, index: Int, width: CGFloat) -> some View {
        let onNow = programme.start <= clock.now && programme.end > clock.now
        let time = focusedTime ?? clock.now
        let focused = !railFocused && (guideFocused || (keyboardEvent != nil && isActive)) && index == focusedRow && programme.start <= time && programme.end > time
        return VStack(alignment: .leading, spacing: 3) {
            if width >= 34 {
                Text(programme.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                if width >= 110 {
                    Text(programme.timeRange)
                        .foregroundStyle(onNow ? Palette.accent : Palette.muted)
                        .font(.caption2.monospacedDigit())
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(onNow || focused ? Palette.selected : Palette.raised, in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(focused ? Palette.accent : Palette.border, lineWidth: focused ? 2 : 1)
        }
        .contentShape(Rectangle())
        .clipped()
    }

    private var nowNextList: some View {
        GeometryReader { geometry in
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(Array(catalogue.channels.enumerated()), id: \.element.id) { index, channel in
                            let programmes = listings[channel.id] ?? []
                            let now = programmes.first { $0.start <= clock.now && $0.end > clock.now }
                            let next = programmes.first { $0.start > clock.now }
                            Button {
                                focusedRow = index
                                selectedChannel = channel
                                showProgramme(channel, now ?? next)
                            } label: {
                                HStack(spacing: 12) {
                                    ChannelMark(channel: channel)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(channel.title).font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                                        Text(now?.title ?? "No current listing").font(.subheadline.weight(.semibold))
                                        if let next { Text("Next  \(next.title)").font(.caption).foregroundStyle(Palette.muted) }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 12)
                                .frame(height: rowHeight + 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 8))
                                .overlay {
                                    if keyboardEvent != nil && isActive && focusedRow == index {
                                        RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.accent, lineWidth: 2)
                                    }
                                }
                            }
                            .id(channel.id)
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("guide.channel.\(channel.id)")
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .onScrollGeometryChange(for: Int.self) { Int(max(0, $0.contentOffset.y) / (rowHeight + 12)) } action: { _, row in
                    listRow = row
                }
                .task(id: nowNextWindow(height: geometry.size.height)) {
                    let window = nowNextWindow(height: geometry.size.height)
                    guard let result = try? await store.listings(in: window, ordinals: catalogue.channels[window.rows].map(\.ordinal)), !Task.isCancelled else { return }
                    listings = result
                    loadedWindow = window
                }
                #if !os(tvOS)
                .onChange(of: keyboardEvent) { _, event in
                    guard isActive, let event, !catalogue.channels.isEmpty else { return }
                    let row = min(max(focusedRow, 0), catalogue.channels.count - 1)
                    switch event.key {
                    case .up, .down:
                        focusedRow = min(max(row + (event.key == .up ? -1 : 1), 0), catalogue.channels.count - 1)
                        reader.scrollTo(catalogue.channels[focusedRow].id)
                    case .activate:
                        let channel = catalogue.channels[row]
                        let programme = listings[channel.id]?.first { $0.end > clock.now }
                        selectedChannel = channel
                        showProgramme(channel, programme)
                    case .left, .right, .escape: break
                    }
                }
                #endif
            }
        }
    }

    @State private var listRow = 0

    private func nowNextWindow(height: CGFloat) -> GuideWindow {
        let rows = max(1, Int(ceil(height / (rowHeight + 12))))
        let start = min(listRow, catalogue.channels.count - 1)
        return GuideWindow(rows: max(0, start - rows)..<min(catalogue.channels.count, start + rows * 2 + 1),
                           start: clock.now, end: clock.now + 21600)
    }

    private var nowOffset: CGFloat { max(0, x(clock.now) - 63) }

    private func x(_ time: Int64) -> CGFloat {
        CGFloat(time - clock.start) / 3600 * hourWidth
    }

    private func visibleRows(height: CGFloat) -> Range<Int> {
        let first = min(catalogue.channels.count, max(0, Int(offset.y / rowHeight)))
        let last = min(catalogue.channels.count, first + Int(ceil(height / rowHeight)) + 1)
        return first..<last
    }

    private func windowFor(width: CGFloat, height: CGFloat) -> GuideWindow {
        let visible = visibleRows(height: height)
        let after = max(1, Int(ceil(height / rowHeight)))
        let first = max(0, visible.lowerBound - after)
        let last = min(catalogue.channels.count, visible.upperBound + after)
        let pixels = hourWidth / 2
        let bucket = Int64(offset.x / pixels) * 1800
        let buffering = Int64(ceil(width / pixels)) * 1800
        return GuideWindow(rows: first..<last, start: max(clock.start, clock.start + bucket - buffering),
                           end: min(clock.end, clock.start + bucket + 2 * buffering + 1800))
    }

    private func containsVisibleTime(_ window: GuideWindow?) -> Bool {
        guard let window else { return false }
        let time = clock.start + Int64(offset.x / hourWidth * 3600)
        return window.start <= time && window.end > time
    }

    private func scroll(x: CGFloat, y: CGFloat) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
            if x != offset.x { timePosition.scrollTo(x: x) }
            if y != offset.y { rowPosition.scrollTo(y: y) }
        }
    }

    private enum Direction { case up, down, left, right }

    private func move(_ direction: Direction, width: CGFloat, height: CGFloat) {
        var time = focusedTime ?? clock.now
        let programmes = listings[catalogue.channels[focusedRow].id] ?? []
        switch direction {
        case .up:
            guard focusedRow > 0 else {
                #if os(tvOS)
                categoryFocused = true
                #else
                focusTabs()
                #endif
                return
            }
            focusedRow -= 1
        case .down: focusedRow = min(catalogue.channels.count - 1, focusedRow + 1)
        case .left: time = programmes.last(where: { $0.end <= time })?.start ?? time - 1800
        case .right: time = programmes.first(where: { $0.start > time })?.start ?? time + 1800
        }
        time = min(clock.end - 1, max(clock.start, time))
        focusedTime = time
        selectedChannel = catalogue.channels[focusedRow]
        let targetX = x(time)
        let targetY = CGFloat(focusedRow) * rowHeight
        let nextX = targetX < offset.x || targetX > offset.x + width - 36 ? max(0, targetX - 45) : offset.x
        let nextY = targetY < offset.y ? targetY : max(offset.y, targetY + rowHeight - height)
        if nextX != offset.x || nextY != offset.y { scroll(x: nextX, y: nextY) }
    }

    private var focusedProgramme: Programme? {
        let time = focusedTime ?? clock.now
        return listings[catalogue.channels[focusedRow].id]?.first { $0.start <= time && $0.end > time }
    }

    private var focusedLabel: String {
        let channel = catalogue.channels[focusedRow]
        let listing = focusedProgramme.map { "\($0.title), \($0.timeRange)" } ?? "No programme listing"
        return "\(channel.title), \(listing)"
    }

    private func openFocused() {
        showProgramme(catalogue.channels[focusedRow], focusedProgramme)
    }
}

#if os(tvOS)
private struct RemoteCellStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.65 : 1)
    }
}
#endif
