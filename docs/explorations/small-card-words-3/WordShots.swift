import SwiftUI
import SwiftData
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct WordShots {
    @Test(arguments: ["now", "round", "roundink", "rect", "rectlow", "tile"]) func ways(_ way: String) throws {
        WordsLab.way = way
        for (name, make) in [("sanguine", PageShots.sanguine), ("heavy", PageShots.heavy)] {
            try PageShots.page(make) { track, r, shot in
                print("REACH", way, name, Int(track.reach), track.texts.sorted { $0.key < $1.key }.map { Int($0.value) })
                try shot("w-\(way)-\(name)-top")
                track.scroll.jump(to: min(track.reach, 118)); try shot("w-\(way)-\(name)-mid")
                track.scroll.jump(to: track.reach); try shot("w-\(way)-\(name)-end")
            }
        }
        WordsLab.way = ""
    }
}
