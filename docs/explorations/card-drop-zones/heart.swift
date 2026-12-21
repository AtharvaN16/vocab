import SwiftUI
struct CardHeart: View {
    var size: CGFloat = 44
    let arriving: Bool
    var pink = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Bool

    init(size: CGFloat = 44, arriving: Bool, pink: Bool = false) {
        self.size = size
        self.arriving = arriving
        self.pink = pink
        _shown = State(initialValue: !arriving)
    }

    private static let entrance = Animation.spring(duration: 0.55, bounce: 0)

    var body: some View {
        let ink = pink ? SectionMotif.pinkHeart : SectionMotif.inkHeart
        ZStack(alignment: .topLeading) {
            ForEach(HeartCell.cells, id: \.self) { cell in
                let (row, column) = (cell / 5, cell % 5)
                let centre = UnitPoint(x: HeartCell.centre(column) / 48, y: HeartCell.centre(row) / 48)
                HeartCell(row: row, column: column).fill([ink.deep, ink.middle, ink.light][(row + column) % 3])
                    .scaleEffect(shown ? 1 : 0.5, anchor: centre)
                    .opacity(shown ? 1 : 0)
                    .animation(Self.entrance.delay(Double(row + column) * 0.04), value: shown)
            }
        }
        .frame(width: 48, height: 48, alignment: .topLeading)
        .compositingGroup()
        .blur(radius: shown || reduceMotion ? 0 : 2)
        .animation(Self.entrance, value: shown)
        .scaleEffect(size / 48, anchor: .topLeading)
        .frame(width: size, height: size, alignment: .topLeading)
        .onAppear {
            guard !shown else { return }
            var t = Transaction()
            t.disablesAnimations = reduceMotion
            withTransaction(t) { shown = true }
        }
    }
}
