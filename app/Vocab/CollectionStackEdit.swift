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

    static let pitch = StackMetrics.editRowHeight + StackMetrics.editRowGap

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

    @discardableResult
    func create(in context: ModelContext) -> WordCollection? {
        let name = newName.trimmingCharacters(in: .whitespaces)
        naming = false
        newName = ""
        guard !name.isEmpty else { return nil }
        let c = WordCollection(name: name, order: WordCollection.nextOrder(in: context),
                               color: WordCollection.nextColor(among: order))
        context.insert(c)
        try? context.save()
        creates += 1
        return c
    }

    @discardableResult
    func finishTyping(in context: ModelContext) -> WordCollection? {
        if renaming != nil { commitRename(); try? context.save() }
        return naming ? create(in: context) : nil
    }

    var canSave: Bool { !naming || !newName.trimmingCharacters(in: .whitespaces).isEmpty }

    static func motion(reduce: Bool) -> Animation {
        reduce ? .easeOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0)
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

struct StackEditMark: View {
    let on: Bool

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            Image(systemName: on ? "checkmark" : "trash.fill")
                .font(.body.weight(on ? Theme.glyphWeight : .regular))
                .foregroundStyle(on ? Color.ink : Color.ink3)
                .frame(width: 44, height: 44)
        }
        .padding(.trailing, 4)
    }
}

struct StackEditRow: View {
    let collection: WordCollection
    let editor: StackEditor
    var focus: FocusState<StackEditor.Field?>.Binding

    var body: some View {
        let id = collection.persistentModelID
        let renamingThis = editor.renaming == id
        let quiet = editor.typing && !renamingThis
        let tinted = editor.recoloring == id
        let picked = editor.selection.contains(id)
        let lifted = editor.dragging == id
        ZStack(alignment: .leading) {
            Button { editor.toggle(collection) } label: {
                ZStack {
                    if !renamingThis {
                        StackEditMark(on: picked)
                            .opacity(tinted ? StackMetrics.recolorDim : 1)
                            .animation(.strongEaseOut(0.2), value: tinted)
                            .transition(.blurFade)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: StackMetrics.editRowHeight)
                .modifier(StackRowSurface(editing: true, picked: picked))
            }
            .buttonStyle(PressStyle(pressedScale: 0.99))
            .disabled(quiet)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(collection.name)
            .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
            StackEditControls(collection: collection, editor: editor, focus: focus)
                .allowsHitTesting(!quiet)
        }
        .compositingGroup()
        .opacity(quiet ? StackMetrics.emptyOpacity : 1)
        .modifier(StackDragOffset(editor: editor, collection: collection, lifted: lifted))
        .scaleEffect(lifted ? 1.02 : 1)
        .modifier(LiftShadow(alpha: lifted ? 0.3 : 0, radius: 16, y: 6))
        .zIndex(lifted ? 1 : 0)
        .accessibilityAction(named: "Move up") { if editor.selection.isEmpty { editor.move(collection, by: -1) } }
        .accessibilityAction(named: "Move down") { if editor.selection.isEmpty { editor.move(collection, by: 1) } }
    }
}

struct StackRowSurface: ViewModifier {
    let editing: Bool
    let picked: Bool
    var browseFill: Color = StackMetrics.tray

    func body(content: Content) -> some View {
        content
            .background(editing ? (picked ? StackMetrics.pickedFill : Theme.row) : browseFill,
                        in: editing ? StackMetrics.editRowShape : Theme.cardShape)
            .overlay {
                if editing && picked {
                    StackMetrics.editRowShape.strokeBorder(StackMetrics.pickedStroke, lineWidth: StackMetrics.pickedStrokeWidth)
                }
            }
            .contentShape(editing ? StackMetrics.editRowShape : Theme.cardShape)
    }
}

struct StackRecolorDismiss: View {
    let editor: StackEditor

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
                guard editor.recoloring != nil else { return }
                editor.recoloring = nil
            })
            .accessibilityElement()
            .accessibilityLabel("Close colours")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { editor.recoloring = nil }
    }
}

struct StackTypingKeys<Leading: View, Trailing: View>: View {
    let editor: StackEditor
    let cancel: () -> Void
    let save: () -> Void
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        let typing = editor.typing
        HStack {
            ZStack(alignment: .leading) {
                leading().modifier(HeaderKeyFace(shown: !typing))
                Button(action: cancel) { StackBarPill(title: "Cancel") }
                    .buttonStyle(PressStyle())
                    .modifier(HeaderKeyFace(shown: typing))
            }
            Spacer()
            ZStack(alignment: .trailing) {
                trailing().modifier(HeaderKeyFace(shown: !typing))
                Button(action: save) {
                    StackBarPill(title: "Save", primary: true)
                        .opacity(editor.canSave ? 1 : 0.4)
                }
                .buttonStyle(PressStyle())
                .modifier(HeaderKeyFace(shown: typing))
            }
        }
        .animation(.strongEaseOut(0.2), value: typing)
    }
}

struct StackEditSupport: ViewModifier {
    let editor: StackEditor
    var focus: FocusState<StackEditor.Field?>.Binding
    var created: (WordCollection) -> Void = { _ in }
    var deleted: (Set<PersistentIdentifier>) -> Void = { _ in }
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .onChange(of: focus.wrappedValue) { _, f in
                guard f == nil else { return }
                withAnimation(StackEditor.motion(reduce: reduceMotion)) {
                    if let c = editor.finishTyping(in: context) { created(c) }
                }
            }
            .sensoryFeedback(.selection, trigger: editor.recolors)
            .sensoryFeedback(.selection, trigger: editor.creates)
            .sensoryFeedback(.impact(weight: .light), trigger: editor.lifts)
            .sensoryFeedback(.selection, trigger: editor.picks)
            .sensoryFeedback(.selection, trigger: editor.dragTarget) { _, _ in editor.dragging != nil }
            .sensoryFeedback(.selection, trigger: editor.renames)
            .sensoryFeedback(.impact(weight: .light), trigger: editor.deletes)
            .sheetConfirm(isPresented: Binding(get: { !editor.pendingDelete.isEmpty },
                                               set: { if !$0 { editor.pendingDelete = [] } }),
                          title: editor.deleteTitle, message: editor.deleteMessage, confirm: "Delete") {
                deleted(editor.delete(in: context))
            }
    }
}

struct HeaderKeyFace: ViewModifier {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(HeaderKeyFaceLook(t: shown ? 1 : 0, reduce: reduceMotion))
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
    }
}

private struct HeaderKeyFaceLook: ViewModifier, Animatable {
    var t: CGFloat
    let reduce: Bool

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        content
            .opacity(t)
            .blur(radius: reduce ? 0 : StackBlur.radius(2 * (1 - t), shown: t))
            .scaleEffect(reduce ? 1 : 0.96 + 0.04 * t)
    }
}

private struct StackDragOffset: ViewModifier {
    let editor: StackEditor
    let collection: WordCollection
    let lifted: Bool

    func body(content: Content) -> some View {
        let y: CGFloat = if lifted {
            editor.dragY
        } else if editor.dragging != nil {
            editor.shift(for: editor.index(of: collection))
        } else {
            0
        }
        content.offset(y: y)
    }
}

struct StackEditControls: View {
    let collection: WordCollection
    let editor: StackEditor
    var focus: FocusState<StackEditor.Field?>.Binding
    @Namespace private var nameSpace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let swap = AnyTransition.asymmetric(insertion: .identity, removal: .opacity)

    var body: some View {
        let id = collection.persistentModelID
        let lifted = editor.dragging == id
        let away = editor.recoloring == id ? StackMetrics.recolorDim : 1
        let renamingThis = editor.renaming == id
        let selecting = !editor.selection.isEmpty
        ZStack(alignment: .leading) {
            HStack(spacing: 12) {
                GripDots()
                    .foregroundStyle(lifted ? Color.ink2 : Color.ink4)
                    .frame(width: 24, height: StackMetrics.editRowHeight)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        HoldToDrag.gesture(onLift: { editor.lift(collection) },
                                           onChanged: { editor.drag(collection, by: $0.translation.height) },
                                           onEnded: editor.drop)
                    )
                    .accessibilityHidden(true)
                    .opacity(away)
                    .modifier(RenameAway(on: renamingThis))
                Button { editor.toggleRecolor(collection) } label: {
                    CollectionMark(color: collection.color, size: 22)
                        .padding(3)
                        .scaleEffect(editor.recoloring == id ? StackMetrics.recolorGrow : 1)
                        .frame(width: 28, height: StackMetrics.editRowHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Colour: \(collection.color.title)")
                .accessibilityHint(editor.recoloring == id ? "Closes the colours" : "Shows colours to choose from")
                .modifier(RenameAway(on: renamingThis))
                if !renamingThis {
                    namePill
                        .opacity(away)
                        .transition(Self.swap)
                }
            }
            .padding(.leading, 16)
            .allowsHitTesting(!renamingThis && !selecting)
            .accessibilityHidden(renamingThis || selecting)
            .animation(.strongEaseOut(0.2), value: editor.recoloring)
            if renamingThis {
                StackNameField(text: Bindable(editor).renameText, focus: focus, field: .rename,
                               submit: finishRename)
                    .modifier(NameMatch(id: id, space: nameSpace, on: !reduceMotion))
                    .transition(Self.swap)
            }
        }
    }

    private var namePill: some View {
        Text(collection.name)
            .font(StackMetrics.editNameFont)
            .foregroundStyle(Color.ink)
            .lineLimit(1)
            .padding(.bottom, 3)
            .overlay(alignment: .bottom) { DashedUnderline().opacity(editor.selection.isEmpty ? 1 : 0) }
            .frame(height: StackMetrics.editRowHeight)
            .modifier(NameMatch(id: collection.persistentModelID, space: nameSpace, on: !reduceMotion))
            .contentShape(Rectangle())
            .onTapGesture(perform: rename)
            .accessibilityLabel(collection.name)
            .accessibilityHint("Rename collection")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { rename() }
    }

    private func finishRename() {
        withAnimation(StackEditor.motion(reduce: reduceMotion)) {
            editor.commitRename()
        }
    }

    private func rename() {
        withAnimation(StackEditor.motion(reduce: reduceMotion)) {
            editor.beginRename(collection)
        }
    }
}

private struct NameMatch: ViewModifier {
    let id: PersistentIdentifier
    let space: Namespace.ID
    let on: Bool

    func body(content: Content) -> some View {
        if on {
            content.matchedGeometryEffect(id: id, in: space, properties: .position, anchor: .center)
        } else {
            content
        }
    }
}

private struct RenameAway: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        content
            .opacity(on ? 0 : 1)
            .blur(radius: on ? 6 : 0)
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
            .font(StackMetrics.editNameFont)
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .submitLabel(.done)
            .focused(focus, equals: field)
            .onSubmit(submit)
            .padding(.bottom, 3)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .frame(height: StackMetrics.editRowHeight)
    }
}

struct StackNamingTile: View {
    let editor: StackEditor
    var focus: FocusState<StackEditor.Field?>.Binding
    let create: () -> Void

    var body: some View {
        StackNameField(text: Bindable(editor).newName, focus: focus, field: .name, submit: create)
            .background(Theme.row, in: StackMetrics.editRowShape)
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
    var inset: CGFloat = 24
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
        .padding(.horizontal, inset)
        .padding(.bottom, 8)
        .animation(.strongEaseOut(0.2), value: editor.recoloring)
    }

    private var deleteButton: some View {
        Button(action: editor.askDelete) {
            Label(label, systemImage: "trash.fill")
                .font(.headline)
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .contentShape(Capsule())
        }
        .buttonStyle(RaisedButtonStyle(shape: Capsule(), top: Theme.deleteRaisedTop, bottom: Theme.deleteRaisedBottom))
    }

    private var label: String {
        let count = editor.order.filter { editor.selection.contains($0.persistentModelID) }.count
        return count > 1 ? "Delete \(count)" : "Delete"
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
