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

    private var color: Color {
        let shades: [Color] = [.mint, .cyan, .orange, .pink, .purple, .yellow]
        return shades[channel.ordinal % shades.count]
    }

    var body: some View {
        Text(channel.callSign)
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .padding(.horizontal, 5)
            .frame(width: 49, height: 35)
            .foregroundStyle(color)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))
            .accessibilityHidden(true)
    }
}

struct ControlStyle: ButtonStyle {
    var selected = false
    var primary = false

    func makeBody(configuration: Configuration) -> some View {
        ControlBody(content: configuration.label, selected: selected, primary: primary,
                    pressed: configuration.isPressed)
    }

    private struct ControlBody<Content: View>: View {
        @Environment(\.isFocused) private var focused
        let content: Content
        let selected: Bool
        let primary: Bool
        let pressed: Bool

        var body: some View {
            content
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .foregroundStyle(primary ? Palette.background : (selected ? Palette.accent : Palette.text))
                .background(primary ? Palette.accent : (selected || focused ? Palette.selected : Palette.surface),
                            in: RoundedRectangle(cornerRadius: 9))
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(focused ? Palette.accent : Palette.border, lineWidth: focused ? 2 : 1)
                }
                .opacity(pressed ? 0.75 : 1)
        }
    }
}
