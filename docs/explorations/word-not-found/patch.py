import pathlib, re, sys
D = pathlib.Path(sys.argv[1])
p = D / 'WordSheet.swift'; s = p.read_text()
a = s.index('struct SearchWordStage: View'); head, s = s[:a], s[a:]
def sub(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)
for name in ['settled', 'open', 'risen', 'landed', 'paper', 'split']:
    sub(f'@State private var {name} = false', f'@State private var {name} = true')
for name in ['meaningIn', 'footIn']:
    sub(f'@State private var {name} = 0.0', f'@State private var {name} = 1.0')
sub('@State private var message: String?', '@State private var message: String? = Mock.message')
sub('@State private var choices: [Sense] = []', '@State private var choices: [Sense] = Mock.found')
sub('@State private var senses: [Sense] = []', '@State private var senses: [Sense] = Mock.found')
sub('StandInFog()', 'Color.clear')
sub('.overlay(alignment: .bottom) { foot }', '.overlay(alignment: .bottom) { foot }\n        .overlay(alignment: .topLeading) { MockFind() }')
sub('if let searched {\n                Text("from \\(searched)")', 'if !Mock.found.isEmpty {\n                Text("closest to triade")')
p.write_text(head + s)
(D / 'Mock.swift').write_text('''
import SwiftUI

enum Look: String, CaseIterable { case foot, under, sentence }
enum Step: String, CaseIterable { case missing, finding, found, nothing, offline }

@MainActor enum Mock {
    static var look = Look.foot
    static var step = Step.missing
    static var today = false
    static var message: String? {
        if today { return "Not in Wiktionary, so it can’t be added yet." }
        if look == .sentence, step != .found, step != .nothing { return nil }
        return switch step {
        case .missing, .finding: "Word not found"
        case .found: nil
        case .nothing: "No close match found"
        case .offline: "No connection"
        }
    }
    static var found: [Sense] {
        guard step == .found, !today else { return [] }
        return [Sense(partOfSpeech: "Noun", definition: "A long, angry or violent speech.", examples: []),
                Sense(partOfSpeech: "Noun", definition: "A section of verse concerning a single theme.", examples: [])]
    }
}

struct MockFind: View {
    private static let scale = 0.72
    private static let key = Theme.grey(0.30)

    var body: some View {
        if Mock.today || Mock.step == .found || Mock.step == .nothing {
            EmptyView()
        } else if Mock.look == .sentence {
            sentence
                .font(.system(size: Theme.cardDefinitionSize, weight: .semibold))
                .tracking(Theme.definitionTracking)
                .textRenderer(MockDashes())
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 105)
                .padding(.horizontal, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            let wide = Mock.look == .foot
            HStack(spacing: 8 / Self.scale) {
                if Mock.step != .offline { AISparkle(size: (wide ? 20 : 15) / Self.scale) }
                Text(Mock.step == .offline ? "Try again" : Mock.step == .finding ? "Finding…" : "Find")
                    .foregroundStyle(Mock.step == .finding ? AnyShapeStyle(AIPacing.shimmer(since: 0.5, base: Theme.aiShimmer, peak: Theme.aiShimmerPeak)) : AnyShapeStyle(Color.ink))
            }
            .font(.system(size: 17 / Self.scale, weight: .semibold))
            .padding(.horizontal, 18 / Self.scale)
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(height: 44 / Self.scale)
            .background(Self.key, in: Capsule())
            .padding(wide ? 14 / Self.scale : 0)
            .padding(.leading, wide ? 0 : 32)
            .padding(.top, wide ? 0 : 166)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: wide ? .bottom : .topLeading)
        }
    }

    private var sentence: Text {
        switch Mock.step {
        case .finding:
            Text("Finding the closest word…").foregroundStyle(AIPacing.shimmer(since: 0.5, base: Theme.aiShimmer, peak: Theme.aiShimmerPeak))
        case .offline: Text("\\(plain("No connection. "))\\(link("Try again"))")
        default: Text("\\(plain("Word not found. "))\\(link("Find"))\\(plain(" the closest."))")
        }
    }
    private func plain(_ s: String) -> Text { Text(verbatim: s).foregroundStyle(.inkBody) }
    private func link(_ s: String) -> Text { Text(verbatim: s).foregroundStyle(.ink).customAttribute(DashedRun()) }
}

struct MockDashes: TextRenderer {
    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        for line in layout {
            for run in line {
                ctx.draw(run)
                guard run[DashedRun.self] != nil else { continue }
                let b = run.typographicBounds, y = b.origin.y + 6
                var dash = Path()
                dash.move(to: CGPoint(x: b.rect.minX, y: y))
                dash.addLine(to: CGPoint(x: b.rect.maxX, y: y))
                ctx.stroke(dash, with: .color(.ink4), style: StrokeStyle(lineWidth: 2, dash: [5.5, 4]))
            }
        }
    }
}
''')
