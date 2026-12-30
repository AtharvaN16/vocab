import SwiftUI
import UIKit

enum Part2: String, CaseIterable { case field, fieldTyped, cancelDone, cancelAdd, done, pick, pickAdded, meaning, banner }

/// Rune's own card. iOS puts it inside a glass panel and adds the buttons below it.
struct OurCard<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { content.frame(width: 335, alignment: .leading).background(Theme.sheet, in: RoundedRectangle(cornerRadius: 26, style: .continuous)) }
}

struct PickCard: View {
    let added: Bool
    private let rows = [("Caprice", Shot.meaning), ("Solace", "Comfort or consolation in a time of loneliness or distress."), ("Discontented", "Not satisfied; unhappy with how things are.")]
    var body: some View {
        OurCard {
            VStack(spacing: 4) {
                ForEach(rows, id: \.0) { word, text in
                    let on = added && word == "Caprice"
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(word).font(.system(size: 24, weight: Theme.titleWeight)).tracking(-0.6).foregroundStyle(.ink)
                            Text(text).font(.system(size: 16, weight: .medium)).tracking(-0.2).foregroundStyle(.ink3).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: on ? "checkmark" : "plus").font(.system(size: 17, weight: Theme.glyphWeight)).foregroundStyle(on ? Color.ink : Theme.page)
                            .frame(width: 44, height: 44).background(on ? Theme.cardControl : Color.ink, in: Circle())
                    }
                    .padding(.vertical, 9)
                }
            }
            .padding(.leading, 20).padding(.trailing, 14).padding(.vertical, 8)
        }
    }
}

struct MeaningCard: View {
    var body: some View {
        OurCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Caprice").font(.system(size: Theme.detailWordSize, weight: Theme.titleWeight)).tracking(Theme.wordTracking).foregroundStyle(.ink)
                Text(Shot.meaning).font(.system(size: 22, weight: .semibold)).tracking(Theme.definitionTracking).foregroundStyle(.inkBody).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 22)
        }
    }
}

/// Apple's parts, measured from Apple's WWDC25 session 281 and from simulator recordings of iOS 26. Light, as in those pictures.
struct AppleKeys: View {
    let first: String?, last: String
    var body: some View {
        HStack(spacing: 12) {
            if let first { Text(first).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 46).background(Color(red: 0.47, green: 0.47, blue: 0.5).opacity(0.2), in: Capsule()) }
            Text(last).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46).background(Color(red: 0, green: 0.478, blue: 1), in: Capsule())
        }
        .font(.system(size: 17, weight: .medium)).frame(width: 335)
    }
}

struct AppleField: View {
    let text: String?
    var body: some View {
        HStack {
            Text(text ?? "Word").foregroundStyle(text == nil ? Color(white: 0.72) : .black)
            Spacer()
            if text != nil { Image(systemName: "xmark.circle.fill").foregroundStyle(Color(white: 0.6)) }
        }
        .font(.system(size: 17)).padding(.leading, 18).padding(.trailing, 14).frame(width: 335, height: 46).background(.white, in: Capsule())
    }
}

struct AppleBanner: View {
    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            Image(uiImage: Shot.icon).resizable().frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 9.5, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                HStack { Text("Caprice is saved").fontWeight(.semibold); Spacer(); Text("now").font(.system(size: 13)).foregroundStyle(Color(white: 0.45)) }
                Text(Shot.meaning).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .font(.system(size: 15)).foregroundStyle(.black)
        }
        .padding(.horizontal, 14).padding(.vertical, 13).frame(width: 359)
    }
}

struct Part2View: View {
    let part: Part2
    var body: some View { ZStack(alignment: .topLeading) { Color.clear; content }.frame(width: 375, height: 812).environment(\.colorScheme, .dark) }
    @ViewBuilder private var content: some View {
        switch part {
        case .banner: AppleBanner().offset(x: 8, y: 48)
        default: inner.offset(x: 20, y: 60)
        }
    }
    @ViewBuilder private var inner: some View {
        switch part {
        case .field: AppleField(text: nil)
        case .fieldTyped: AppleField(text: Shot.word)
        case .cancelDone: AppleKeys(first: "Cancel", last: "Done")
        case .cancelAdd: AppleKeys(first: "Cancel", last: "Add")
        case .done: AppleKeys(first: nil, last: "Done")
        case .pick: PickCard(added: false)
        case .pickAdded: PickCard(added: true)
        default: MeaningCard()
        }
    }
}
