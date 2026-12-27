#if os(macOS)
import AppKit
import SwiftUI

/// Rehosts the root's player without creating or tuning a second session.
@MainActor @Observable
final class PreviewPopOut: NSObject, NSWindowDelegate {
    private(set) var channelID: String?
    @ObservationIgnored private var window: VideoWindow?
    @ObservationIgnored private weak var owner: NSWindow?
    @ObservationIgnored private var onReturn: (() -> Void)?
    private static weak var active: PreviewPopOut?

    func show(channel: Channel, playback: ChannelPlayback, owner: NSWindow?, onReturn: @escaping () -> Void) {
        if let window {
            window.makeKeyAndOrderFront(nil)
            return
        }
        Self.active?.close(restore: false)
        Self.active = self
        self.owner = owner
        self.onReturn = onReturn
        let window = VideoWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 360),
                                 styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Frequency Preview — \(channel.title)"
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 288, height: 162)
        window.contentAspectRatio = NSSize(width: 16, height: 9)
        window.identifier = NSUserInterfaceItemIdentifier("frequency.previewWindow")
        window.delegate = self
        window.center()
        self.window = window
        channelID = channel.id
        window.contentView = NSHostingView(rootView: ChannelPicture(playback: playback, channel: channel)
            .preferredColorScheme(.dark))
        window.makeKeyAndOrderFront(nil)
    }

    func bringForward() { window?.makeKeyAndOrderFront(nil) }

    func close(restore: Bool) {
        if !restore { onReturn = nil }
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow, closing === window else { return }
        let restore = onReturn
        let owner = owner
        closing.contentView = nil
        window = nil
        channelID = nil
        onReturn = nil
        self.owner = nil
        if Self.active === self { Self.active = nil }
        if let restore {
            owner?.makeKeyAndOrderFront(nil)
            restore()
        }
    }

    private final class VideoWindow: NSWindow {
        override func sendEvent(_ event: NSEvent) {
            if event.type == .keyDown, event.windowNumber == windowNumber {
                let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
                let escape = event.keyCode == 53 && modifiers.isEmpty
                let closeShortcut = modifiers == .command && event.charactersIgnoringModifiers?.lowercased() == "w"
                if escape || closeShortcut {
                    performClose(nil)
                    return
                }
            }
            super.sendEvent(event)
        }
    }
}
#endif
