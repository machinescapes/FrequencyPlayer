#if !os(tvOS)
import SwiftUI
#if os(macOS)
import ServiceManagement
#endif
#if os(iOS)
import VisionKit
import AVFoundation
#endif

enum RecordingSource: Sendable {
    case paired(RecorderLink)
    #if os(macOS)
    case local(URL, Recording? = nil, recorder: RecorderLink? = nil)
    #endif

    func request(_ command: RecorderRequest) async throws -> RecorderReply {
        switch self {
        case .paired(let link): return try await link.request(command)
        #if os(macOS)
        case .local(let folder, let selection, let recorder):
            switch command {
            case .list:
                return RecorderReply(jobs: try RecordingStore.library(at: folder))
            case .mp4(let id, let offset, let count):
                guard let selection, selection.id == id else { throw RecorderIssue.unavailable }
                return RecorderReply(data: try RecordingMP4.chunk(selection, in: folder, offset: offset, count: count))
            case .media(let id, let file):
                guard let selection, selection.id == id else { throw RecorderIssue.unavailable }
                return try RecordingStore.media(selection, file: file, directory: folder)
            case .cancel, .schedule, .delete:
                guard let link = recorder ?? RecorderLink.saved() else { throw RecorderIssue.unavailable }
                return try await link.request(command)
            }
        #endif
        }
    }
}

@MainActor @Observable
final class RecorderClient {
    #if os(iOS)
    var link = RecorderLink.saved()
    #endif

    func source(for job: Recording? = nil) -> RecordingSource? {
        #if os(macOS)
        return .local(RecorderAgent.folder, job)
        #else
        return link.map(RecordingSource.paired)
        #endif
    }
    #if os(macOS)
    var enabled = RecorderAgent.service.status == .enabled
    var recorderName: String { "this Mac" }
    #else
    var enabled: Bool { link != nil }
    var recorderName: String { link?.name ?? "Mac" }
    #endif
    var supportsDelete = false
    #if os(macOS)
    var deletionStatus: String? = "Checking recorder…"
    #endif
    var canDelete: Bool { connected && supportsDelete && enabled }
    var jobs: [Recording] = []
    var connected = false
    var busy = false
    var message: String?

    func send(_ command: RecorderRequest = .list, pairing: RecorderLink? = nil) async {
        guard let mac = pairing.map(RecordingSource.paired) ?? source(), !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let response = try await mac.request(command)
            #if os(iOS)
            supportsDelete = response.supportsDelete == true
            if let mac = pairing {
                try RecorderLink.save(mac)
                link = mac
            }
            #endif
            jobs = response.jobs
            connected = true
            message = nil
        } catch {
            guard !Task.isCancelled else { return }
            if case .list = command, pairing == nil { connected = false }
            if case .schedule = command {
                message = "Schedule unconfirmed. \(error.localizedDescription) Retry to check."
            } else {
                message = error.localizedDescription
            }
        }
    }

    func refresh() async {
        await send()
        #if os(macOS)
        enabled = RecorderAgent.service.status == .enabled
        guard enabled, let link = RecorderLink.saved() else {
            supportsDelete = false
            deletionStatus = "Enable recording in Recorder settings to delete saved videos."
            return
        }
        let reply = try? await link.request(.list)
        guard !Task.isCancelled else { return }
        supportsDelete = reply?.supportsDelete == true
        if reply == nil {
            deletionStatus = "The recorder isn’t responding. Retrying automatically."
        } else if !supportsDelete {
            deletionStatus = "Update and restart the background recorder when no recordings are due to enable deletion."
        } else {
            deletionStatus = nil
        }
        #endif
    }

    func delete(_ ids: [String]) async -> Set<String> {
        guard canDelete, !busy, let source = source() else { return Set(ids) }
        busy = true
        defer { busy = false }
        var remaining = Set(ids)
        // Keep each authenticated request below the helper's frame limit.
        for start in stride(from: 0, to: ids.count, by: 25) {
            let batch = Array(ids[start..<min(start + 25, ids.count)])
            do {
                let reply = try await source.request(.delete(batch))
                guard let failed = reply.failedIDs else { break }
                jobs = reply.jobs
                remaining.subtract(Set(batch).subtracting(failed))
            } catch {
                message = error.localizedDescription
                break
            }
        }
        return remaining
    }

    #if os(iOS)
    func forget() {
        do {
            try RecorderLink.save(nil)
            link = nil
            jobs = []
            connected = false
            message = nil
        } catch { message = error.localizedDescription }
    }
    #endif
}

struct RecordAction: View {
    let client: RecorderClient
    let job: Recording
    let open: () -> Void
    @State private var confirm = false
    private enum ActionFocus: Hashable { case primary, cancel }
    @FocusState private var actionFocused: ActionFocus?
    @Binding var handlingKeys: Bool
    #if os(macOS)
    @State private var setup = false
    #endif

    var body: some View {
        let saved = client.jobs.first { $0.id == job.id && ($0.status != .cancelled || $0.playable) }
        let now = Int64(Date.now.timeIntervalSince1970)
        let label = job.start <= now ? "Record from now" : "Record"
        VStack(alignment: .leading, spacing: 8) {
            if let saved {
                HStack {
                    Button(saved.label, action: open).focused($actionFocused, equals: .primary)
                    if saved.active {
                        Button("Cancel recording", role: .destructive) {
                            Task { await client.send(.cancel(job.id)) }
                        }
                        .focused($actionFocused, equals: .cancel)
                    }
                }
            } else if !client.enabled {
                #if os(macOS)
                Button { setup = true } label: { Label("Set up recording", systemImage: "record.circle") }
                    .focused($actionFocused, equals: .primary)
                    .sheet(isPresented: $setup, onDismiss: {
                        client.enabled = RecorderAgent.service.status == .enabled
                        if client.enabled { confirm = true }
                    }) { RecorderSettings() }
                #else
                Button("Connect Mac to record", action: open).focused($actionFocused, equals: .primary)
                #endif
            } else {
                Button { confirm = true } label: {
                    Label(label, systemImage: "record.circle").foregroundStyle(Palette.accent)
                }
                    .focused($actionFocused, equals: .primary)
                    .keyboardShortcut("r", modifiers: .command)
                    .accessibilityIdentifier("details.record")
                    .alert(label, isPresented: $confirm) {
                        Button(label) { Task { await client.send(.schedule(job)) } }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("\(job.title)\n\(job.station) · \(job.time)\n\(job.from > now ? "Starts 2 minutes early" : "Starts now") and ends 2 minutes late on \(client.recorderName).")
                    }
            }
            if let message = client.message { Text(message).font(.footnote).foregroundStyle(.orange) }
        }
        .buttonStyle(ControlStyle())
        .disabled(client.busy)
        .onChange(of: actionFocused) { _, focused in handlingKeys = focused != nil }
        .onDisappear { handlingKeys = false }
        .task {
            #if os(macOS)
            client.enabled = RecorderAgent.service.status == .enabled
            #endif
            await client.send()
        }
    }
}

#if os(iOS)
struct RecorderPairing: View {
    let client: RecorderClient
    @Environment(\.dismiss) private var dismiss
    @State private var scanning = false
    @State private var issue: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Home recorder") {
                    if let link = client.link {
                        Label(link.name, systemImage: "desktopcomputer")
                        Text(client.connected ? "Connected" : "Offline · Showing last known status")
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("Reconnect") { Task { await client.send() } }
                            Spacer()
                            Button("Unpair", role: .destructive) { client.forget() }
                        }.buttonStyle(.borderless).disabled(client.busy)
                    } else {
                        Text("On your Mac, open Recorder settings and enable recording. Choose Pair iPhone or iPad and scan the code here.")
                        Button("Connect to Mac") {
                            Task {
                                guard await AVCaptureDevice.requestAccess(for: .video),
                                      DataScannerViewController.isSupported, DataScannerViewController.isAvailable else {
                                    issue = "Allow camera access and use a device that supports QR scanning."
                                    return
                                }
                                scanning = true
                            }
                        }.disabled(client.busy)
                    }
                    if let message = issue ?? client.message {
                        Text(message).font(.footnote).foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle("Recorder settings")
            .toolbar { Button("Done") { dismiss() } }
            .task { await client.send() }
            .sheet(isPresented: $scanning) {
                ZStack(alignment: .topTrailing) {
                    PairScanner { link in
                        scanning = false
                        guard let link else { issue = "Scan the pairing code from Frequency on your Mac."; return }
                        issue = nil
                        Task { await client.send(.list, pairing: link) }
                    }
                    Button("Cancel") { scanning = false }.buttonStyle(.borderedProminent).padding()
                }
            }
        }
    }
}

private struct PairScanner: UIViewControllerRepresentable {
    let finish: (RecorderLink?) -> Void

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let finish: (RecorderLink?) -> Void
        var finished = false
        init(finish: @escaping (RecorderLink?) -> Void) { self.finish = finish }

        func dataScanner(_ scanner: DataScannerViewController, didAdd added: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !finished, let first = added.first, case .barcode(let code) = first,
                  let text = code.payloadStringValue else { return }
            finished = true
            scanner.stopScanning()
            guard let link = try? JSONDecoder().decode(RecorderLink.self, from: Data(text.utf8)),
                  link.secret.count == 32, link.service.hasPrefix("Frequency-"),
                  UUID(uuidString: String(link.service.dropFirst(10))) != nil else { finish(nil); return }
            finish(link)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])])
        scanner.delegate = context.coordinator
        do { try scanner.startScanning() }
        catch { Task { @MainActor in finish(nil) } }
        return scanner
    }
    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}
}
#endif

struct RecordingsView: View {
    let client: RecorderClient
    @Binding var playing: Recording?
    let settings: () -> Void
    @State private var selecting = false
    @State private var selection: Set<String> = []
    @State private var pending: [Recording] = []
    @State private var confirming = false
    @State private var deletionIssue: String?

    private var saved: [Recording] { client.jobs.filter(\.playable) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack { heading; Spacer(); settingsButton }
                    VStack(alignment: .leading, spacing: 12) { heading; settingsButton }
                }.padding(.bottom, 8)
                if let issue = deletionIssue ?? client.message {
                    Label(issue, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                if client.connected && client.jobs.isEmpty {
                    ContentUnavailableView("No recordings yet", systemImage: "play.rectangle.on.rectangle",
                        description: Text("Choose a programme in Guide and select Record."))
                        .padding(.vertical, 54)
                }
                if !saved.isEmpty {
                    #if os(macOS)
                    if let status = client.deletionStatus {
                        Label(status, systemImage: "info.circle")
                            .font(.callout).foregroundStyle(Palette.muted)
                    }
                    #endif
                    selectionBar
                    ForEach(saved) { job in row(job).id("saved-" + job.id) }
                }
                group("Recording & Scheduled", client.jobs.filter(\.active).reversed())
                group("Recording History", client.jobs.filter { !$0.active && !$0.playable })
            }
            .padding(20)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await client.refresh() }
        .task(id: playing?.id) {
            guard playing == nil else { return }
            while !Task.isCancelled {
                await client.refresh()
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .onChange(of: saved.map(\.id)) { _, ids in
            selection.formIntersection(ids)
            if ids.isEmpty { selecting = false }
        }
        .alert(pending.count == 1 ? "Delete “\(pending[0].title)”?" : "Delete \(pending.count) recordings?",
               isPresented: $confirming) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                let ids = pending.map(\.id)
                Task {
                    let failed = await client.delete(ids)
                    selection = failed.intersection(saved.map(\.id))
                    selecting = !selection.isEmpty
                    deletionIssue = failed.isEmpty ? nil : "Couldn’t confirm deletion of \(failed.count). Refresh and try again."
                }
            }.disabled(client.busy || !client.canDelete)
        } message: {
            Text("This permanently removes the selected recordings from the Mac and all paired devices.")
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("My Recordings").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            #if os(macOS)
            Label(client.enabled ? "This Mac" : "Recorder off", systemImage: "desktopcomputer")
                .foregroundStyle(Palette.muted)
            #else
            HStack {
                Label(client.recorderName, systemImage: "desktopcomputer")
                if !client.connected {
                    Text(client.busy ? "Connecting…" : "Offline")
                    Button("Reconnect") { Task { await client.refresh() } }.disabled(client.busy)
                }
            }.foregroundStyle(Palette.muted)
            #endif
        }
    }

    private var settingsButton: some View {
        Button(action: settings) { Label("Recorder settings", systemImage: "gearshape") }
            .buttonStyle(ControlStyle())
    }

    @ViewBuilder private var selectionBar: some View {
        if selecting {
            HStack {
                let all = selection.count == saved.count
                Button(all ? "Deselect All" : "Select All") { selection = all ? [] : Set(saved.map(\.id)) }
                Spacer()
                Button("Cancel") { selecting = false; selection.removeAll() }
            }.buttonStyle(ControlStyle()).disabled(client.busy)
                .transaction { $0.animation = nil }
            Button("Delete Selected (\(selection.count))", role: .destructive) {
                askToDelete(saved.filter { selection.contains($0.id) })
            }
            .buttonStyle(.bordered).tint(.red)
            .disabled(selection.isEmpty || !client.canDelete || client.busy)
        } else {
            HStack {
                Text("Saved · \(saved.count)").font(.headline)
                Spacer()
                #if os(macOS)
                Button("Select") { selecting = true }.buttonStyle(ControlStyle())
                #else
                if client.canDelete {
                    Button("Select") { selecting = true }.buttonStyle(ControlStyle())
                }
                #endif
            }
        }
    }

    private func askToDelete(_ jobs: [Recording]) {
        pending = jobs
        confirming = !jobs.isEmpty
    }

    @ViewBuilder private func group(_ title: String, _ jobs: [Recording]) -> some View {
        if !jobs.isEmpty {
            Text(title).font(.headline).padding(.top, 16)
            ForEach(jobs) { job in row(job).id(title + job.id) }
        }
    }

    private func row(_ job: Recording) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) { metadata(job).fixedSize(horizontal: true, vertical: false); Spacer(); actions(job) }
            VStack(alignment: .leading, spacing: 14) { metadata(job); actions(job) }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(selection.contains(job.id) ? Palette.accent : Palette.border))
    }

    private func metadata(_ job: Recording) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(job.title).font(.headline)
            Text(job.station + " · " + job.time).font(.subheadline).foregroundStyle(Palette.muted)
            Text(job.label)
                .font(.caption.bold()).foregroundStyle(Palette.accent)
            if let failure = job.output?.failure { Text(failure).font(.footnote).foregroundStyle(.orange) }
            if job.finalising && job.output?.retryAt != nil {
                Text("Waiting to retry automatically").font(.footnote).foregroundStyle(Palette.muted)
            }
            if let reason = job.reason { Text(reason).font(.footnote).foregroundStyle(Palette.muted) }
        }
    }

    private func deleteButton(_ job: Recording) -> some View {
        Button(role: .destructive) { askToDelete([job]) } label: {
            #if os(macOS)
            Label("Delete", systemImage: "trash").foregroundStyle(.red)
            #else
            Image(systemName: "trash")
            #endif
        }
        .buttonStyle(ControlStyle())
        .accessibilityLabel("Delete " + job.title)
        .accessibilityIdentifier("recording.delete")
        .disabled(client.busy || !client.canDelete)
    }

    @ViewBuilder private func actions(_ job: Recording) -> some View {
        if job.active {
            Button("Cancel recording", role: .destructive) {
                Task { await client.send(.cancel(job.id)) }
            }.buttonStyle(ControlStyle()).disabled(client.busy || !client.connected || !client.enabled)
        } else if job.playable && selecting {
            let selected = selection.contains(job.id)
            Button {
                if selected { selection.remove(job.id) } else { selection.insert(job.id) }
            } label: {
                Label(selected ? "Selected" : "Select", systemImage: selected ? "checkmark.circle.fill" : "circle")
            }.buttonStyle(ControlStyle(selected: selected)).disabled(client.busy)
                .accessibilityLabel("Select " + job.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else if job.playable {
            HStack(spacing: 10) {
                if job.finalising {
                    ProgressView().controlSize(.small)
                } else {
                    Button { playing = job } label: { Label("Play", systemImage: "play.fill") }
                    .buttonStyle(ControlStyle(primary: true)).accessibilityIdentifier("recording.play")
                    .disabled(!client.connected)
                }
                #if os(macOS)
                if job.output?.bytes != nil, let url = try? RecordingMP4.url(job, in: RecorderAgent.folder) {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        .buttonStyle(ControlStyle())
                }
                deleteButton(job)
                #else
                if client.canDelete { deleteButton(job) }
                #endif
            }
        }
    }
}
#endif
