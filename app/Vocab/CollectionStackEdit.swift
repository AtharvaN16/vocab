import SwiftUI
import SwiftData

@MainActor @Observable
final class StackEditor {
    enum Field: Hashable { case rename, name }

    var selection: Set<PersistentIdentifier> = []
    var renaming: PersistentIdentifier?
    var renameText = ""
    var recoloring: PersistentIdentifier?
    var naming = false
    var newName = ""
    var order: [WordCollection] = []
    var favorites: WordCollection?
    var dragging: PersistentIdentifier?
    var dragStart = 0
    var dragTarget = 0
    var dragY: CGFloat = 0
    var pendingDelete: [WordCollection] = []
    var lifts = 0
    var recolors = 0
    var creates = 0
    var picks = 0
    var renames = 0
    var deletes = 0

    static let pitch = StackMetrics.tileHeight + StackMetrics.tileGap

    var typing: Bool { renaming != nil || naming }
    var field: Field? { renaming != nil ? .rename : naming ? .name : nil }

    func sync(_ collections: [WordCollection]) {
        guard dragging == nil else { return }
        order = collections.filter { !$0.isFavorites }
        favorites = collections.first(where: \.isFavorites)
        let ids = Set(order.map(\.persistentModelID))
        selection.formIntersection(ids)
        if let r = recoloring, !ids.contains(r) { recoloring = nil }
        if let r = renaming, !ids.contains(r) { renaming = nil }
    }

    func reset() {
        selection = []
        renaming = nil
        renameText = ""
        recoloring = nil
        naming = false
        newName = ""
    }

    func index(of c: WordCollection) -> Int {
        order.firstIndex { $0.persistentModelID == c.persistentModelID } ?? 0
    }

    func toggle(_ c: WordCollection) {
        commitRename()
        naming = false
        recoloring = nil
        let id = c.persistentModelID
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
        picks += 1
    }

    func beginRename(_ c: WordCollection) {
        commitRename()
        naming = false
        recoloring = nil
        renameText = c.name
        renaming = c.persistentModelID
    }

    func commitRename() {
        guard let id = renaming else { return }
        let name = renameText.trimmingCharacters(in: .whitespaces)
        if let c = order.first(where: { $0.persistentModelID == id }), !name.isEmpty, name != c.name {
            c.name = name
            renames += 1
        }
        renaming = nil
    }

    func cancelTyping() {
        renaming = nil
        naming = false
        newName = ""
    }

    func beginNaming() {
        commitRename()
        recoloring = nil
        newName = ""
        naming = true
    }

    func create(in context: ModelContext) {
        let name = newName.trimmingCharacters(in: .whitespaces)
        naming = false
        newName = ""
        guard !name.isEmpty else { return }
        let c = WordCollection(name: name, order: WordCollection.nextOrder(in: context),
                               color: WordCollection.nextColor(among: order))
        context.insert(c)
        try? context.save()
        creates += 1
    }

    func toggleRecolor(_ c: WordCollection) {
        commitRename()
        naming = false
        recoloring = recoloring == c.persistentModelID ? nil : c.persistentModelID
    }

    func recolor(_ c: WordCollection, to color: CollectionColor) {
        guard c.color != color else { return }
        recolors += 1
        c.color = color
    }

    func shift(for i: Int) -> CGFloat {
        guard dragging != nil else { return 0 }
        if dragStart < dragTarget, i > dragStart, i <= dragTarget { return -Self.pitch }
        if dragTarget < dragStart, i >= dragTarget, i < dragStart { return Self.pitch }
        return 0
    }

    func lift(_ c: WordCollection) {
        guard dragging == nil else { return }
        commitRename()
        naming = false
        recoloring = nil
        dragStart = index(of: c)
        dragTarget = dragStart
        dragY = 0
        withAnimation(.smooth(duration: 0.15)) { dragging = c.persistentModelID }
        lifts += 1
    }

    func drag(_ c: WordCollection, by y: CGFloat) {
        lift(c)
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { dragY = y }
        let target = min(max(dragStart + Int((y / Self.pitch).rounded()), 0), order.count - 1)
        if target != dragTarget {
            withAnimation(.smooth(duration: 0.2)) { dragTarget = target }
        }
    }

    func drop() {
        guard dragging != nil else { return }
        let from = dragStart, to = dragTarget
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            if to != from { order.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to) }
            dragY -= CGFloat(to - from) * Self.pitch
            dragStart = to
        }
        saveOrder()
        withAnimation(.smooth(duration: 0.25)) {
            dragY = 0
        } completion: {
            withAnimation(.smooth(duration: 0.15)) { self.dragging = nil }
        }
    }

    func move(_ c: WordCollection, by step: Int) {
        let i = index(of: c), to = i + step
        guard order.indices.contains(to) else { return }
        order.move(fromOffsets: [i], toOffset: to > i ? to + 1 : to)
        saveOrder()
    }

    private func saveOrder() {
        for (i, c) in order.enumerated() { c.order = i + 1 }
        if let favorites, favorites.order > 0 { favorites.order = 0 }
    }

    func askDelete() {
        commitRename()
        pendingDelete = order.filter { selection.contains($0.persistentModelID) }
    }

    func delete(in context: ModelContext) -> Set<PersistentIdentifier> {
        let ids = Set(pendingDelete.map(\.persistentModelID))
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            for c in pendingDelete { context.delete(c) }
            selection.subtract(ids)
        }
        pendingDelete = []
        deletes += 1
        try? context.save()
        return ids
    }

    var deleteTitle: String {
        pendingDelete.count == 1 ? "Delete \u{201C}\(pendingDelete[0].name)\u{201D}?"
                                 : "Delete \(pendingDelete.count) collections?"
    }

    var deleteMessage: String {
        pendingDelete.count == 1 ? "Its words stay in your library." : "Their words stay in your library."
    }
}

struct StackEditControls: View {
    let collection: WordCollection
    let editor: StackEditor
    var focus: FocusState<StackEditor.Field?>.Binding

    var body: some View {
        let id = collection.persistentModelID
        let lifted = editor.dragging == id
        let away = editor.recoloring == id ? StackMetrics.recolorDim : 1
        if editor.renaming == id {
            StackNameField(text: Bindable(editor).renameText, focus: focus, field: .rename,
                           submit: editor.commitRename)
        } else {
            HStack(spacing: 6) {
                GripDots()
                    .foregroundStyle(lifted ? Color.ink2 : Color.ink4)
                    .frame(width: 32, height: StackMetrics.tileHeight)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        HoldToDrag.gesture(onLift: { editor.lift(collection) },
                                           onChanged: { editor.drag(collection, by: $0.translation.height) },
                                           onEnded: editor.drop)
                    )
                    .accessibilityHidden(true)
                    .opacity(away)
                Button { editor.toggleRecolor(collection) } label: {
                    CollectionMark(color: collection.color, size: StackMetrics.iconSize)
                        .scaleEffect(editor.recoloring == id ? StackMetrics.recolorGrow : 1)
                        .frame(width: 40, height: StackMetrics.tileHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Colour: \(collection.color.title)")
                .accessibilityHint(editor.recoloring == id ? "Closes the colours" : "Shows colours to choose from")
                namePill
                    .opacity(away)
            }
            .padding(.leading, 10)
            .animation(.strongEaseOut(0.2), value: editor.recoloring)
        }
    }

    private var namePill: some View {
        Text(collection.name)
            .font(StackMetrics.nameFont)
            .foregroundStyle(Color.ink2)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background { DashCapsule(gap: 6).fill(Color.ink5) }
            .contentShape(Capsule())
            .onTapGesture { editor.beginRename(collection) }
            .accessibilityLabel(collection.name)
            .accessibilityHint("Rename collection")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { editor.beginRename(collection) }
    }
}

struct StackNameField: View {
    let text: Binding<String>
    var focus: FocusState<StackEditor.Field?>.Binding
    let field: StackEditor.Field
    let submit: () -> Void

    var body: some View {
        TextField("", text: text, prompt: Text("Collection name").foregroundStyle(.ink4))
            .capped(text, at: TextLimit.collectionName)
            .font(StackMetrics.fieldFont)
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .submitLabel(.done)
            .focused(focus, equals: field)
            .onSubmit(submit)
            .padding(.vertical, 11)
            .background { RaisedPlate() }
            .padding(.horizontal, 38)
            .frame(maxWidth: .infinity)
            .frame(height: StackMetrics.tileHeight)
    }
}

struct StackNamingTile: View {
    let editor: StackEditor
    var focus: FocusState<StackEditor.Field?>.Binding
    let create: () -> Void

    var body: some View {
        StackNameField(text: Bindable(editor).newName, focus: focus, field: .name, submit: create)
            .background(Theme.card, in: Theme.cardShape)
    }
}

struct StackBarPill: View {
    let title: String
    var primary = false

    var body: some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(primary ? Accent.ink.glyph : Color.ink)
            .padding(.horizontal, 18)
            .frame(height: Theme.headerKey)
            .background(primary ? Accent.ink.fill : Theme.control, in: Capsule())
            .contentShape(Capsule())
    }
}

struct StackEditBar: View {
    let editor: StackEditor
    let editing: Bool
    let newCollection: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var barWidth: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            if editing && !editor.typing {
                if let id = editor.recoloring, let c = editor.order.first(where: { $0.persistentModelID == id }) {
                    swatches(for: c)
                        .transition(.blurFade)
                } else if !editor.selection.isEmpty {
                    deleteButton
                        .padding(.horizontal, Self.deleteInset)
                        .transition(.asymmetric(
                            insertion: .modifier(active: EditBarPop(on: false, reduce: reduceMotion),
                                                 identity: EditBarPop(on: true, reduce: reduceMotion))
                                .animation(.strongEaseOut(0.3)),
                            removal: .modifier(active: EditBarPop(on: false, reduce: reduceMotion),
                                               identity: EditBarPop(on: true, reduce: reduceMotion))
                                .animation(.strongEaseOut(0.14))))
                } else {
                    Button(action: newCollection) {
                        Label("New collection", systemImage: "plus")
                            .font(.headline)
                            .foregroundStyle(.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(RaisedButtonStyle(shape: Capsule()))
                    .transition(.blurFade)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .animation(.strongEaseOut(0.2), value: editor.recoloring)
    }

    private var deleteButton: some View {
        Button(action: editor.askDelete) {
            HStack(spacing: 8) {
                FilledIcon(glyph: TrashIcon())
                    .frame(width: 18, height: 18)
                Text(label)
                    .font(.headline)
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.headerKey)
            .background(Theme.deleteSolid, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.98))
    }

    private var label: String {
        let picked = editor.order.filter { editor.selection.contains($0.persistentModelID) }
        return picked.count == 1 ? "Delete \(picked[0].name)" : "Delete \(picked.count) collections"
    }

    private func swatches(for c: WordCollection) -> some View {
        let all = CollectionColor.allCases
        let chosen = all.firstIndex(of: c.color) ?? 0
        let move: Animation = reduceMotion ? .easeOut(duration: 0.15) : Self.glide
        return HStack(spacing: 0) {
            ForEach(all.indices, id: \.self) { i in
                let color = all[i]
                let on = i == chosen
                CollectionMark(color: color, size: Self.gem)
                    .scaleEffect(on ? Self.chosenGrow : 1)
                    .animation(move, value: on)
                    .frame(width: Self.gem, height: Self.gem)
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.barHeight)
                    .accessibilityElement()
                    .accessibilityLabel(color.title)
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { editor.recolor(c, to: color) }
            }
        }
        .padding(.horizontal, Self.inset)
        .contentShape(Rectangle())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { barWidth = $0 }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    guard barWidth > 0 else { return }
                    let slot = (barWidth - Self.inset * 2) / CGFloat(all.count)
                    let i = min(max(Int((v.location.x - Self.inset) / slot), 0), all.count - 1)
                    editor.recolor(c, to: all[i])
                }
        )
        .background(alignment: .topLeading) {
            GeometryReader { g in
                let slot = (g.size.width - Self.inset * 2) / CGFloat(all.count)
                Circle()
                    .strokeBorder(Color.ink3, lineWidth: 3)
                    .frame(width: Self.ring, height: Self.ring)
                    .offset(x: Self.inset + slot * (CGFloat(chosen) + 0.5) - Self.ring / 2,
                            y: (g.size.height - Self.ring) / 2)
                    .animation(reduceMotion ? nil : Self.glide, value: chosen)
            }
            .allowsHitTesting(false)
        }
        .background(Theme.control, in: Capsule())
        .padding(.horizontal, -12)
    }

    private static let inset: CGFloat = 18
    private static let deleteInset: CGFloat = (Theme.headerKey + 8) / 2 + 28
    private static let glide = Animation.spring(duration: 0.32, bounce: 0.15)

    private static let gem: CGFloat = 24
    private static let chosenGrow: CGFloat = 1.6
    private static let ring: CGFloat = 48
    private static let barHeight: CGFloat = 68
}

private struct EditBarPop: ViewModifier {
    let on: Bool
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(on || reduce ? 1 : 0.96)
            .opacity(on ? 1 : 0)
    }
}

struct LiftShadow: ViewModifier, Animatable {
    var alpha: Double
    let radius: CGFloat
    let y: CGFloat

    var animatableData: Double {
        get { alpha }
        set { alpha = newValue }
    }

    func body(content: Content) -> some View {
        let on = alpha > 0
        content.shadow(color: .black.opacity(alpha), radius: on ? radius : 0, y: on ? y : 0)
    }
}
