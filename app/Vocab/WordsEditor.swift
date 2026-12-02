import SwiftUI
import SwiftData

/// Edits the words of All words, Favorites or a collection, opened from the deck's pencil.
///
/// A row per word: drag its grip to reorder (the sort becomes Custom order), tap it to
/// select. The header's round button picks the sort; while words are selected it makes
/// way for Select all. Selected words are acted on at the bottom, over the list's fade:
/// Remove takes them out of the collection at once (they stay in the library), Delete
/// takes them out of the app after a confirmation. All words has only Delete.
struct WordsEditor: View {
    let scope: DeckScope
    /// Words deleted from the app, so the deck can let go of anything it held on to.
    var onDeleted: (Set<PersistentIdentifier>) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Query(sort: \Word.createdAt, order: .reverse) private var allWords: [Word]

    /// The list as shown. It never changes mid-drag: the lifted row follows the finger by
    /// offset and the others shift a slot by offset; the array reorders on release.
    @State private var rows: [Word] = []
    /// `rows` has been filled. Until then (the sheet's first frame) the list draws the
    /// scope's words directly, so the sheet rises already laid out, never empty.
    @State private var synced = false
    @State private var selection: Set<PersistentIdentifier> = []
    @State private var dragging: PersistentIdentifier?
    @State private var dragStart = 0
    /// The slot the lifted row would drop into.
    @State private var dragTarget = 0
    @State private var dragY: CGFloat = 0
    /// Words waiting on the delete confirmation.
    @State private var pendingDelete: [Word] = []
    /// Bumps on each Remove, for the haptic.
    @State private var removals = 0
    /// Bumps when a held row lifts, for the haptic.
    @State private var lifts = 0

    /// Every change in the sheet (selection, sort, the header's second line, the actions)
    /// rides one transaction on this curve, so nothing runs on its own timing.
    private static let change = Animation.smooth(duration: 0.3)
    private static let rowHeight: CGFloat = 60
    private static let rowGap: CGFloat = 8
    private static var rowPitch: CGFloat { rowHeight + rowGap }
    /// The fade the list runs into above the actions. Steep, and fully clear over the
    /// bottom 60 pt, so "Tap to select" and the pills never sit on a row.
    private static let bottomFade: CGFloat = 140
    private static let bottomFadeStops: [Gradient.Stop] = [
        .init(color: .black, location: 0),
        .init(color: .black.opacity(0.45), location: 0.3),
        .init(color: .clear, location: 0.58),
        .init(color: .clear, location: 1),
    ]

    private var shown: [Word] { synced ? rows : scope.words(from: allWords) }

    private var isCollection: Bool {
        if case .collection = scope { return true }
        return false
    }

    var body: some View {
        list
            .overlay(alignment: .bottom) { actions }
            .overlay {
                if shown.isEmpty {
                    Text("No words in \(scope.title)")
                        .font(.headline)
                        .foregroundStyle(.ink3)
                        .transition(.blurFade)
                }
            }
            .onChange(of: scope.words(from: allWords).map(\.persistentModelID), initial: true) { sync() }
            .sensoryFeedback(.selection, trigger: selection)
            .sensoryFeedback(.selection, trigger: dragTarget) { _, _ in dragging != nil }
            .sensoryFeedback(.impact(weight: .light), trigger: removals)
            .sensoryFeedback(.impact(weight: .light), trigger: lifts)
            .sheetConfirm(isPresented: Binding(get: { !pendingDelete.isEmpty },
                                               set: { if !$0 { pendingDelete = [] } }),
                          title: deleteTitle,
                          message: pendingDelete.count == 1
                            ? "It's removed from every collection, with its study history."
                            : "They're removed from every collection, with their study history.",
                          confirm: "Delete") { delete(pendingDelete) }
    }

    // MARK: Header

    private var header: some View {
        SheetHeader(title: "Edit") {
            ZStack {
                if selection.isEmpty {
                    sortMenu.transition(.blurFade)
                } else {
                    SheetTrailingButton(title: allSelected ? "Deselect all" : "Select all") {
                        withAnimation(Self.change) {
                            selection = allSelected ? [] : Set(rows.map(\.persistentModelID))
                        }
                    }
                    .transition(.blurFade)
                }
            }
        }
    }

    private var allSelected: Bool { !rows.isEmpty && selection.count == rows.count }

    /// The four sorts in a menu, the current one ticked.
    private var sortMenu: some View {
        Menu {
            Picker("Sort", selection: Binding(get: { scope.sort }, set: { pick($0) })) {
                ForEach(WordSort.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.ink)
                .sheetCircle()
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Sort")
        .accessibilityValue(scope.sort.title)
    }

    private func pick(_ sort: WordSort) {
        withAnimation(Self.change) {
            scope.setSort(sort)
            rows = scope.words(from: allWords)
        }
    }

    // MARK: List

    private var list: some View {
        ScrollView {
            VStack(spacing: Self.rowGap) {
                ForEach(Array(shown.enumerated()), id: \.element.persistentModelID) { i, word in
                    let lifted = dragging == word.persistentModelID
                    row(word)
                        .offset(y: lifted ? dragY : shift(for: i))
                        .scaleEffect(lifted ? 1.02 : 1)
                        .shadow(color: .black.opacity(lifted ? 0.15 : 0), radius: 12, y: 4)
                        .zIndex(lifted ? 1 : 0)
                        .transition(.blurFade)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDisabled(dragging != nil)
        // The last rows can scroll up clear of the actions.
        .contentMargins(.bottom, Self.bottomFade, for: .scrollContent)
        // Bottom only. It ignores the safe area so the rows still run up under the header,
        // where `sheetEdgeFade` veils them like every other sheet.
        .mask {
            VStack(spacing: 0) {
                Rectangle()
                LinearGradient(stops: Self.bottomFadeStops, startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.bottomFade)
            }
            .ignoresSafeArea()
        }
        .sheetEdgeFade { header }
    }

    private func row(_ word: Word) -> some View {
        let on = selection.contains(word.persistentModelID)
        return HStack(spacing: 12) {
            grip(for: word)
            Text(word.text)
                .font(.headline)
                .foregroundStyle(.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.ink)
                .opacity(on ? 1 : 0)
                .blur(radius: on ? 0 : 2)
                .frame(width: 44, height: 44)
        }
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .frame(height: Self.rowHeight)
        .background(on ? Theme.highlight : Theme.row, in: CollectionEditor.rowShape)
        .contentShape(CollectionEditor.rowShape)
        .onTapGesture { toggle(word) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(word.text)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(named: "Move up") { move(word, by: -1) }
        .accessibilityAction(named: "Move down") { move(word, by: 1) }
    }

    private func toggle(_ word: Word) {
        let id = word.persistentModelID
        withAnimation(Self.change) {
            if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
        }
    }

    // MARK: Actions

    /// "Tap to select" until something is; then, in the middle, Remove from collection
    /// (ink) with a round, solid red trash beside it for deleting from the app.
    private var actions: some View {
        ZStack {
            if selection.isEmpty {
                if !shown.isEmpty {
                    Text("Tap to select")
                        .font(.subheadline)
                        .foregroundStyle(.ink3)
                        .transition(.blurFade)
                }
            } else {
                HStack(spacing: 10) {
                    if isCollection {
                        // Ink: black in light mode, white in dark, so it's the one that stands out.
                        Button(action: remove) {
                            Text("Remove from collection")
                                .font(.headline)
                                .foregroundStyle(Theme.page)
                                .padding(.horizontal, 22)
                                .frame(height: 52)
                                .background(Color.ink, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressStyle(pressedScale: 0.97))
                        .accessibilityLabel("Remove \(countLabel) from \(scope.title)")
                        // Deleting from the app is the quieter, round trash beside it.
                        Button { pendingDelete = selectedWords } label: {
                            trash
                                .frame(width: 52, height: 52)
                                .background(Self.deleteFill, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Delete \(countLabel) from the app")
                    } else {
                        // All words has nothing to remove from: Delete is the one action.
                        Button { pendingDelete = selectedWords } label: {
                            HStack(spacing: 8) {
                                trash
                                Text("Delete").font(.headline)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .frame(height: 52)
                            .background(Self.deleteFill, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PressStyle(pressedScale: 0.97))
                        .accessibilityLabel("Delete \(countLabel) from the app")
                    }
                }
                .transition(.blurFade)
            }
        }
        .frame(height: 52)
        .padding(.bottom, 8)
    }

    private var trash: some View {
        TrashIcon()
            .stroke(style: TrashIcon.style(1.8))
            .frame(width: 18, height: 18)
            .foregroundStyle(.white)
    }

    /// Solid red, white glyph: as easy to spot as the ink Remove beside it.
    private static let deleteFill = Color(uiColor: .systemRed)

    private var selectedWords: [Word] { rows.filter { selection.contains($0.persistentModelID) } }

    private var countLabel: String { selection.count == 1 ? "1 word" : "\(selection.count) words" }

    private var deleteTitle: String {
        pendingDelete.count == 1 ? "Delete \u{201C}\(pendingDelete[0].text)\u{201D}?"
                                 : "Delete \(pendingDelete.count) words?"
    }

    /// Out of this collection at once; the words stay in the library.
    private func remove() {
        guard case .collection(let c) = scope else { return }
        let ids = selection
        let id = c.persistentModelID
        withAnimation(Self.change) {
            for word in selectedWords {
                word.collections.removeAll { $0.persistentModelID == id }
            }
            rows.removeAll { ids.contains($0.persistentModelID) }
            selection = []
        }
        try? context.save()
        removals += 1
    }

    private func delete(_ words: [Word]) {
        let ids = Set(words.map(\.persistentModelID))
        withAnimation(Self.change) {
            rows.removeAll { ids.contains($0.persistentModelID) }
            selection.subtract(ids)
            for word in words { context.delete(word) }
        }
        try? context.save()
        onDeleted(ids)
    }

    // MARK: Reorder

    /// Six-dot grip. Holding it lifts the row; dragging moves it and the others slide aside.
    private func grip(for word: Word) -> some View {
        // Dull, so the grip sits back behind the row's name.
        GripDots()
            .foregroundStyle(.ink4)
            .frame(width: 24, height: Self.rowHeight)
            .contentShape(Rectangle())
            .highPriorityGesture(
                HoldToDrag.gesture(onLift: { lift(word) }, onChanged: { value in
                        lift(word)
                        // 1:1 with the finger, never animated.
                        var t = Transaction()
                        t.disablesAnimations = true
                        withTransaction(t) { dragY = value.translation.height }
                        let slot = dragStart + Int((dragY / Self.rowPitch).rounded())
                        let target = min(max(slot, 0), rows.count - 1)
                        if target != dragTarget {
                            withAnimation(.smooth(duration: 0.2)) { dragTarget = target }
                        }
                    }, onEnded: drop)
            )
    }

    /// The hold completed: the row lifts in place, with a tap, before the finger moves.
    private func lift(_ word: Word) {
        guard dragging == nil else { return }
        withAnimation(.smooth(duration: 0.15)) { dragging = word.persistentModelID }
        dragStart = index(of: word)
        dragTarget = dragStart
        dragY = 0
        lifts += 1
    }

    private func index(of word: Word) -> Int {
        rows.firstIndex { $0.persistentModelID == word.persistentModelID } ?? 0
    }

    /// How far a resting row slides to make room for the lifted one.
    private func shift(for i: Int) -> CGFloat {
        guard dragging != nil else { return 0 }
        if dragStart < dragTarget, i > dragStart, i <= dragTarget { return -Self.rowPitch }
        if dragTarget < dragStart, i >= dragTarget, i < dragStart { return Self.rowPitch }
        return 0
    }

    /// Reorders the array and rebases the lifted row's offset in one frame (nothing
    /// jumps), saves the order as Custom, then settles the row into its slot.
    private func drop() {
        guard dragging != nil else { return }
        let from = dragStart, to = dragTarget
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            if to != from {
                rows.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
            }
            dragY -= CGFloat(to - from) * Self.rowPitch
            dragStart = to
        }
        if to != from { withAnimation(Self.change) { scope.setCustomOrder(rows.map(\.text)) } }
        withAnimation(.smooth(duration: 0.25)) {
            dragY = 0
        } completion: {
            withAnimation(.smooth(duration: 0.15)) { dragging = nil }
        }
    }

    /// VoiceOver's Move up / Move down.
    private func move(_ word: Word, by step: Int) {
        let i = index(of: word), to = i + step
        guard rows.indices.contains(to) else { return }
        withAnimation(Self.change) {
            rows.move(fromOffsets: [i], toOffset: to > i ? to + 1 : to)
            scope.setCustomOrder(rows.map(\.text))
        }
    }

    private func sync() {
        guard dragging == nil else { return }
        rows = scope.words(from: allWords)
        synced = true
        selection.formIntersection(rows.map(\.persistentModelID))
    }
}
