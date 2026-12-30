import SwiftUI
import UIKit

enum Part3: String, CaseIterable { case hintSearch, askWhich, askRune, deck, first, small, sentence, all, glass }

struct Part3View: View {
    let part: Part3
    var body: some View { ZStack(alignment: .topLeading) { Color.clear; content.offset(x: 20, y: 60) }.frame(width: 375, height: 812).environment(\.colorScheme, .dark) }

    private func word(_ size: CGFloat, _ ink: Color = .ink) -> some View {
        Text("Caprice").font(.system(size: size, weight: Theme.titleWeight)).tracking(size > 30 ? Theme.wordTracking : -0.6).foregroundStyle(ink)
    }
    private func text(_ s: String, _ size: CGFloat, _ weight: Font.Weight, _ ink: Color) -> some View {
        Text(s).font(.system(size: size, weight: weight)).tracking(size > 20 ? Theme.definitionTracking : -0.2).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
    }
    private func ask(_ s: String) -> some View { Text(s).font(.system(size: 18)).foregroundStyle(.black).fixedSize().offset(x: 14, y: 8) }

    @ViewBuilder private var content: some View {
        switch part {
        case .hintSearch:
            Text(SearchMode.search.prompt).font(.system(size: 17)).foregroundStyle(Color(white: 0.72)).padding(.leading, 18).frame(width: 335, height: 46, alignment: .leading).background(.white, in: Capsule())
        case .askWhich: ask("Which word?")
        case .askRune: ask("Look up a word in Rune")
        case .deck:
            CardFace(title: "Caprice", definition: Shot.meaning, restingLight: true).frame(width: 335, height: 268).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        case .first:
            OurCard {
                VStack(alignment: .leading, spacing: 8) { word(20, .ink3); text(Shot.meaning, 28, .semibold, .ink) }
                    .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 22)
            }
        case .small:
            OurCard {
                VStack(alignment: .leading, spacing: 3) { word(24); text(Shot.meaning, 17, .medium, .ink3) }
                    .padding(.horizontal, 20).padding(.top, 13).padding(.bottom, 16)
            }
        case .sentence:
            OurCard {
                VStack(alignment: .leading, spacing: 14) {
                    text("", 28, .semibold, .ink4).hidden().frame(height: 0)
                    Text(Self.line).font(.system(size: 30, weight: .bold)).tracking(-0.6).fixedSize(horizontal: false, vertical: true).padding(.top, -14)
                    text(Shot.meaning, 18, .medium, .ink3)
                }
                .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 20)
            }
        case .all:
            OurCard {
                VStack(alignment: .leading, spacing: 10) {
                    word(28).padding(.bottom, 1)
                    ForEach(Array([Shot.meaning, "A sudden change that nobody expected.", "A brief romance; a fling."].enumerated()), id: \.0) { i, s in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(["(a)", "(b)", "(c)"][i]).font(.system(size: 15)).foregroundStyle(.ink4)
                            text(s, 18, .medium, .inkBody)
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 20)
            }
        case .glass:
            VStack(alignment: .leading, spacing: 6) { word(36, .black); text(Shot.meaning, 20, .medium, Color(white: 0.27)) }
                .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 10).frame(width: 335, alignment: .leading)
        }
    }
    static var line: AttributedString {
        var s = AttributedString("He quit his job on a caprice."); s.foregroundColor = .ink4
        if let r = s.range(of: "caprice") { s[r].foregroundColor = .ink }
        return s
    }
}
