import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Vocab

private final class DownHost<V: View>: _UIHostingView<V> {
    override var safeAreaInsets: UIEdgeInsets { UIEdgeInsets(top: 44, left: 0, bottom: 34, right: 0) }
}

@MainActor @Suite(.serialized) struct DownFilm {
    @Test func down() async throws {
        guard ProcessInfo.processInfo.environment["FILM_PART"] == "down" else { return }
        let out = ProcessInfo.processInfo.environment["FILM_OUT"]! + "/", context = try makeTestContext()
        for (n, a) in [("lambent", "Glowing or flickering softly over a surface."), ("limpid", "Clear, transparent or bright."), ("coda", "The last part of a piece of music."), ("ruddy", "Having a healthy red colour.")].enumerated() {
            _ = makeWord(a.0, in: context, createdAt: Date(timeIntervalSince1970: 1_760_000_000 - Double(n) * 3600), definition: a.1)
        }
        try context.save()
        let size = CGSize(width: 375, height: 812), host = DownHost(rootView: ZStack { Theme.page.ignoresSafeArea(); DeckView() }.modelContainer(context.container).environment(\.colorScheme, .dark))
        host.frame = CGRect(origin: .zero, size: size); host.layoutIfNeeded()
        let f = UIGraphicsImageRendererFormat(); f.scale = 2
        var last = CACurrentMediaTime(), log: [String] = []
        func beat() async { let now = CACurrentMediaTime(); host._renderForTest(interval: max(1.0 / 120, now - last)); last = now; try? await Task.sleep(for: .milliseconds(3)) }
        func run(_ s: Double) async { let begin = CACurrentMediaTime(); while CACurrentMediaTime() - begin < s { await beat() } }
        func shoot(_ name: String) { let i = UIGraphicsImageRenderer(size: size, format: f).image { host.layer.render(in: $0.cgContext) }; try? i.pngData()?.write(to: URL(fileURLWithPath: out + "down-" + name + ".png")); log.append("\(name): \(LabHook.places()) hint \(LabHook.hint)") }
        await run(0.6); shoot("0-rest")
        for (y, n) in [(12.0, "1-12"), (24, "2-24"), (37, "3-37")] { LabHook.down(y); await run(0.25); shoot(n) }
        LabHook.down(39); LabHook.arm(true); await run(0.06); shoot("4-arm60"); await run(0.08); shoot("5-arm140"); await run(0.5); shoot("6-armed")
        LabHook.down(49); await run(0.2); shoot("7-deep")
        LabHook.save(); await run(0.09); shoot("8-go90"); await run(0.1); shoot("9-go190"); await run(0.15); shoot("a-go340"); await run(0.8); shoot("b-open")
        try log.joined(separator: "\n").write(toFile: out + "down.txt", atomically: true, encoding: .utf8); print("FILMED down")
    }
}
