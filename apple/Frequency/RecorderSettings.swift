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

    @State private var confirmation: Change?
    private enum Change: String, Identifiable {
        case revoke = "Revoke all devices"
        case disable = "Disable recorder"
        var id: String { rawValue }
    }

    private var status: String {
        if state == .requiresApproval { return "Approval required" }
        if state != .enabled { return "Off" }
        return connected ? "Ready" : "Connecting…"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "record.circle").font(.system(size: 28)).foregroundStyle(Palette.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Recorder settings").font(.title2.bold())
                    Text("This Mac").foregroundStyle(Palette.muted)
                }
                Spacer()
                Label(status, systemImage: connected ? "checkmark.circle.fill" : "circle")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(connected ? Palette.accent : Palette.muted)
            }.padding(22)
            Divider()
            Form {
                Section("Recording") {
                    if state == .requiresApproval {
                        Button("Allow in Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    } else if state != .enabled {
                        Button("Enable recording") { update(enable: true) }.buttonStyle(ControlStyle(primary: true))
                    }
                    Text("Record one programme at a time from Guide. Keep this Mac awake, signed in and online. The screen can lock and Frequency can quit.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if state != .enabled {
                        Text("Enabling recording adds a background login item.").font(.caption).foregroundStyle(.secondary)
                    }
                    Button { NSWorkspace.shared.open(RecorderAgent.folder) } label: {
                        Label("Show recordings in Finder", systemImage: "folder")
                    }.disabled(!FileManager.default.fileExists(atPath: RecorderAgent.folder.path))
                }
                if let link, state == .enabled {
                    Section("Paired devices") {
                        Button(showingCode ? "Hide pairing code" : "Pair iPhone or iPad") { showingCode.toggle() }
                            .disabled(!connected)
                        if showingCode, let code = qr(link) {
                            HStack(spacing: 16) {
                                Image(nsImage: code).interpolation(.none).resizable().frame(width: 180, height: 180)
                                Text("Scan in Recorder settings on your device. Keep this code private. It grants access to play and delete recordings.")
                                    .fixedSize(horizontal: false, vertical: true)
                            }.padding(.vertical, 6)
                        }
                        Button("Revoke all devices…", role: .destructive) { confirmation = .revoke }
                    }
                    Section {
                        Button("Disable recorder…", role: .destructive) { confirmation = .disable }
                    }
                }
                if let message { Text(message).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }.padding(16)
        }
        .disabled(busy)
        .frame(width: 510, height: state == .enabled ? (showingCode ? 660 : 540) : 420)
        .background(Palette.background)
        .alert(item: $confirmation) { action in
            Alert(title: Text(action.rawValue + "?"),
                  message: Text("This disconnects all paired devices and may interrupt active recordings. Saved videos stay on this Mac."),
                  primaryButton: .destructive(Text(action.rawValue)) {
                      update(enable: action == .revoke, rotate: action == .revoke)
                  }, secondaryButton: .cancel())
        }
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
                link = enable ? (rotate ? RecorderLink.create() : (link ?? RecorderLink.create())) : nil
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
