import SwiftUI

enum FrequencyKey: Equatable { case up, down, left, right, activate, escape }

struct GuideKeyEvent: Equatable {
    let id = UUID()
    let key: FrequencyKey
}

#if os(iOS)
import UIKit

struct HardwareKeyboard: UIViewControllerRepresentable {
    let active: Bool
    let handle: (FrequencyKey) -> Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.handle = handle
        controller.active = active
        if active {
            DispatchQueue.main.async { controller.activateIfVisible() }
        } else if controller.isFirstResponder {
            controller.resignFirstResponder()
        }
    }

    final class Controller: UIViewController {
        var active = false
        var handle: ((FrequencyKey) -> Bool)?
        override var canBecomeFirstResponder: Bool { active }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            activateIfVisible()
        }

        func activateIfVisible() {
            if active, viewIfLoaded?.window != nil, !isFirstResponder { becomeFirstResponder() }
        }

        override var keyCommands: [UIKeyCommand]? {
            guard active else { return nil }
            return [UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow, UIKeyCommand.inputLeftArrow,
                    UIKeyCommand.inputRightArrow, "\r", "\n", "\u{3}", " ", UIKeyCommand.inputEscape].map { input in
                let command = UIKeyCommand(input: input, modifierFlags: [], action: #selector(route(_:)))
                command.wantsPriorityOverSystemBehavior = true
                return command
            }
        }

        override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            if active, presses.contains(where: {
                guard let code = $0.key?.keyCode else { return false }
                return code == .keyboardReturnOrEnter || code == .keypadEnter
            }), handle?(.activate) == true {
                return
            }
            super.pressesEnded(presses, with: event)
        }

        @objc private func route(_ command: UIKeyCommand) {
            let key: FrequencyKey
            switch command.input {
            case UIKeyCommand.inputUpArrow: key = .up
            case UIKeyCommand.inputDownArrow: key = .down
            case UIKeyCommand.inputLeftArrow: key = .left
            case UIKeyCommand.inputRightArrow: key = .right
            case "\r", "\n", "\u{3}", " ": key = .activate
            case UIKeyCommand.inputEscape: key = .escape
            default: return
            }
            _ = handle?(key)
        }
    }
}
#elseif os(macOS)
import AppKit

struct HardwareKeyboard: NSViewRepresentable {
    let active: Bool
    let handle: (FrequencyKey) -> Bool

    func makeNSView(context: Context) -> MonitorView { MonitorView() }

    func updateNSView(_ view: MonitorView, context: Context) {
        view.active = active
        view.handle = handle
    }

    static func dismantleNSView(_ view: MonitorView, coordinator: ()) {
        view.removeMonitor()
    }

    final class MonitorView: NSView {
        var active = false
        var handle: ((FrequencyKey) -> Bool)?
        var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeMonitor()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, self.active, event.window === self.window,
                      event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty else { return event }
                let key: FrequencyKey
                switch event.keyCode {
                case 126: key = .up
                case 125: key = .down
                case 123: key = .left
                case 124: key = .right
                case 36, 76, 49: key = .activate
                case 53: key = .escape
                default: return event
                }
                return self.handle?(key) == true ? nil : event
            }
        }

        func removeMonitor() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }
}
#endif
