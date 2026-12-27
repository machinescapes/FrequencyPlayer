#if !os(tvOS)
import SwiftUI
#if os(iOS)
import VisionKit
import AVFoundation
#endif

enum RecordingSource: Sendable {
    case paired(RecorderLink)
    #if os(macOS)
    case local(URL, Recording? = nil)
    #endif

    func request(_ command: RecorderRequest) async throws -> RecorderReply {
        switch self {
        case .paired(let link): return try await link.request(command)
        #if os(macOS)
        case .local(let folder, let selection):
            switch command {
            case .list:
                return RecorderReply(jobs: try RecordingStore(directory: folder).load().sorted { $0.start > $1.start })
            case .media(let id, let file):
                guard let selection, selection.id == id else { throw RecorderIssue.unavailable }
                return try RecordingStore.media(selection, file: file, directory: folder)
            case .cancel:
                guard let link = RecorderLink.saved() else { throw RecorderIssue.unavailable }
                return try await link.request(command)
            case .schedule: throw RecorderIssue.unavailable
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
            if pairing == nil { connected = false }
            if case .schedule = command {
                message = "Schedule unconfirmed. \(error.localizedDescription) Retry to check."
            } else {
                message = error.localizedDescription
            }
        }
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

#if os(iOS)
struct RecordAction: View {
    let client: RecorderClient
    let job: Recording
    let open: () -> Void
    @State private var confirm = false

    var body: some View {
        let saved = client.jobs.first { $0.id == job.id && $0.status != .cancelled }
        let now = Int64(Date.now.timeIntervalSince1970)
        let label = job.start <= now ? "Record from now" : "Record"
        VStack(alignment: .leading, spacing: 8) {
            if client.link == nil {
                Button("Connect Mac to record", action: open)
            } else if let saved {
                HStack {
                    Button(saved.status.rawValue.capitalized, action: open)
                    if saved.active {
                        Button("Cancel recording", role: .destructive) {
                            Task { await client.send(.cancel(job.id)) }
                        }
                    }
                }
            } else {
                Button(client.message == nil ? label : "Retry recording") { confirm = true }
                    .accessibilityIdentifier("details.record")
                    .alert(label, isPresented: $confirm) {
                        Button(label) { Task { await client.send(.schedule(job)) } }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("\(job.title)\n\(job.station) · \(job.time)\n\(job.from > now ? "Starts 2 minutes early" : "Starts now") and ends 2 minutes late on \(client.link?.name ?? "Mac").")
                    }
            }
            if let message = client.message { Text(message).font(.footnote).foregroundStyle(.orange) }
        }
        .buttonStyle(ControlStyle())
        .disabled(client.busy)
        .task { await client.send() }
    }
}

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

    var body: some View {
        List {
            Section {
                #if os(iOS)
                if let link = client.link {
                    Label(link.name, systemImage: "desktopcomputer")
                    if !client.connected {
                        Text(client.busy ? "Connecting…" : "Offline · Showing last known status")
                        Button("Reconnect") { Task { await client.send() } }.disabled(client.busy)
                    }
                }
                #endif
                Button("Recorder settings", action: settings)
                if let message = client.message { Text(message).foregroundStyle(.orange) }
                if client.connected && client.jobs.isEmpty {
                    Text("No recordings yet. Choose a programme in Guide on your paired iPhone or iPad and tap Record.")
                }
            }
            group("My Recordings", client.jobs.filter(\.playable))
            group("Recording & Scheduled", client.jobs.filter(\.active).reversed())
            group("Recording History", client.jobs.filter { !$0.active && !$0.playable })
        }
        .scrollContentBackground(.hidden)
        .preferredColorScheme(.dark)
        .refreshable { await client.send() }
        .task(id: playing?.id) {
            guard playing == nil else { return }
            while !Task.isCancelled {
                await client.send()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    @ViewBuilder private func group(_ title: String, _ jobs: [Recording]) -> some View {
        if !jobs.isEmpty {
            Section(title) {
                ForEach(jobs) { job in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(job.title).font(.headline)
                        Text(job.station + " · " + job.time).font(.subheadline)
                        Text(job.status.rawValue.capitalized).foregroundStyle(Palette.accent)
                        if let reason = job.reason { Text(reason).font(.footnote) }
                        if job.active {
                            Button("Cancel recording", role: .destructive) {
                                Task { await client.send(.cancel(job.id)) }
                            }.disabled(client.busy || !client.connected)
                        } else if job.playable {
                            Button("Play recording") { playing = job }
                                .accessibilityIdentifier("recording.play")
                                .disabled(!client.connected)
                        }
                    }.padding(.vertical, 4)
                }
            }
        }
    }
}
#endif
