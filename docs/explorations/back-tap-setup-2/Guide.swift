import SwiftUI
import UIKit

let shotFolder = CommandLine.arguments[1], pictureFolder = CommandLine.arguments[2], runeIcon = UIImage(contentsOfFile: CommandLine.arguments[3])!

enum S {
    static let sheet = Theme.tabCard, tile = Theme.tile, lifted = Theme.grey(Theme.tileLiftedGrey)
    static let blue = Color(red: 0x3A / 255, green: 0x4E / 255, blue: 0xD2 / 255)
    static let tileShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    static let blockShape = RoundedRectangle(cornerRadius: 22, style: .continuous)
}

struct Phone<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.page
            Image(uiImage: UIImage(contentsOfFile: pictureFolder + "/deck.png")!).resizable().frame(width: 375, height: 812).blur(radius: 8)
            Theme.page.opacity(0.7)
            VStack(spacing: 0) {
                Capsule().fill(S.lifted).frame(width: 40, height: 5).padding(.top, 10).padding(.bottom, 9)
                content()
            }
            .frame(width: 359)
            .background(S.sheet, in: RoundedRectangle(cornerRadius: 38, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 38, style: .continuous))
            .padding(.bottom, 8)
        }
        .frame(width: 375, height: 812)
        .overlay(alignment: .top) { Image(uiImage: UIImage(contentsOfFile: pictureFolder + "/status.png")!).resizable().frame(width: 375, height: 44) }
        .overlay(alignment: .bottom) { Capsule().fill(.white.opacity(0.9)).frame(width: 134, height: 5).padding(.bottom, 13) }
        .clipped()
    }
}

struct Key: View {
    let title: String
    var ink = Theme.page
    var body: some View {
        Text(title).font(.system(size: 19, weight: .bold)).tracking(-0.3).foregroundStyle(ink)
            .frame(maxWidth: .infinity).frame(height: 56).background(Color.ink, in: Capsule())
    }
}

struct Header: View {
    let title: String
    var body: some View {
        ZStack {
            Text(title).font(.system(size: 22, weight: .bold)).tracking(-0.4).foregroundStyle(.ink)
            HStack {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: Theme.glyphWeight)).foregroundStyle(.ink)
                    .frame(width: Theme.headerKey, height: Theme.headerKey).background(S.tile, in: Circle())
                Spacer()
            }
        }
        .padding(.horizontal, 16)
    }
}

struct Dotted: View {
    var side: CGFloat = 24, line: CGFloat = 2
    var ink = Color.ink4
    var body: some View {
        let count = (Double.pi * Double(side) / Double(line * 2.35)).rounded()
        Circle().inset(by: line / 2)
            .stroke(ink, style: StrokeStyle(lineWidth: line, lineCap: .round, dash: [0.01, .pi * (side - line) / count]))
            .frame(width: side, height: side)
    }
}

struct Tick: View {
    var side: CGFloat = 26
    var fill = Color.white, ink = S.blue
    var body: some View {
        Image(systemName: "checkmark").font(.system(size: side * 0.46, weight: .black)).foregroundStyle(ink)
            .frame(width: side, height: side).background(fill, in: Circle())
    }
}

struct Row: View {
    let glyph: String, name: String
    var value: String?, done = false
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: glyph).font(.system(size: 18, weight: .bold)).foregroundStyle(.ink).frame(width: 24)
            Text(name).font(.system(size: 18, weight: .semibold)).tracking(-0.2).foregroundStyle(.ink)
            Spacer(minLength: 8)
            if let value { Text(value).font(.system(size: 17, weight: .medium)).foregroundStyle(.ink4) }
            if done { Tick(side: 24, fill: .ink, ink: S.sheet) } else {
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(.ink5)
            }
        }
        .frame(height: 54)
    }
}

struct SettingsRows: View {
    var done = false
    var body: some View {
        VStack(spacing: 0) {
            if done { Row(glyph: "hand.tap.fill", name: "Search from any app", done: true) }
            Row(glyph: "hand.draw.fill", name: "Gesture guide")
            Row(glyph: "speaker.wave.2.fill", name: "Pronunciation", value: "American")
            Row(glyph: "sparkles", name: "AI", value: "Automatic")
            Row(glyph: "square.stack.fill", name: "Your words")
            Row(glyph: "info.circle.fill", name: "About")
        }
        .padding(.horizontal, 24)
    }
}

struct WayIn: View {
    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 0) {
                Text("Search from any app").font(.system(size: 24, weight: .heavy)).tracking(-0.5).foregroundStyle(.white)
                Text("Double tap the back of your iPhone\nand type a word.").font(.system(size: 16, weight: .medium)).lineSpacing(1).foregroundStyle(.white.opacity(0.82))
                    .padding(.top, 6)
                Key(title: "Set up").padding(.top, 20)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 18)
            .frame(maxWidth: .infinity).background(S.blue, in: S.blockShape).padding(.horizontal, 16)
            SettingsRows()
        }
        .padding(.top, 6).padding(.bottom, 34)
    }
}

struct PathPage: View {
    private let steps = [("accessibility", "Accessibility"), ("hand.point.up.left.fill", "Touch"), ("iphone.gen3", "Back Tap"), ("circle.grid.2x1.fill", "Double Tap")]
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "Double tap")
            VStack(spacing: 8) {
                ForEach(steps, id: \.1) { step in
                    HStack(spacing: 14) {
                        Image(systemName: step.0).font(.system(size: 18, weight: .bold)).foregroundStyle(.ink3).frame(width: 24)
                        Text(step.1).font(.system(size: 19, weight: .semibold)).tracking(-0.3).foregroundStyle(.ink2)
                        Spacer()
                    }
                    .padding(.horizontal, 20).frame(height: 60).background(S.tile, in: S.tileShape)
                }
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .heavy)).foregroundStyle(.white).frame(width: 24).padding(.top, 2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Search in Rune").font(.system(size: 19, weight: .bold)).tracking(-0.3).foregroundStyle(.white)
                        Text("Far down the list, under Shortcuts.").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.82))
                    }
                    Spacer()
                    Tick()
                }
                .padding(.horizontal, 20).padding(.vertical, 20).background(S.blue, in: S.tileShape)
            }
            .padding(.horizontal, 24).padding(.top, 26)
            Key(title: "Open Settings").padding(.horizontal, 24).padding(.top, 26)
        }
        .padding(.bottom, 38)
    }
}

struct Back<Spot: View>: View {
    var width: CGFloat = 210, tilted = true
    @ViewBuilder var spot: () -> Spot
    var body: some View {
        let u = width / 210
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 46 * u, style: .continuous).fill(S.tile)
            RoundedRectangle(cornerRadius: 28 * u, style: .continuous).fill(S.lifted).frame(width: 92 * u, height: 92 * u)
                .overlay {
                    ZStack {
                        Circle().fill(S.sheet).frame(width: 32 * u).offset(x: -18 * u, y: -18 * u)
                        Circle().fill(S.sheet).frame(width: 32 * u).offset(x: -18 * u, y: 18 * u)
                        Circle().fill(S.sheet).frame(width: 32 * u).offset(x: 20 * u)
                    }
                }
                .padding(14 * u)
        }
        .frame(width: width, height: 428 * u)
        .overlay(alignment: .top) { if tilted { spot().padding(.top, 212 * u) } }
        .rotationEffect(.degrees(-4))
        .overlay(alignment: .top) { if !tilted { spot().padding(.top, 206 * u) } }
    }
}

struct PhonePage: View {
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "").overlay { EmptyView() }
            VStack(spacing: 2) {
                Text("Double tap").foregroundStyle(.ink5)
                Text("Search a word").foregroundStyle(.ink)
            }
            .font(.system(size: 36, weight: .heavy)).tracking(-1)
            HStack(spacing: 8) { Dotted(side: 18, line: 2, ink: .ink2); Text("Not tried yet").font(.system(size: 17, weight: .semibold)).foregroundStyle(.ink2) }.padding(.top, 10)
            Back(width: 190, tilted: false) {
                HStack(spacing: 9) {
                    Image(systemName: "gearshape.fill").font(.system(size: 18, weight: .bold))
                    Text("Open Settings").font(.system(size: 19, weight: .bold)).tracking(-0.3)
                }
                .foregroundStyle(Theme.page).fixedSize().padding(.horizontal, 24).frame(height: 56).background(Color.ink, in: Capsule())
            }
            .padding(.top, 26)
            Text("Accessibility › Touch › Back Tap ›\nDouble Tap › Search in Rune").font(.system(size: 16, weight: .medium)).lineSpacing(3).foregroundStyle(.ink3).multilineTextAlignment(.center).padding(.top, 26)
        }
        .padding(.bottom, 40)
    }
}

struct AppleTouchPage: View {
    private let rows: [(String, String)] = [("Haptic Touch", "Fast"), ("Shake to Undo", "On"), ("Call Accommodations", "")]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                Text("Touch").font(.system(size: 17, weight: .semibold))
                HStack { Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).frame(width: 38, height: 38).background(Theme.grey(0.14), in: Circle()); Spacer() }
            }
            .padding(.top, 20)
            VStack(spacing: 0) {
                ForEach(rows, id: \.0) { row in
                    HStack { Text(row.0); Spacer(); Text(row.1).foregroundStyle(Theme.grey(0.5)); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.grey(0.35)) }.frame(height: 50)
                }
            }
            .padding(.horizontal, 16).background(Theme.grey(0.11), in: RoundedRectangle(cornerRadius: 24, style: .continuous)).opacity(0.42)
            HStack { Text("Back Tap").fontWeight(.semibold); Spacer(); Text("Off").foregroundStyle(.white.opacity(0.75)); Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(.white.opacity(0.75)) }
                .padding(.horizontal, 16).frame(height: 56).background(S.blue, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .font(.system(size: 17)).foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.bottom, 26).frame(width: 278)
        .background(.black, in: RoundedRectangle(cornerRadius: 40, style: .continuous))
        .rotationEffect(.degrees(-3))
    }
}

struct StepsPage: View {
    private func tab(_ glyph: String, _ name: String, on: Bool = false) -> some View {
        HStack(spacing: on ? 9 : 7) {
            Image(systemName: glyph).font(.system(size: on ? 18 : 15, weight: .bold))
            Text(name).font(.system(size: on ? 19 : 16, weight: on ? .bold : .semibold)).tracking(-0.3)
        }
        .foregroundStyle(on ? Color.ink : .ink4).fixedSize().padding(.horizontal, on ? 18 : 12).frame(height: 50)
        .background { if on { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(S.tile) } }
    }
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "Double tap")
            HStack(alignment: .firstTextBaseline) {
                Text("Back Tap").foregroundStyle(.ink)
                Spacer()
                (Text("3").foregroundStyle(.ink) + Text("/5").foregroundStyle(.ink5)).monospacedDigit()
            }
            .font(.system(size: 26, weight: .heavy)).tracking(-0.5).padding(.horizontal, 28).padding(.top, 26)
            AppleTouchPage().padding(.top, 26)
            Key(title: "Open Settings").padding(.horizontal, 24).padding(.top, 34)
            HStack(spacing: 4) {
                tab("hand.point.up.left.fill", "Touch"); tab("iphone.gen3", "Back Tap", on: true); tab("circle.grid.2x1.fill", "Double Tap")
            }
            .fixedSize().frame(width: 359).padding(.top, 24)
        }
        .padding(.bottom, 32)
    }
}

struct TryPage: View {
    var works = false
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "")
            VStack(spacing: 2) {
                Text("Double tap").foregroundStyle(.ink5)
                Text(works ? "It works" : "Try it now").foregroundStyle(.ink)
            }
            .font(.system(size: 36, weight: .heavy)).tracking(-1)
            Back(width: 210) {
                ZStack {
                    if works {
                        Circle().fill(S.blue).frame(width: 104, height: 104)
                        Image(systemName: "checkmark").font(.system(size: 44, weight: .black)).foregroundStyle(.white)
                    } else {
                        Dotted(side: 104, line: 3.5, ink: .ink3)
                        Dotted(side: 56, line: 3.5, ink: .ink3)
                    }
                }
            }
            .padding(.top, 34)
            Group {
                if works { Key(title: "Done") } else { Text("Open Settings again").font(.system(size: 17, weight: .semibold)).foregroundStyle(.ink3).frame(height: 56) }
            }
            .padding(.horizontal, 24).padding(.top, 30)
        }
        .padding(.bottom, 38)
    }
}

@main struct Draw {
    @MainActor static func main() throws {
        func shot(_ name: String, _ view: some View) throws {
            let r = ImageRenderer(content: view.environment(\.colorScheme, .dark)); r.scale = 2
            guard let data = r.uiImage?.pngData() else { return print("no picture", name) }
            try data.write(to: URL(fileURLWithPath: "\(shotFolder)/\(name).png")); print("drew", name)
        }
        try shot("row", Phone { WayIn() })
        try shot("path", Phone { PathPage() })
        try shot("phone", Phone { PhonePage() })
        try shot("steps", Phone { StepsPage() })
        try shot("try", Phone { TryPage() })
        try shot("works", Phone { TryPage(works: true) })
        try shot("after", Phone { SettingsRows(done: true).padding(.top, 10).padding(.bottom, 34) })
    }
}
