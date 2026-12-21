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
    var dragging: PersistentIdentifier?
    var dragStart = 0
    var dragTarget = 0
    var dragY: CGFloat = 0
    var pendingDelete: [WordCollection] = []
    var lifts = 0
    var recolors = 0
    var creates = 0

    static let pitch = StackMetrics.tileHeight + StackMetrics.tileGap

    var typing: Bool { renaming != nil || naming }
    var field: Field? { renaming != nil ? .rename : naming ? .name : nil }

    func sync(_ collections: [WordCollection]) {
        guard dragging == nil else { return }
        order = collections.filter { !$0.isFavorites }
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
        withAnimation(.smooth(duration: 0.15)) { dragging = c.persistentModelID }
        dragStart = index(of: c)
        dragTarget = dragStart
        dragY = 0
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
        for (i, c) in order.enumerated() { c.order = i + 1 }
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
        for (i, c) in order.enumerated() { c.order = i + 1 }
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
            Button { editor.toggleRecolor(collection) } label: {
                CollectionMark(color: collection.color, size: StackMetrics.iconSize)
                    .frame(width: 40, height: StackMetrics.tileHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Colour: \(collection.color.title)")
            .accessibilityHint(editor.recoloring == id ? "Closes the colours" : "Shows colours to choose from")
            if editor.renaming == id {
                renameField
            } else {
                namePill
            }
        }
        .padding(.leading, 10)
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

    private var renameField: some View {
        TextField("", text: Bindable(editor).renameText,
                  prompt: Text("Collection name").foregroundStyle(.ink4))
            .capped(Bindable(editor).renameText, at: TextLimit.collectionName)
            .font(StackMetrics.nameFont)
            .foregroundStyle(Color.ink)
            .submitLabel(.done)
            .focused(focus, equals: .rename)
            .onSubmit { editor.commitRename() }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(Theme.control, in: Capsule())
    }
}

struct StackGhostTile: View {
    let editor: StackEditor
    var focus: FocusState<StackEditor.Field?>.Binding
    let start: () -> Void
    let create: () -> Void

    var body: some View {
        Group {
            if editor.naming {
                HStack(spacing: 14) {
                    CollectionMark(color: WordCollection.nextColor(among: editor.order), size: StackMetrics.iconSize)
                    TextField("", text: Bindable(editor).newName,
                              prompt: Text("Collection name").foregroundStyle(.ink4))
                        .capped(Bindable(editor).newName, at: TextLimit.collectionName)
                        .font(StackMetrics.nameFont)
                        .foregroundStyle(Color.ink)
                        .submitLabel(.done)
                        .focused(focus, equals: .name)
                        .onSubmit(create)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(Theme.control, in: Capsule())
                }
                .padding(.leading, 24)
                .padding(.trailing, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: StackMetrics.tileHeight)
                .background(Theme.card, in: Theme.cardShape)
                .transition(.blurFade)
            } else {
                Button(action: start) {
                    HStack(spacing: 14) {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                            .frame(width: StackMetrics.iconSize)
                        Text("New collection")
                            .font(StackMetrics.nameFont)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Color.ink4)
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity)
                    .frame(height: StackMetrics.tileHeight)
                    .overlay { Theme.cardShape.strokeBorder(Theme.control, lineWidth: 1.5) }
                    .contentShape(Theme.cardShape)
                }
                .buttonStyle(PressStyle(pressedScale: 0.97))
                .transition(.blurFade)
            }
        }
    }
}

struct StackEditBar: View {
    let editor: StackEditor
    let editing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            if editing && !editor.typing {
                if let id = editor.recoloring, let c = editor.order.first(where: { $0.persistentModelID == id }) {
                    swatches(for: c)
                        .transition(.blurFade)
                } else if !editor.selection.isEmpty {
                    deleteButton
                        .transition(.asymmetric(
                            insertion: .modifier(active: EditBarPop(on: false, reduce: reduceMotion),
                                                 identity: EditBarPop(on: true, reduce: reduceMotion))
                                .animation(.strongEaseOut(0.3)),
                            removal: .modifier(active: EditBarPop(on: false, reduce: reduceMotion),
                                               identity: EditBarPop(on: true, reduce: reduceMotion))
                                .animation(.strongEaseOut(0.14))))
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
        HStack(spacing: 0) {
            ForEach(CollectionColor.allCases) { color in
                let on = c.color == color
                Button {
                    withAnimation(.snappy(duration: 0.25)) { editor.recolor(c, to: color) }
                } label: {
                    CollectionMark(color: color, size: on ? 26 : 22)
                        .frame(width: 38, height: 38)
                        .background(on ? Theme.highlight : .clear,
                                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(color.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 6)
        .background(Theme.control, in: Capsule())
    }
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
