import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Vocab

private final class Host<V: View>: _UIHostingView<V> {
    override var safeAreaInsets: UIEdgeInsets { UIEdgeInsets(top: 44, left: 0, bottom: 34, right: 0) }
}

@MainActor @Suite(.serialized) struct QuizFilm {
    @Test func film() async throws {
        let out = ProcessInfo.processInfo.environment["FILM_OUT"]! + "/"
        let context = try makeTestContext()
        let all: [(String, String, String, [String])] = [
            ("limpid", "Clear, transparent or bright.", "Unlike the murky pond behind the village, the lake was ____ and inviting to swimmers.", ["perspicacious", "candid", "limpid", "morose"]),
            ("ubiquitous", "Seeming to be everywhere at once.", "Phones are now so ____ that a quiet café feels strange.", ["indolent", "ubiquitous", "limpid", "morose"]),
            ("coda", "The last part of a piece of music.", "The long symphony ends with a quiet ____ for the strings.", ["coda", "candid", "limpid", "morose"])]
        for (n, a) in all.enumerated() {
            let w = makeWord(a.0, in: context, createdAt: Date(timeIntervalSince1970: 1_760_000_000 - Double(n) * 3600), definition: a.1)
            w.store(QuizQuestion(sentence: a.2, answer: a.0, options: a.3))
        }
        try context.save()
        let size = CGSize(width: 375, height: 812)
        let host = Host(rootView: ZStack { Color.black; DeckView() }.modelContainer(context.container).environment(\.colorScheme, .dark))
        host.frame = CGRect(origin: .zero, size: size); host.layoutIfNeeded()
        func settle(_ s: Double) async { let end = CACurrentMediaTime() + s; while CACurrentMediaTime() < end { host._renderForTest(interval: 1.0 / 60); try? await Task.sleep(for: .milliseconds(8)) } }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        func shot(_ name: String) { let i = UIGraphicsImageRenderer(size: size, format: f).image { host.layer.render(in: $0.cgContext) }; try? i.pngData()?.write(to: URL(fileURLWithPath: out + name + ".png")) }
        func roll(_ name: String, _ frames: Int) async { for n in 0..<frames { host._renderForTest(interval: 1.0 / 60); shot(name + String(format: "-%02d", n)); if n % 4 == 0 { await Task.yield() } } }
        let part = ProcessInfo.processInfo.environment["FILM_PART"] ?? "a"
        func still(_ frames: Int, _ seconds: Double = 0.35) async { for _ in 0..<frames { host._renderForTest(interval: 1.0 / 60) }; try? await Task.sleep(for: .seconds(seconds)); for _ in 0..<4 { host._renderForTest(interval: 1.0 / 60) } }
        if part == "d" {
            await still(4, 0.6); f.scale = 2; shot("deck@2"); f.scale = 1
            let begin = CACurrentMediaTime(); LabHook.open()
            for n in 0..<26 where CACurrentMediaTime() - begin < 45 { host._renderForTest(interval: 1.0 / 60); shot(String(format: "open-%02d", n)) }
            print("FILMED"); return
        }
        if part == "e" {
            await still(4); LabHook.start(); await still(30, 0.5)
            LabHook.answer(false); await still(24); LabHook.next(); await still(30)
            LabHook.answer(true); await still(24); LabHook.next(); await still(30)
            LabHook.answer(true); await still(24); f.scale = 2; shot("answered@2"); LabHook.next(); await still(60, 0.6); shot("results@2")
            print("FILMED"); return
        }
        await still(4); LabHook.start(); await still(30, 0.5); shot(part + "-q1")
        if part == "a" {
            LabHook.answer(false); await roll("wrong", 24); shot("q1-done")
            LabHook.next(); await roll("next", 24); shot("q2")
        } else {
            LabHook.answer(true); await still(24); LabHook.next(); await still(30)
            LabHook.answer(true); await still(24); LabHook.next(); await still(30)
            LabHook.answer(true); if part == "b" { await roll("right", 24) } else { await still(24) }
            LabHook.next()
            if part == "b" { await roll("done", 44); shot("results") } else {
                await still(50, 0.6)
                let begin = CACurrentMediaTime(); LabHook.stop()
                for n in 0..<26 where CACurrentMediaTime() - begin < 45 { host._renderForTest(interval: 1.0 / 60); shot(String(format: "close-%02d", n)) }
            }
        }
        print("FILMED")
    }
}
