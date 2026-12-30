import SwiftUI
import SwiftData
import UIKit

@MainActor enum Shot {
    static var found = true
    static var added = false
    static let word = "caprice"
    static let meaning = "An impulsive, seemingly unmotivated action, change of mind, or notion."
    static let senses = [Sense(partOfSpeech: "Noun", definition: meaning, examples: [])]
    static let icon = UIImage(contentsOfFile: ProcessInfo.processInfo.environment["ICON"] ?? "") ?? UIImage()
}

enum Part: String, CaseIterable {
    case book, menu, player
    case search, prompt, typed, sheetWait, sheetFound, sheetAdded, toast
    case box, boxPrompt, boxTyped, boxSaved
    case card, cardAdded
    case say, sayWord, sayMeaning, sayAdd, sayAdded
    case deck, deckCard, home
    case w0, w1, w2, w3
    static let words = ["caprice", "solace", "sarcastic", "discontented"]
}

/// Another app: a page of Pride and Prejudice, chapter 1.
struct BookPage: View {
    var only: String?
    static let paper = Color(uiColor: UIColor(red: 0.953, green: 0.949, blue: 0.937, alpha: 1))
    static let lines = [
        "“But I hope you will get over it, and live to see many young men of four thousand a year come into the neighbourhood.”",
        "“It will be no use to us, if twenty such should come, since you will not visit them.”",
        "“Depend upon it, my dear, that when there are twenty, I will visit them all.”",
        "Mr. Bennet was so odd a mixture of quick parts, sarcastic humour, reserve, and caprice, that the experience of three-and-twenty years had been insufficient to make his wife understand his character.",
        "Her mind was less difficult to develop. She was a woman of mean understanding, little information, and uncertain temper. When she was discontented, she fancied herself nervous.",
        "The business of her life was to get her daughters married; its solace was visiting and news.",
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Chapter 1").font(.system(size: 14, weight: .medium)).foregroundStyle(only == nil ? Color(white: 0.55) : .clear)
                .frame(maxWidth: .infinity).padding(.bottom, 6)
            ForEach(Self.lines, id: \.self) { line in Text(styled(line)).lineSpacing(4.5) }
            Spacer(minLength: 0)
        }
        .font(.system(size: 19))
        .padding(.horizontal, 26)
        .padding(.top, 56)
        .frame(width: 375, height: 812, alignment: .topLeading)
        .background(only == nil ? Self.paper : .clear)
    }
    private func styled(_ s: String) -> AttributedString {
        var t = AttributedString(s); t.foregroundColor = only == nil ? Color(white: 0.13) : .clear
        if let only, let r = t.range(of: only) { t[r].foregroundColor = .black }
        return t
    }
}

/// Another app: something you listen to.
struct PlayerPage: View {
    private let ink = Color(white: 0.13), soft = Color(white: 0.5)
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Color(red: 0.16, green: 0.25, blue: 0.30)
                Circle().fill(Color(red: 0.86, green: 0.55, blue: 0.33)).frame(width: 190, height: 190).offset(x: 150, y: -96)
                Rectangle().fill(Color(red: 0.10, green: 0.17, blue: 0.21)).frame(height: 104)
            }
            .frame(width: 319, height: 319).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text("The long winter").font(.system(size: 24, weight: .bold)).foregroundStyle(ink).padding(.top, 34)
            Text("Episode 14").font(.system(size: 19)).foregroundStyle(soft).padding(.top, 4)
            ZStack(alignment: .leading) {
                Capsule().fill(Color(white: 0.82)).frame(height: 5)
                Capsule().fill(ink).frame(width: 132, height: 5)
            }.padding(.top, 34)
            HStack { Text("18:42"); Spacer(); Text("-26:05") }.font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(soft).padding(.top, 9)
            HStack(spacing: 52) {
                Image(systemName: "gobackward.15").font(.system(size: 30, weight: .medium))
                Image(systemName: "pause.fill").font(.system(size: 44))
                Image(systemName: "goforward.30").font(.system(size: 30, weight: .medium))
            }.foregroundStyle(ink).frame(maxWidth: .infinity).padding(.top, 34)
        }
        .padding(.horizontal, 28).padding(.top, 84)
        .frame(width: 375, height: 812, alignment: .topLeading).background(BookPage.paper)
    }
}

/// Rune's card inside Apple's pop-up at the top of the screen.
struct SnippetCard: View {
    let added: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Caprice").font(.system(size: Theme.detailWordSize, weight: Theme.titleWeight)).tracking(Theme.wordTracking).foregroundStyle(.ink)
            Text(Shot.meaning).font(.system(size: 22, weight: .semibold)).tracking(Theme.definitionTracking).foregroundStyle(.inkBody)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            AddKey(width: 319, openWidth: 319, room: 0, ready: true, added: added, names: [], open: .constant(false)) { _ in }.padding(.top, 22)
        }
        .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 20)
        .frame(width: 359, alignment: .leading)
        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 38, style: .continuous))
    }
}

/// Apple's own box that asks for text. The look is approximate.
struct AskBox: View {
    enum Text_ { case none, prompt, typed }
    let show: Text_
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(uiImage: Shot.icon).resizable().frame(width: 30, height: 30).clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text("Which word?").font(.headline).foregroundStyle(.white)
            }
            Text(show == .typed ? "caprice" : "Word").font(.system(size: 20)).foregroundStyle(show == .typed ? .white : Color(white: 0.5)).opacity(show == .none ? 0 : 1)
                .padding(.horizontal, 14).frame(maxWidth: .infinity, alignment: .leading).frame(height: 46)
                .background(Color(white: 0.24), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            HStack(spacing: 10) {
                Text("Cancel").frame(maxWidth: .infinity).frame(height: 46).background(Color(white: 0.27), in: Capsule())
                Text("Done").frame(maxWidth: .infinity).frame(height: 46).background(Color(red: 0.04, green: 0.52, blue: 1), in: Capsule())
            }.font(.headline).foregroundStyle(.white)
        }
        .padding(18).frame(width: 359).background(Color(white: 0.155), in: RoundedRectangle(cornerRadius: 38, style: .continuous))
    }
}

struct SavedBox: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark").font(.system(size: 22, weight: .heavy)).foregroundStyle(.ink)
            Text("Caprice").font(.system(size: 26, weight: Theme.titleWeight)).tracking(-0.6).foregroundStyle(.ink)
            Spacer()
            Text("Saved").font(.system(size: 18, weight: .semibold)).foregroundStyle(.ink3)
        }
        .padding(.horizontal, 24).frame(width: 359, height: 76).background(Theme.sheet, in: RoundedRectangle(cornerRadius: 38, style: .continuous))
    }
}

struct PartView: View {
    let part: Part
    var body: some View { ZStack(alignment: .topLeading) { Color.clear; content }.frame(width: 375, height: 812).environment(\.colorScheme, .dark) }

    @ViewBuilder private var content: some View {
        switch part {
        case .book: BookPage()
        case .w0, .w1, .w2, .w3: BookPage(only: Part.words[Int(String(part.rawValue.last!))!])
        case .player: PlayerPage()
        case .menu:
            HStack(spacing: 0) {
                ForEach(["Copy", "Look Up", "Translate"], id: \.self) { Text($0).padding(.horizontal, 17) }
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).padding(.trailing, 17).padding(.leading, 4)
            }
            .font(.system(size: 16, weight: .medium)).foregroundStyle(.white).frame(height: 46).background(Color(white: 0.17), in: Capsule()).fixedSize().position(x: 187.5, y: 400)
        case .search: search
        case .prompt: typing(SearchMode.search.prompt, .ink4)
        case .typed: typing(Shot.word, .ink)
        case .sheetWait, .sheetFound, .sheetAdded:
            SearchWordStage(pick: SearchPick(text: Shot.word), onAsk: { _ in }, onDone: {}).safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0)).frame(width: 375, height: 812)
        case .toast: ToastView(toast: .done("Added to", "All words"), undo: {}) {}.position(x: 187.5, y: 406)
        case .box: AskBox(show: .none).offset(x: 8, y: 50)
        case .boxPrompt: AskBox(show: .prompt).offset(x: 8, y: 50)
        case .boxTyped: AskBox(show: .typed).offset(x: 8, y: 50)
        case .boxSaved: SavedBox().offset(x: 8, y: 50)
        case .card: SnippetCard(added: false).offset(x: 8, y: 50)
        case .cardAdded: SnippetCard(added: true).offset(x: 8, y: 50)
        case .say: saying(Text("Say a word").foregroundStyle(.ink4))
        case .sayWord: saying(Text("Caprice").foregroundStyle(.ink))
        case .sayMeaning:
            Text(Shot.meaning).font(.system(size: Theme.cardDefinitionSize, weight: .semibold)).tracking(Theme.definitionTracking).foregroundStyle(.inkBody)
                .frame(width: 311, alignment: .leading).fixedSize(horizontal: false, vertical: true).offset(x: 32, y: 186)
        case .sayAdd, .sayAdded:
            AddKey(width: 327, openWidth: 327, room: 0, ready: true, added: part == .sayAdded, names: [], open: .constant(false)) { _ in }.position(x: 187.5, y: 744)
        case .deckCard: CardFace(title: "Caprice", definition: Shot.meaning, restingLight: true).frame(width: 327, height: 457.8).position(x: 187.5, y: 400)
        case .deck: DeckView().safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0)).frame(width: 375, height: 812)
        case .home: EmptyView()
        }
    }
    private func saying(_ t: Text) -> some View {
        t.font(.system(size: 40, weight: Theme.titleWeight)).tracking(Theme.wordTracking).fixedSize().offset(x: 32, y: 124)
    }
    private func typing(_ s: String, _ ink: Color) -> some View {
        Text(s).font(.system(size: 30, weight: .bold)).tracking(-0.2).foregroundStyle(ink).fixedSize().padding(.leading, 34).padding(.top, 128)
    }
    private var search: some View {
        let g = IslandGeometry.make(size: CGSize(width: 375, height: 812), insets: EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
        return ZStack(alignment: .topLeading) {
            ZStack(alignment: .top) {
                g.openShape.fill(.black)
                IslandFinish(surface: .grain, shape: g.openShape, contentTop: g.contentTop, halves: HalfLayout(geometry: g, split: 0))
                SearchView(onClose: {}, pick: .constant(nil), question: .constant(nil), parked: .constant(false), askRequest: .constant(nil))
                    .environment(\.islandGeometry, g).environment(Halves())
            }
            .frame(width: g.open.width, height: g.open.height).clipShape(g.openShape).position(x: g.open.midX, y: g.open.midY)
            IslandKey(progress: 1, park: 0, geometry: g, reduceMotion: false) {}
        }
        .frame(width: 375, height: 812).background(Theme.page)
    }
}
