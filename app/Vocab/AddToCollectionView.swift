import SwiftUI
import SwiftData

struct AddToCollectionView: View {
    let word: Word
    var locked = false

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    private enum Step { case pick, edit }
    @State private var step = Step.pick
    @State private var toggles = 0
    @Environment(CollectDrop.self) private var drop: CollectDrop?
    @Environment(SheetFollow.self) private var follow: SheetFollow?

    var body: some View {
        ZStack(alignment: .top) {
            switch step {
            case .pick where locked:
                LessonCollectPick()
            case .pick:
                VStack(spacing: 0) {
                    grid.frame(maxHeight: .infinity, alignment: .top)
                    doneBar
                        .animation(.spring(duration: 0.3, bounce: 0), value: isSaved)
                }
                .transition(.blurFade)
            case .edit:
                CollectionEditor(word: word) { step = .pick }
                    .transition(.blurFade)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(.spring(duration: 0.3, bounce: 0), value: step)
        .sensoryFeedback(.selection, trigger: toggles)
        .task {
            WordCollection.ensureDefaults(in: context)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-autoToggle") {
                try? await Task.sleep(for: .seconds(1.5))
                for _ in 0..<8 {
                    guard let c = collections.first else { break }
                    HitchMonitor.shared.mark()
                    let t0 = CACurrentMediaTime()
                    toggle(c)
                    print(String(format: "TOGGLE sync=%.2fms", (CACurrentMediaTime() - t0) * 1000))
                    try? await Task.sleep(for: .milliseconds(700))
                }
            }
            #endif
        }
    }

    private var header: some View {
        SheetKeyHeader(title: "Save to", forming: ("Drag here to save", "Drop on a collection", follow)) {
            HStack {
                SheetCloseKey { dismiss() }
                Spacer()
                Button { step = .edit } label: {
                    CircleKey {
                        FilledIcon(glyph: EditIcon(), lineWidth: 2)
                            .frame(width: 18, height: 18)
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Edit collections")
            }
            .modifier(SheetFormingHidden(follow: follow))
        }
    }

    private var grid: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(Array(collections.enumerated()), id: \.element.persistentModelID) { index, c in
                    let selected = contains(c)
                    Button { toggle(c) } label: {
                        CollectionRow(name: c.name, count: c.words.count, favorite: c.isFavorites, color: c.color) {
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(selected ? AnyShapeStyle(Color.ink) : AnyShapeStyle(Color.ink4))
                                .contentTransition(.identity)
                        }
                        .background(lit(c) ? Theme.highlight : Theme.row, in: Self.rowShape)
                        .transaction { $0.animation = nil }
                    }
                    .buttonStyle(PressStyle(pressedScale: CardSlide.rowHeld))
                    .modifier(RowTaken(drop: drop, id: c.persistentModelID))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [drop, id = c.persistentModelID] in
                        drop?.frames[id] = $0
                    }
                    .onDisappear { [drop, id = c.persistentModelID] in drop?.frames[id] = nil }
                    .modifier(SheetFormingRow(follow: follow, index: index))
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { [follow, count = collections.count] in
                if count > 0 { follow?.fit(rows: count, step: ($0 + 8) / CGFloat(count)) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .modifier(RollingRows(follow: follow))
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [drop] in drop?.viewport = $0 }
        .onDisappear { drop?.frames = [:]; drop?.viewport = .zero }
        .sheetEdgeFade { header }
    }

    static let rowShape = CollectionEditor.rowShape

    @ViewBuilder private var doneBar: some View {
        if isSaved, follow?.forming != true {
            Button { dismiss() } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .contentShape(Capsule())
            }
            .buttonStyle(RaisedButtonStyle(shape: Capsule()))
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .transition(.blurFade)
        }
    }

    private func lit(_ c: WordCollection) -> Bool {
        drop?.hover == c.persistentModelID || drop?.taken == c.persistentModelID
    }

    private func contains(_ c: WordCollection) -> Bool {
        word.collections.contains { $0.persistentModelID == c.persistentModelID }
    }

    private func toggle(_ c: WordCollection) {
        guard !locked else { return }
        if contains(c) { word.collections.removeAll { $0.persistentModelID == c.persistentModelID } }
        else { word.collections.append(c) }
        toggles += 1
    }

    private var isSaved: Bool { collections.contains(where: contains) }
}

private struct CollectionRow<Trailing: View>: View {
    let name: String
    let count: Int
    var favorite = false
    let color: CollectionColor
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if favorite {
                    CardHeart(size: 24, arriving: false, pink: true)
                } else {
                    CollectionMark(color: color)
                }
            }
            .frame(width: 24)
            CountedName(name: name, count: count)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 60)
        .padding(.vertical, typeSize.isAccessibilitySize ? 10 : 0)
        .contentShape(Rectangle())
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

private struct LessonCollectPick: View {
    @Environment(\.sheetDismiss) private var dismiss
    @Environment(SheetFollow.self) private var follow: SheetFollow?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "lessonCollect"
    @State private var selected = false
    @State private var rowDown = false
    @State private var doneDown = false
    @State private var tick = 0
    @State private var markFrame: CGRect = .zero
    @State private var doneFrame: CGRect = .zero
    @State private var finger = FingerPose(point: .zero, opacity: 0, scale: 1.15, down: 0)

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                row
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
            .scrollDisabled(true)
            .scrollIndicators(.hidden)
            .sheetEdgeFade {
                SheetKeyHeader(title: "Save to") {
                    HStack {
                        SheetCloseKey { dismiss() }
                        Spacer()
                    }
                    .modifier(SheetFormingHidden(follow: follow))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            if selected { done.transition(.blurFade) }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: selected)
        .coordinateSpace(.named(Self.space))
        .overlay(alignment: .topLeading) {
            FingerDot(down: finger.down)
                .scaleEffect(finger.scale)
                .opacity(finger.opacity)
                .position(finger.point)
                .accessibilityHidden(true)
        }
        .allowsHitTesting(false)
        .preference(key: SheetLockedKey.self, value: true)
        .sensoryFeedback(.selection, trigger: tick)
        .task { await play() }
    }

    private var row: some View {
        CollectionRow(name: DeckScope.lessons.title, count: LessonPlan.order.count, color: .sky) {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(selected ? AnyShapeStyle(Color.ink) : AnyShapeStyle(Color.ink4))
                .contentTransition(.identity)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { markFrame = $0 }
        }
        .background(Theme.row, in: AddToCollectionView.rowShape)
        .scaleEffect(rowDown ? 0.97 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var done: some View {
        Text("Done")
            .font(.headline)
            .foregroundStyle(.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background { RaisedFace(shape: Capsule(), down: doneDown) }
            .scaleEffect(doneDown ? 0.97 : 1)
            .offset(y: doneDown ? 1 : 0)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { doneFrame = $0 }
    }

    private func play() async {
        try? await Task.sleep(for: .seconds(LessonFingerScript.lead))
        let mark = CGPoint(x: markFrame.midX, y: markFrame.midY)
        finger.point = mark
        withAnimation(.strongEaseOut(0.25)) { finger.opacity = 1; finger.scale = 1 }
        guard await pause(0.25) else { return }
        withAnimation(.spring(duration: 0.12, bounce: 0)) { finger.down = 1; finger.scale = 0.9; rowDown = true }
        selected = true
        tick += 1
        guard await pause(0.15) else { return }
        withAnimation(.spring(duration: 0.2, bounce: 0)) { finger.down = 0; finger.scale = 1; rowDown = false }
        guard await pause(0.5) else { return }
        let target = CGPoint(x: doneFrame.midX, y: doneFrame.midY)
        if reduceMotion {
            withAnimation(.strongEaseOut(0.2)) { finger.opacity = 0 }
            guard await pause(0.2) else { return }
            finger.point = target
            withAnimation(.strongEaseOut(0.2)) { finger.opacity = 1 }
            guard await pause(0.25) else { return }
        } else {
            withAnimation(.strongEaseInOut(0.65)) { finger.point = target }
            guard await pause(0.65) else { return }
        }
        withAnimation(.spring(duration: 0.12, bounce: 0)) { finger.down = 1; finger.scale = 0.9; doneDown = true }
        guard await pause(0.15) else { return }
        withAnimation(.spring(duration: 0.2, bounce: 0)) { doneDown = false }
        withAnimation(.strongEaseOut(0.25)) { finger.down = 0; finger.opacity = 0; finger.scale = 1.1 }
        guard await pause(0.25) else { return }
        dismiss()
    }

    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }
}
