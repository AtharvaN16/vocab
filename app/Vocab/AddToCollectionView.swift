import SwiftUI
import SwiftData

struct AddToCollectionView: View {
    let word: Word

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    private enum Step { case pick, edit }
    @State private var step = Step.pick
    @State private var toggles = 0
    @Environment(CollectDrop.self) private var drop: CollectDrop?

    var body: some View {
        ZStack(alignment: .top) {
            switch step {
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
        .onChange(of: drop?.drops) {
            guard step == .pick, let id = drop?.dropped,
                  let c = collections.first(where: { $0.persistentModelID == id }) else { return }
            toggle(c)
        }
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
        SheetHeader(title: "Save to") {
            SheetIconButton(systemImage: "pencil", label: "Edit collections") { step = .edit }
        }
    }

    private var grid: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(collections) { c in
                    let selected = contains(c)
                    Button { toggle(c) } label: {
                        CollectionRow(collection: c) {
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(selected ? AnyShapeStyle(Color.ink) : AnyShapeStyle(Color.ink4))
                                .contentTransition(.identity)
                        }
                        .background(Theme.row, in: Self.rowShape)
                        .transaction { $0.animation = nil }
                    }
                    .buttonStyle(PressStyle(held: drop?.hover == c.persistentModelID, pressedScale: 0.97))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [drop, id = c.persistentModelID] in
                        drop?.frames[id] = $0
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [drop] in drop?.viewport = $0 }
        .onDisappear { drop?.frames = [:]; drop?.viewport = .zero }
        .sheetEdgeFade { header }
    }

    static let rowShape = CollectionEditor.rowShape

    @ViewBuilder private var doneBar: some View {
        if isSaved {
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

    private func contains(_ c: WordCollection) -> Bool {
        word.collections.contains { $0.persistentModelID == c.persistentModelID }
    }

    private func toggle(_ c: WordCollection) {
        if contains(c) { word.collections.removeAll { $0.persistentModelID == c.persistentModelID } }
        else { word.collections.append(c) }
        toggles += 1
    }

    private var isSaved: Bool { collections.contains(where: contains) }
}

private struct CollectionRow<Trailing: View>: View {
    let collection: WordCollection
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if collection.isFavorites {
                    CardHeart(size: 24, arriving: false, pink: true)
                } else {
                    CollectionMark(color: collection.color)
                }
            }
            .frame(width: 24)
            CountedName(name: collection.name, count: collection.words.count)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 60)
        .padding(.vertical, typeSize.isAccessibilitySize ? 10 : 0)
        .contentShape(Rectangle())
    }
}
