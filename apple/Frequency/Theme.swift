import SwiftUI

enum Palette {
    static let background = Color(red: 0.047, green: 0.067, blue: 0.082)
    static let surface = Color(red: 0.076, green: 0.106, blue: 0.126)
    static let raised = Color(red: 0.10, green: 0.14, blue: 0.16)
    static let border = Color.white.opacity(0.12)
    static let text = Color(red: 0.92, green: 0.95, blue: 0.95)
    static let muted = Color(red: 0.61, green: 0.69, blue: 0.70)
    static let accent = Color(red: 0.66, green: 0.94, blue: 0.79)
    static let selected = Color(red: 0.15, green: 0.25, blue: 0.23)
}

struct ChannelMark: View {
    let channel: Channel
    var fillsTile = false
    @State private var artwork: CGImage?

    private var color: Color {
        let shades: [Color] = [.mint, .cyan, .orange, .pink, .purple, .yellow]
        return shades[channel.ordinal % shades.count]
    }

    var body: some View {
        GeometryReader { geometry in
            Group {
                if let artwork {
                    Image(decorative: artwork, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .padding(fillsTile ? 8 : 3)
                } else {
                    Text(channel.callSign)
                        .font(.system(size: fillsTile ? max(13, geometry.size.height * 0.48) : 13,
                                      weight: .bold, design: .monospaced))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .padding(.horizontal, 5)
                        .foregroundStyle(color)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: fillsTile ? nil : 49, height: fillsTile ? nil : 35)
        .background(color.opacity(fillsTile ? 0.08 : 0.14), in: RoundedRectangle(cornerRadius: 7))
        .accessibilityHidden(true)
        .task(id: channel.logoURL) {
            artwork = nil
            guard let url = channel.logoURL else { return }
            let loaded = await ChannelArtwork.shared.load(url)
            if !Task.isCancelled { artwork = loaded }
        }
    }
}

struct ControlStyle: ButtonStyle {
    var selected = false
    var primary = false
    var keyboardFocus = false
    var squareTile = false

    func makeBody(configuration: Configuration) -> some View {
        ControlBody(content: configuration.label, selected: selected, primary: primary,
                    pressed: configuration.isPressed, keyboardFocus: keyboardFocus, squareTile: squareTile)
    }

    private struct ControlBody<Content: View>: View {
        @Environment(\.isFocused) private var focused
        let content: Content
        let selected: Bool
        let primary: Bool
        let pressed: Bool
        let keyboardFocus: Bool
        let squareTile: Bool

        var body: some View {
            content
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, squareTile ? 0 : 14)
                .padding(.vertical, squareTile ? 0 : 8)
                .frame(minHeight: squareTile ? nil : 44)
                .foregroundStyle(primary ? Palette.background : (selected ? Palette.accent : Palette.text))
                .background(primary ? Palette.accent : (selected || focused || keyboardFocus ? Palette.selected : Palette.surface),
                            in: RoundedRectangle(cornerRadius: 9))
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(focused || keyboardFocus ? Palette.accent : Palette.border,
                                      lineWidth: focused || keyboardFocus ? 2 : 1)
                }
                .opacity(pressed ? 0.75 : 1)
        }
    }
}

// An opaque backdrop keeps controls legible on bright video and fallback art.
struct PreviewIconStyle: ButtonStyle {
    #if os(tvOS)
    static let target: CGFloat = 54
    #else
    static let target: CGFloat = 44
    #endif
    static let overlayPadding: CGFloat = 4

    var selected = false
    var keyboardFocus = false

    func makeBody(configuration: Configuration) -> some View {
        Icon(content: configuration.label, selected: selected, pressed: configuration.isPressed, keyboardFocus: keyboardFocus)
    }

    private struct Icon<Content: View>: View {
        @Environment(\.isFocused) private var focused
        let content: Content
        let selected: Bool
        let pressed: Bool
        let keyboardFocus: Bool

        var body: some View {
            let highlighted = focused || keyboardFocus
            let target = PreviewIconStyle.target
            content
                .font(.system(size: target * 0.43, weight: .semibold))
                .foregroundStyle(highlighted ? Color.black : (selected ? Palette.accent : Color.white))
                .frame(width: target, height: target)
                .background(highlighted ? Palette.accent : Palette.background, in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(highlighted ? Color.white : Palette.border, lineWidth: highlighted ? 2 : 1)
                }
                .contentShape(Rectangle())
                .opacity(pressed ? 0.85 : 1)
        }
    }
}
