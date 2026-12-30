import SwiftUI
import UIKit

/// The sign of the app icon, upright.
nonisolated struct RuneSign: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.height / 104.8, at = { (x: Double, y: Double) in CGPoint(x: r.minX + x * s, y: r.minY + y * s) }
        var p = Path(); p.move(to: at(0, 104.8)); p.addLine(to: at(0, 0)); p.addLine(to: at(43, 31)); p.addLine(to: at(7, 50.5)); p.addLine(to: at(40, 79.6))
        return p.strokedPath(StrokeStyle(lineWidth: 13 * s, lineCap: .round, lineJoin: .round))
    }
}

/// Text straight on Apple's glass: the meaning is the big text. Black in light mode, white in dark mode.
struct GlassText: View {
    enum Brand { case none, sign, icon }
    let brand: Brand, dark: Bool
    private var ink: Color { dark ? Color(white: 0.93) : .black }
    private var soft: Color { dark ? Color(white: 0.62) : Color(white: 0.36) }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                if brand == .icon { Image(uiImage: Shot.icon).resizable().frame(width: 28, height: 28).clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous)) }
                Text("Caprice").font(.system(size: 20, weight: Theme.titleWeight)).tracking(-0.5).foregroundStyle(soft)
                Spacer()
                if brand == .sign { RuneSign().fill(ink).frame(width: 9.5, height: 20).padding(.trailing, 5) }
            }
            .frame(height: 28)
            Text(Shot.meaning).font(.system(size: 28, weight: .semibold)).tracking(Theme.definitionTracking).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14).padding(.top, 5).padding(.bottom, 12).frame(width: 335, alignment: .leading)
    }
}

/// Apple's parts. Light: measured from pictures of iOS 26. Dark: an estimate with Apple's dark system colours.
struct Keys4: View {
    let last: String, dark: Bool
    var body: some View {
        HStack(spacing: 12) {
            Text("Cancel").foregroundStyle(dark ? .white : .black).frame(maxWidth: .infinity).frame(height: 46).background(Color(red: 0.47, green: 0.47, blue: 0.5).opacity(dark ? 0.36 : 0.2), in: Capsule())
            Text(last).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46).background(dark ? Color(red: 0.04, green: 0.52, blue: 1) : Color(red: 0, green: 0.478, blue: 1), in: Capsule())
        }
        .font(.system(size: 17, weight: .medium)).frame(width: 335)
    }
}

struct Field4: View {
    let text: String?, dark: Bool
    var body: some View {
        HStack {
            Text(text ?? "Word").foregroundStyle(text == nil ? Color(white: dark ? 0.5 : 0.72) : dark ? .white : .black)
            Spacer()
            if text != nil { Image(systemName: "xmark.circle.fill").foregroundStyle(Color(white: 0.6)) }
        }
        .font(.system(size: 17)).padding(.leading, 18).padding(.trailing, 14).frame(width: 335, height: 46).background(Color(white: dark ? 0.25 : 1), in: Capsule())
    }
}

struct Part4: View {
    static let names = ["askSign", "askName", "askBoth", "field", "fieldTyped", "cancelDone", "cancelAdd", "plain", "sign", "icon"]
    let name: String, dark: Bool
    var body: some View {
        switch name {
        case "askSign": ask("ᚱ  Look up a word")
        case "askName": ask("Look up a word in Rune")
        case "askBoth": ask("ᚱ  Look up a word in Rune")
        case "field": Field4(text: nil, dark: dark)
        case "fieldTyped": Field4(text: Shot.word, dark: dark)
        case "cancelDone": Keys4(last: "Done", dark: dark)
        case "cancelAdd": Keys4(last: "Add", dark: dark)
        case "plain": GlassText(brand: .none, dark: dark)
        case "sign": GlassText(brand: .sign, dark: dark)
        default: GlassText(brand: .icon, dark: dark)
        }
    }
    private func ask(_ s: String) -> some View { Text(s).font(.system(size: 18)).foregroundStyle(dark ? .white : .black).frame(width: 321, height: 34, alignment: .leading).padding(.leading, 14) }
}
