import SwiftUI

struct SearchKey: View {
    let accent: Accent
    let action: () -> Void

    static let size: CGFloat = 72
    static let shape = RoundedRectangle(cornerRadius: 21, style: .continuous)

    var body: some View {
        Button(action: action) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(accent.glyph)
                .frame(width: Self.size, height: Self.size)
                .contentShape(Self.shape)
        }
        .buttonStyle(AccentKeyStyle(shape: Self.shape, fill: accent.fill))
        .accessibilityLabel("Search")
    }
}

struct AccentKeyStyle<S: InsettableShape>: ButtonStyle {
    let shape: S
    let fill: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { AccentKeyFace(shape: shape, fill: fill, down: configuration.isPressed) }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .offset(y: configuration.isPressed ? 1 : 0)
            .animation(configuration.isPressed ? .spring(duration: 0.12, bounce: 0)
                                               : .spring(duration: 0.2, bounce: 0),
                       value: configuration.isPressed)
    }
}

struct AccentKeyFace<S: InsettableShape>: View {
    let shape: S
    let fill: Color
    var down = false

    var body: some View {
        shape.fill(fill.gradient)
            .overlay { shape.fill(fill).opacity(down ? 1 : 0) }
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.25), .clear, .black.opacity(0.18)],
                                                  startPoint: .top, endPoint: .bottom),
                                   lineWidth: 1)
                    .opacity(down ? 0 : 1)
            }
            .overlay { shape.strokeBorder(.black.opacity(0.3), lineWidth: 0.5) }
            .shadow(color: .black.opacity(down ? 0 : 0.4), radius: 0.5, y: 1)
            .shadow(color: .black.opacity(down ? 0 : 0.35), radius: 1.5, y: 2)
    }
}
