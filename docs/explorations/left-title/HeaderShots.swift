import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct HeaderShots {
    @Test func headers() throws {
        let out = ProcessInfo.processInfo.environment["SHOT_OUT"]! + "/"
        let c = try VocabStore.inMemory()
        for (i, (text, line)) in [("laconic", "Using very few words."), ("halcyon", "Calm and peaceful."), ("sanguine", "Cheerfully hopeful, even when things look bad.")].enumerated() {
            let w = Word(text: text, senses: [Sense(partOfSpeech: "Adjective", definition: line, examples: [])])
            w.createdAt = Date(timeIntervalSinceNow: Double(i) * 3600 - 90000)
            c.mainContext.insert(w)
        }
        try c.mainContext.save()
        for kind in ProcessInfo.processInfo.environment["KINDS"]!.split(separator: ",").map(String.init) {
            for (n, (name, count)) in [("All words", 128), ("Rhetoric and style", 34), ("Words from Middlemarch", 61)].enumerated() {
                LabHeader.kind = kind; LabHeader.name = name; LabHeader.count = count
                let r = ImageRenderer(content: ZStack {
                    Theme.page
                    DeckView().safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
                }.frame(width: 375, height: 812).clipped().modelContainer(c).environment(\.colorScheme, .dark))
                r.scale = 2
                for _ in 0..<14 { _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.025)) }
                try #require(r.uiImage?.pngData()).write(to: URL(fileURLWithPath: out + "\(kind)-\(n).png"))
            }
        }
    }
}
