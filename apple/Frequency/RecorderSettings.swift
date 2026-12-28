#if os(macOS)
import CoreImage.CIFilterBuiltins
import ServiceManagement
import SwiftUI

enum RecorderAgent {
    static let service = SMAppService.agent(plistName: "wtf.frequency.recorder.plist")
    static let folder = URL.applicationSupportDirectory.appendingPathComponent("Frequency/Recordings")

    static func run() -> Never {
        guard let link = RecorderLink.saved() else { exit(1) }
        Task.detached {
            do {
                let service = try RecorderService(directory: folder)
                try await service.serve(link)
            } catch {
                NSLog("Frequency recorder unavailable. Check storage and Local Network permission.")
                exit(1)
            }
        }
        dispatchMain()
    }
}

struct RecorderSettings: View {
    @Environment(\.dismiss) private var dismiss
    @State private var link = RecorderLink.saved()
    @State private var state = RecorderAgent.service.status
    @State private var showingCode = false
    @State private var message: String?
    @State private var busy = false
    @State private var connected = false

    var body: some View {
        VStack(spacing: 16) {
            Text("Mac recorder").font(.title.bold())
            Text("Keep this Mac awake, signed in and online. Allow idle sleep only after the recording ends. The screen can lock and you can quit Frequency.")
            if state == .requiresApproval {
                Button("Allow in Login Items") { SMAppService.openSystemSettingsLoginItems() }
            }
            if let link, state == .enabled {
                Label(connected ? "Ready on \(link.name)" : "Waiting for recorder", systemImage: "desktopcomputer")
                if showingCode, let code = qr(link) {
                    Image(nsImage: code).interpolation(.none).resizable().frame(width: 220, height: 220)
                    Text("Scan in Frequency → Recorder settings on your iPhone or iPad. Anyone with this code can control recordings.")
                }
                Button(showingCode ? "Hide pairing code" : "Pair iPhone or iPad") { showingCode.toggle() }
                    .disabled(!connected)
                Button("Revoke all devices", role: .destructive) { update(enable: true, rotate: true) }
                Button("Disable recorder", role: .destructive) { update(enable: false) }
                Button("Show saved files") { NSWorkspace.shared.open(RecorderAgent.folder) }
            } else if state != .requiresApproval {
                Text("Record one programme at a time from an authorised live HLS source. Sign in and select the same channel here and on iOS. Enabling installs a background item at login.")
                Button("Enable recording") { update(enable: true) }
            }
            if let message { Text(message).foregroundStyle(.orange) }
            Button("Done") { dismiss() }
        }
        .disabled(busy)
        .multilineTextAlignment(.center)
        .padding(26)
        .frame(width: 440)
        .task(id: link) {
            while !Task.isCancelled {
                state = RecorderAgent.service.status
                if let link, state == .enabled {
                    connected = (try? await link.request(.list)) != nil
                }
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private func update(enable: Bool, rotate: Bool = false) {
        busy = true
        showingCode = false
        connected = false
        message = nil
        Task {
            defer { busy = false; state = RecorderAgent.service.status }
            do {
                if state == .enabled {
                    try await RecorderAgent.service.unregister()
                }
                link = enable ? RecorderLink.create() : nil
                try RecorderLink.save(link)
                if enable { try RecorderAgent.service.register() }
                if rotate { message = "Previous pairing revoked. Pair each device again." }
            } catch {
                message = "Check Login Items, Keychain and the app’s signing in Applications. \(error.localizedDescription)"
            }
        }
    }

    private func qr(_ link: RecorderLink) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = (try? JSONEncoder().encode(link)) ?? Data()
        guard let output = filter.outputImage else { return nil }
        let padded = output.extent.insetBy(dx: -4, dy: -4)
        let image = output.composited(over: CIImage(color: .white).cropped(to: padded))
        guard let cg = CIContext().createCGImage(image, from: padded) else { return nil }
        return NSImage(cgImage: cg, size: padded.size)
    }
}
#endif
