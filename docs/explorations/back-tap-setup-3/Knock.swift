import SwiftUI
import UIKit

let shotFolder = CommandLine.arguments[1], pictureFolder = CommandLine.arguments[2], runeIcon = UIImage(contentsOfFile: CommandLine.arguments[3])!

enum S {
    static let blue = Color(red: 0x3A / 255, green: 0x4E / 255, blue: 0xD2 / 255)
    static let tile = Theme.tile, lifted = Theme.grey(Theme.tileLiftedGrey)
    static func over(_ base: Color, _ share: Double) -> Color { base.mix(with: .white, by: share, in: .device) }
}

nonisolated struct Raido: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.height / 64
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + x * s, y: r.midY + y * s) }
        var p = Path()
        p.move(to: pt(-13, 32)); p.addLine(to: pt(-13, -32)); p.addLine(to: pt(13, -13.5)); p.addLine(to: pt(-5.5, -0.5)); p.addLine(to: pt(11.5, 17))
        return p
    }
}

struct Screen<Content: View>: View {
    var top: String?, line = "", key: String?
    @ViewBuilder var object: () -> Content
    var body: some View {
        ZStack(alignment: .top) {
            Theme.page
            object().offset(y: 262)
            VStack(spacing: 1) {
                if let top { Text(top).foregroundStyle(.ink5) }
                Text(line).foregroundStyle(.ink)
            }
            .font(.system(size: 36, weight: .heavy)).tracking(-1.1).fixedSize().padding(.top, 124)
            HStack {
                Image(systemName: "xmark").font(.system(size: 17, weight: Theme.glyphWeight)).foregroundStyle(.ink)
                    .frame(width: Theme.headerKey, height: Theme.headerKey).background(S.tile, in: Circle())
                Spacer()
            }
            .padding(.leading, 16).padding(.top, 52)
        }
        .frame(width: 375, height: 812, alignment: .top)
        .overlay(alignment: .bottom) {
            if let key {
                Text(key).font(.system(size: 20, weight: .bold)).tracking(-0.4).foregroundStyle(Theme.page)
                    .padding(.horizontal, 40).frame(height: 60).background(Color.ink, in: Capsule()).padding(.bottom, 58)
            }
        }
        .modifier(Glass())
    }
}

struct Glass: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) { Image(uiImage: UIImage(contentsOfFile: pictureFolder + "/status.png")!).resizable().frame(width: 375, height: 44) }
            .overlay(alignment: .bottom) { Capsule().fill(.white.opacity(0.9)).frame(width: 134, height: 5).padding(.bottom, 9) }
            .clipped()
    }
}

struct Shell: View {
    static let width: CGFloat = 306, height: CGFloat = 628, corner: CGFloat = 62
    var on = false
    var body: some View {
        let shell = on ? S.blue : S.tile
        ZStack {
            Group {
                RoundedRectangle(cornerRadius: 2).frame(width: 6, height: 74).offset(x: -Self.width / 2, y: -128)
                RoundedRectangle(cornerRadius: 2).frame(width: 6, height: 44).offset(x: Self.width / 2, y: -170)
                RoundedRectangle(cornerRadius: 2).frame(width: 6, height: 44).offset(x: Self.width / 2, y: -112)
            }
            .foregroundStyle(on ? S.over(S.blue, 0.12) : S.lifted)
            RoundedRectangle(cornerRadius: Self.corner, style: .continuous).fill(shell)
            RoundedRectangle(cornerRadius: Self.corner, style: .continuous).inset(by: 1).stroke(S.over(shell, on ? 0.2 : 0.1), lineWidth: 2)
        }
        .frame(width: Self.width, height: Self.height)
    }
}

struct Lens: View {
    var on = false
    var body: some View {
        ZStack {
            Circle().fill(on ? S.over(S.blue, 0.3) : Theme.grey(0.36))
            Circle().inset(by: 3.5).fill(on ? Color(red: 0.09, green: 0.12, blue: 0.36) : Theme.grey(0.07))
            Circle().inset(by: 14).fill(on ? Color(red: 0.15, green: 0.2, blue: 0.52) : Theme.grey(0.15))
            Circle().fill(.white.opacity(0.35)).frame(width: 5, height: 5).offset(x: -7, y: -8)
        }
        .frame(width: 50, height: 50)
    }
}

struct Back: View {
    var taps = 0, on = false
    var body: some View {
        let shell = on ? S.blue : S.tile
        ZStack {
            Shell(on: on)
            Group {
                Circle().fill(on ? S.over(S.blue, 0.08) : taps > 1 ? S.blue : Theme.grey(0.225)).frame(width: 236)
                Circle().fill(on ? S.over(S.blue, 0.17) : taps > 0 ? S.blue : S.lifted).frame(width: 140)
                Raido().stroke(.white, style: StrokeStyle(lineWidth: 9.5, lineCap: .round, lineJoin: .round)).frame(width: 40, height: 58)
            }
            .offset(y: -8)
            RoundedRectangle(cornerRadius: 40, style: .continuous).fill(S.over(shell, on ? 0.13 : 0.08))
                .overlay {
                    ZStack {
                        Lens(on: on).offset(x: -29, y: -29); Lens(on: on).offset(x: -29, y: 29); Lens(on: on).offset(x: 29)
                        Circle().fill(on ? .white.opacity(0.8) : Theme.grey(0.62)).frame(width: 12, height: 12).offset(x: 29, y: -43)
                    }
                }
                .frame(width: 134, height: 134).offset(x: -Self.edge, y: -Self.rise)
        }
        .rotationEffect(.degrees(-5))
    }
    private static let edge = Shell.width / 2 - 134 / 2 - 18, rise = Shell.height / 2 - 134 / 2 - 18
}

struct Front: View {
    var body: some View {
        ZStack(alignment: .top) {
            Shell()
            RoundedRectangle(cornerRadius: Shell.corner - 9, style: .continuous).fill(S.blue).padding(9)
            Capsule().fill(.black).frame(width: 86, height: 25).padding(.top, 21)
            Answer().padding(.top, 64)
        }
        .frame(width: Shell.width, height: Shell.height)
        .rotationEffect(.degrees(-5))
    }
}

struct Answer: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Image(uiImage: runeIcon).resizable().interpolation(.high).frame(width: 28, height: 28).clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                Text("Caprice").font(.system(size: 20, weight: Theme.titleWeight)).tracking(-0.5).foregroundStyle(.white.opacity(0.78))
                Spacer(minLength: 0)
            }
            Text("A sudden change of mind").font(.system(size: 28, weight: .semibold)).tracking(Theme.definitionTracking).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 20).frame(width: 268, alignment: .leading)
        .background(S.over(S.blue, 0.16), in: RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 34, style: .continuous).inset(by: 0.5).stroke(.white.opacity(0.22), lineWidth: 1) }
    }
}

struct AppleTouch: View {
    private func group(_ rows: [(String, String)]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { i in
                HStack(spacing: 8) {
                    Text(rows[i].0); Spacer()
                    if rows[i].1 == "switch" {
                        Capsule().fill(Color(red: 0.19, green: 0.82, blue: 0.35)).frame(width: 63, height: 28).overlay(alignment: .trailing) { Capsule().fill(.white).frame(width: 38, height: 24).padding(2) }
                    } else {
                        Text(rows[i].1).foregroundStyle(Theme.grey(0.56)); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.grey(0.36))
                    }
                }
                .frame(height: 52)
                .overlay(alignment: .bottom) { if i < rows.count - 1 { Rectangle().fill(Theme.grey(0.2)).frame(height: 0.5) } }
            }
        }
        .padding(.horizontal, 18).background(Theme.grey(0.11), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
    private func note(_ text: String) -> some View { Text(text).font(.system(size: 13)).foregroundStyle(Theme.grey(0.56)).padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 24) }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Text("Touch").font(.system(size: 17, weight: .semibold))
                HStack { Image(systemName: "chevron.left").font(.system(size: 19, weight: .medium)).frame(width: 44, height: 44).background(Theme.grey(0.13), in: Circle()); Spacer() }
            }
            .padding(.top, 54).padding(.bottom, 22)
            group([("AssistiveTouch", "Off")])
            note("AssistiveTouch allows you to use your iPhone if you have difficulty touching the screen.")
            group([("Haptic Touch", "Fast"), ("Touch Accommodations", "Off")])
            Color.clear.frame(height: 24)
            group([("Shake to Undo", "switch"), ("Vibration", "switch")])
            Color.clear.frame(height: 24)
            group([("Call Audio Routing", "Automatic"), ("Back Tap", "Off")])
            note("Double or triple tap on the back of your iPhone to perform actions quickly.")
            Spacer(minLength: 0)
        }
        .font(.system(size: 17)).foregroundStyle(.white).padding(.horizontal, 16)
        .frame(width: 375, height: 812, alignment: .top).background(.black)
        .overlay(alignment: .bottomTrailing) { Helper().padding(.trailing, 14).padding(.bottom, 32) }
        .modifier(Glass())
    }
}

struct Helper: View {
    var body: some View {
        VStack(spacing: 0) {
            Text("Touch").foregroundStyle(.white.opacity(0.42))
            Text("Back Tap").foregroundStyle(.white)
        }
        .font(.system(size: 34, weight: .heavy)).tracking(-1)
        .frame(width: 228, height: 128)
        .background { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(S.blue).shadow(color: .black.opacity(0.5), radius: 18, y: 8) }
    }
}

@main struct Draw {
    @MainActor static func main() throws {
        func shot(_ name: String, _ view: some View) throws {
            let r = ImageRenderer(content: view.environment(\.colorScheme, .dark)); r.scale = 2
            guard let data = r.uiImage?.pngData() else { return print("no picture", name) }
            try data.write(to: URL(fileURLWithPath: "\(shotFolder)/\(name).png")); print("drew", name)
        }
        try shot("rest", Screen(top: "Look up a word", line: "Tap the back twice") { Back() })
        try shot("one", Screen(top: "Look up a word", line: "Tap the back twice") { Back(taps: 1) })
        try shot("answer", Screen(top: "It works in Rune", line: "Now in any app", key: "Open Settings") { Front() })
        try shot("settings", AppleTouch())
        try shot("on", Screen(top: "Tap the back twice", line: "In any app", key: "Done") { Back(on: true) })
    }
}
