import SwiftUI
@testable import Vocab

let shotFolder = CommandLine.arguments[1], pictureFolder = CommandLine.arguments[2], runeIcon = UIImage(contentsOfFile: CommandLine.arguments[3])!

struct InSheet<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ZStack(alignment: .top) {
            Theme.page
            Image(uiImage: UIImage(contentsOfFile: pictureFolder + "/deck.png")!).resizable().frame(width: 375, height: 812).blur(radius: 8)
            Theme.page.opacity(0.7)
            VStack(spacing: 0) {
                Capsule().fill(.white.opacity(0.18)).frame(width: 36, height: 5).padding(.top, 10).padding(.bottom, 9)
                content()
            }
            .frame(width: 359, height: 750, alignment: .top)
            .background(Theme.sheet)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .padding(.top, 54)
        }
        .frame(width: 375, height: 812)
        .overlay(alignment: .top) { Image(uiImage: UIImage(contentsOfFile: pictureFolder + "/status.png")!).resizable().frame(width: 375, height: 44) }
        .overlay(alignment: .bottom) { Capsule().fill(.white.opacity(0.9)).frame(width: 134, height: 5).padding(.bottom, 8) }
        .clipped()
    }
}

struct SettingsKey: View {
    var body: some View {
        Text("Open Settings").font(.headline).foregroundStyle(Theme.page)
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(Color.ink, in: Capsule())
            .padding(.horizontal, 16).padding(.bottom, 26)
    }
}

struct Icon: View {
    var side: CGFloat = 28
    var body: some View {
        Image(uiImage: runeIcon).resizable().frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: side * 0.23, style: .continuous))
    }
}

struct PathPage: View {
    private let steps = ["Accessibility", "Touch", "Back Tap", "Double Tap"]
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(leading: .back)
            Text("Double tap the back to search a word")
                .font(.system(size: 28, weight: .semibold)).tracking(-0.6).foregroundStyle(.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24).padding(.top, 14)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(steps, id: \.self) { step in
                    HStack(spacing: 12) {
                        Text(step).font(.system(size: 22, weight: .semibold)).tracking(-0.4).foregroundStyle(.ink2)
                    }
                    .frame(height: 54)
                }
                HStack(spacing: 12) {
                    Icon()
                    Text("Search in Rune").font(.system(size: 22, weight: .semibold)).tracking(-0.4).foregroundStyle(.ink)
                }
                .frame(height: 54)
            }
            .padding(.horizontal, 24).padding(.bottom, 22)
            SettingsKey()
        }
    }
}

struct PhoneBack: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 44, style: .continuous).fill(Theme.row).frame(width: 190, height: 384)
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.cardControl).frame(width: 84, height: 84)
                .overlay {
                    ZStack {
                        Circle().fill(Theme.sheet).frame(width: 28).offset(x: -17, y: -17)
                        Circle().fill(Theme.sheet).frame(width: 28).offset(x: -17, y: 17)
                        Circle().fill(Theme.sheet).frame(width: 28).offset(x: 18)
                    }
                }
                .padding(12)
        }
        .overlay {
            ZStack {
                Circle().fill(.white.opacity(0.07)).frame(width: 128)
                Circle().fill(.white.opacity(0.13)).frame(width: 84)
                Circle().fill(Color.ink).frame(width: 42)
            }
            .offset(y: 46)
        }
    }
}

struct PhonePage: View {
    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(leading: .back)
            Spacer(minLength: 0)
            PhoneBack()
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                Text("Double tap to search").font(.title.bold()).foregroundStyle(.ink)
                Text("Accessibility › Touch › Back Tap ›\nDouble Tap › Search in Rune").font(.body).foregroundStyle(.ink3).lineSpacing(3)
            }
            .multilineTextAlignment(.center).padding(.bottom, 24)
            SettingsKey()
        }
    }
}

struct MiniSettings: View {
    private let rows: [(String, String?)] = [("Reachability", "On"), ("Haptic Touch", "Fast"), ("Shake to Undo", "On"), ("Call Accommodations", nil)]
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ZStack {
                Text("Touch").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                HStack { Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(width: 40, height: 40).background(Color(white: 0.14), in: Circle()); Spacer() }
            }
            .padding(.top, 44)
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { i in
                    HStack { Text(rows[i].0); Spacer(); Text(rows[i].1 ?? "").foregroundStyle(Color(white: 0.55)); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(white: 0.35)) }
                        .frame(height: 52)
                }
            }
            .padding(.horizontal, 16).background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 26, style: .continuous)).opacity(0.45)
            HStack { Text("Back Tap"); Spacer(); Text("Off").foregroundStyle(Color(white: 0.6)); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(white: 0.5)) }
                .padding(.horizontal, 16).frame(height: 56)
                .background(Color(white: 0.24), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            Spacer(minLength: 0)
        }
        .font(.system(size: 17)).foregroundStyle(.white)
        .padding(.horizontal, 16).frame(width: 340, height: 560, alignment: .top)
        .background(.black)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 50, topTrailingRadius: 50, style: .continuous))
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.72), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
    }
}

struct StepsPage: View {
    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(leading: .back, title: "Double tap to search")
            Spacer(minLength: 0)
            MiniSettings().scaleEffect(0.86).frame(width: 300, height: 482)
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                Text("Back Tap").font(.title.bold()).foregroundStyle(.ink)
                Text("At the bottom of the Touch page").font(.body).foregroundStyle(.ink3)
            }
            .padding(.bottom, 18)
            SectionDots(titles: ["Touch", "Back Tap", "Double Tap", "Search in Rune"], current: 1) { _ in }.padding(.bottom, 14)
            SettingsKey()
        }
    }
}

@main struct Draw {
    @MainActor static func main() throws {
        func shot(_ name: String, _ view: some View) throws {
            let r = ImageRenderer(content: view.environment(\.colorScheme, .dark).modelContainer(try VocabStore.inMemory())); r.scale = 2
            guard let data = r.uiImage?.pngData() else { return print("no picture", name) }
            try data.write(to: URL(fileURLWithPath: "\(shotFolder)/\(name).png")); print("drew", name)
        }
        try shot("row", InSheet { MenuView() })
        try shot("path", InSheet { PathPage() })
        try shot("phone", InSheet { PhonePage() })
        try shot("steps", InSheet { StepsPage() })
    }
}
