import SwiftUI

enum WordPageNav {
    static let aiKey = "wordPage.aiPlacement"
    static let toneKey = "wordPage.currentTone"
    static let space = "sectionNav"
}

enum AIPlacement: String, CaseIterable, Identifiable {
    case header, bottom
    var id: String { rawValue }
    var title: String { self == .header ? "Header" : "Bottom left" }
}

enum CurrentTone: String, CaseIterable, Identifiable {
    case ink, motif
    var id: String { rawValue }
    var title: String { self == .ink ? "Ink" : "Motif colour" }
}

struct SectionIndex: View {
    struct Row: Identifiable {
        let id: Int
        let title: String
        let tone: Color
    }

    let rows: [Row]
    let current: Int
    let hovered: Int?
    let open: Bool
    var onPick: (Int) -> Void
    var onFrames: ([Int: CGRect]) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var frames: [Int: CGRect] = [:]

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(rows) { row in item(row) }
        }
        .allowsHitTesting(open)
        .accessibilityHidden(!open)
    }

    private func ink(_ row: Row) -> Color {
        if row.id == current { return row.tone }
        return row.id == hovered ? .ink : .ink4
    }

    private func delay(_ row: Row) -> Double {
        open ? Double(rows.count - 1 - row.id) * 0.03 : 0
    }

    private func item(_ row: Row) -> some View {
        let shown = open || reduceMotion
        return Button { onPick(row.id) } label: {
            Text(row.title)
                .font(Theme.detailLabelFont)
                .foregroundStyle(ink(row))
                .lineLimit(1)
                .padding(.trailing, 22)
                .padding(.leading, 40)
                .frame(height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: row.id == hovered ? -6 : 0)
        .animation(.spring(duration: 0.2, bounce: 0), value: hovered)
        .opacity(open ? 1 : 0)
        .blur(radius: shown ? 0 : 6)
        .offset(y: shown ? 0 : 12)
        .animation(.spring(duration: 0.35, bounce: 0).delay(delay(row)), value: open)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(WordPageNav.space)) } action: { r in
            frames[row.id] = r
            onFrames(frames)
        }
        .accessibilityAddTraits(row.id == current ? .isSelected : [])
    }
}
