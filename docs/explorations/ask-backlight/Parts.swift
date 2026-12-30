import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct Parts {
    let out = (ProcessInfo.processInfo.environment["PARTS_OUT"] ?? NSTemporaryDirectory()) + "/"

    func save(_ name: String, _ view: some View) throws {
        let r = ImageRenderer(content: view.environment(\.colorScheme, .dark).environment(\.cardTitleHint, 327 - 64))
        r.scale = 3
        try #require(r.uiImage?.pngData()).write(to: URL(fileURLWithPath: out + name + ".png"))
    }

    @Test func all() throws {
        try save("surface", CardSurface().frame(width: 327, height: 458).clipShape(Theme.cardShape))
        try save("words", CardFace(title: "lambent", definition: "Glowing or flickering softly over a surface.", surface: false).frame(width: 327, height: 458))
        for (i, p) in ["How would I use it in conversation?", "How is it different from its closest synonyms?", "Give me three sentences that use it well.", "Quiz me on it."].enumerated() {
            try save("ask-\(i)", Text(p).font(.system(size: 20, weight: .medium)).foregroundStyle(.ink3).multilineTextAlignment(.center).frame(width: 287))
        }
        try save("peek", Text("Lambent").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(white: 0.9)).frame(width: 279, height: 24))
        try save("composer", VStack(alignment: .leading, spacing: 14) {
            Text("Ask anything…").font(.system(size: AskView.fieldSizes[0], weight: .semibold)).foregroundStyle(.ink4)
                .padding(.horizontal, 8).padding(.top, 6).frame(maxWidth: .infinity)
            HStack {
                ForEach(["mic.fill", "arrow.up"], id: \.self) { s in
                    if s == "arrow.up" { Spacer(minLength: 0) }
                    Image(systemName: s).font(.system(size: 20, weight: s == "arrow.up" ? .bold : .semibold)).foregroundStyle(Color.ink)
                        .frame(width: 48, height: 48).background(Theme.control, in: Circle())
                }
            }
        }.padding(.top, 14).padding([.horizontal, .bottom], 12).padding(.vertical, 8).padding(.horizontal, 16).frame(width: 375))
    }
}
