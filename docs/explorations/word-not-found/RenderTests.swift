import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    static let out = ProcessInfo.processInfo.environment["SHOT_OUT"]! + "/"

    static func shoot(_ name: String) throws {
        let container = try VocabStore.inMemory()
        container.mainContext.insert(WordCollection(name: "Literary"))
        try container.mainContext.save()
        let word = Mock.step == .found && !Mock.today ? "tirade" : "triade"
        let renderer = ImageRenderer(content: SearchWordStage(pick: SearchPick(text: word), onAsk: { _ in }, onDone: {})
            .safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
            .frame(width: 375, height: 812).modelContainer(container).environment(\.colorScheme, .dark))
        renderer.scale = 3
        try renderer.uiImage?.pngData()?.write(to: URL(fileURLWithPath: out + name + ".png"))
    }

    @Test func looks() throws {
        Mock.today = true
        try Self.shoot("check-today")
        Mock.today = false
        for look in Look.allCases {
            for step in Step.allCases {
                Mock.look = look
                Mock.step = step
                try Self.shoot("\(look.rawValue)-\(step.rawValue)")
            }
        }
    }
}
