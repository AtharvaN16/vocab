enum Kind: Int, CaseIterable { case definitions, examples, synonyms, antonyms, origin, allWords, favorites }
struct Starburst: Shape {
    func path(in _: CGRect) -> Path {
        Path { p in
            for k in 0..<16 {
                let a = Double.pi * Double(k) / 8 - .pi / 2
                let r: Double = k.isMultiple(of: 2) ? 21 : 13.5
                let pt = CGPoint(x: 24 + cos(a) * r, y: 24 + sin(a) * r)
                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
    }
}
struct QuoteMark: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 23))
            p.addArc(center: CGPoint(x: x + 15, y: 23), radius: 15, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: CGPoint(x: x + 15, y: 40)); p.addLine(to: CGPoint(x: x, y: 40)); p.closeSubpath()
        }
    }
}
struct Diamond: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 24)); p.addLine(to: CGPoint(x: x + 12, y: 9))
            p.addLine(to: CGPoint(x: x + 24, y: 24)); p.addLine(to: CGPoint(x: x + 12, y: 39)); p.closeSubpath()
        }
    }
}
struct HalfDisc: Shape {
    let left: Bool
    func path(in _: CGRect) -> Path {
        Path { p in
            let cx: CGFloat = left ? 22.5 : 25.5
            p.move(to: CGPoint(x: cx, y: 9))
            p.addArc(center: CGPoint(x: cx, y: 24), radius: 15, startAngle: .degrees(270), endAngle: .degrees(90), clockwise: left)
            p.closeSubpath()
        }
    }
}
struct GridSquare: Shape {
    let row: Int, column: Int
    static func centre(_ i: Int) -> CGFloat { 11 + CGFloat(i) * 13 }
    func path(in _: CGRect) -> Path { Path(CGRect(x: Self.centre(column) - 5.5, y: Self.centre(row) - 5.5, width: 11, height: 11)) }
}
struct HeartCell: Shape {
    let row: Int, column: Int
    static let cells = [1, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 18, 22]
    static func centre(_ i: Int) -> CGFloat { 7.8 + CGFloat(i) * 8.4 }
    func path(in _: CGRect) -> Path { Path(CGRect(x: Self.centre(column) - 3.6, y: Self.centre(row) - 3.6, width: 7.2, height: 7.2)) }
}
struct Dot: Shape {
    let x: CGFloat, y: CGFloat
    static let parent = Dot(x: 24, y: 15.75)
    static let children = [Dot(x: 14.75, y: 32.25), Dot(x: 33.25, y: 32.25)]
    var anchor: UnitPoint { UnitPoint(x: x / 48, y: y / 48) }
    func path(in _: CGRect) -> Path { Path(ellipseIn: CGRect(x: x - 8.5, y: y - 8.5, width: 17, height: 17)) }
}
struct Ghost: Shape {
    let kind: Kind
    func path(in r: CGRect) -> Path {
        var p = Path()
        switch kind {
        case .definitions: p.addPath(Starburst().path(in: r))
        case .examples: [7, 26].forEach { p.addPath(QuoteMark(x: $0).path(in: r)) }
        case .synonyms: [4, 20].forEach { p.addPath(Diamond(x: $0).path(in: r)) }
        case .antonyms: [true, false].forEach { p.addPath(HalfDisc(left: $0).path(in: r)) }
        case .origin: ([Dot.parent] + Dot.children).forEach { p.addPath($0.path(in: r)) }
        case .allWords: (0..<9).forEach { p.addPath(GridSquare(row: $0 / 3, column: $0 % 3).path(in: r)) }
        case .favorites: HeartCell.cells.forEach { p.addPath(HeartCell(row: $0 / 5, column: $0 % 5).path(in: r)) }
        }
        return p
    }
}

