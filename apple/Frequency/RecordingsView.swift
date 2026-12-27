#if os(iOS)
import SwiftUI
import VisionKit
import AVFoundation

@MainActor @Observable
final class RecorderClient {
    var link = RecorderLink.saved()
    var jobs: [Recording] = []
    var connected = false
    var busy = false
    var message: String?

    func send(_ command: RecorderRequest = .list, pairing: RecorderLink? = nil) async {
        guard let mac = pairing ?? link, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let response = try await mac.request(command)
            if pairing != nil {
                try RecorderLink.save(mac)
                link = mac
            }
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

    func forget() {
        do {
            try RecorderLink.save(nil)
            link = nil
            jobs = []
            connected = false
            message = nil
        } catch { message = error.localizedDescription }
    }
}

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

struct RecordingsView: View {
    let client: RecorderClient
    @Environment(\.dismiss) private var dismiss
    @State private var scanning = false
    @State private var playing: Recording?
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
                        Text("On your Mac, open Recordings and enable recording. Choose Pair iPhone or iPad and scan the code here.")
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
                if client.link != nil {
                    Section("Programmes") {
                        if client.jobs.isEmpty && client.connected {
                            Text("Choose a programme in Guide and tap Record.")
                        }
                        ForEach(client.jobs) { job in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(job.title).font(.headline)
                                Text(job.station + " · " + job.time).font(.subheadline)
                                Text(job.status.rawValue.capitalized).foregroundStyle(Palette.accent)
                                if let reason = job.reason { Text(reason).font(.footnote) }
                                if job.active {
                                    Button("Cancel recording", role: .destructive) {
                                        Task { await client.send(.cancel(job.id)) }
                                    }.disabled(client.busy)
                                } else if job.playable {
                                    Button("Play recording") { playing = job }
                                        .accessibilityIdentifier("recording.play")
                                }
                            }.padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle("Recordings")
            .toolbar { Button("Done") { dismiss() } }
            .refreshable { await client.send() }
            .task(id: client.link) {
                while !Task.isCancelled && client.link != nil {
                    if playing == nil { await client.send() }
                    try? await Task.sleep(for: .seconds(5))
                }
            }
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
            .fullScreenCover(item: $playing) { job in
                if let link = client.link { RecordingPlayer(job: job, link: link) }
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
