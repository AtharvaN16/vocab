import SwiftUI
import SwiftData

struct CollectionEditor: View {
    var word: Word?
    let onDone: () -> Void

    @Environment(\.modelContext) private var context
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    private enum Step { case edit, name }
    @State private var step = Step.edit
    @State private var newName = ""
    @State private var renaming: WordCollection?
    @State private var renameText = ""
    @FocusState private var renameFocused: Bool
    @State private var pendingDelete: WordCollection?
    @State private var editOrder: [WordCollection] = []
    @State private var dragging: WordCollection?
    @State private var dragStart = 0
    @State private var dragTarget = 0
    @State private var dragY: CGFloat = 0
    @FocusState private var nameFocused: Bool
    @State private var creates = 0
    @State private var recoloring: WordCollection?
    @State private var recolors = 0
    @State private var lifts = 0

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                switch step {
                case .edit: editList.transition(.blurFade)
                case .name: VStack(spacing: 0) { header; nameField }.transition(.blurFade)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            bottomBar
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: step)
        .sensoryFeedback(.selection, trigger: creates)
        .sensoryFeedback(.selection, trigger: recolors)
        .sensoryFeedback(.impact(weight: .light), trigger: lifts)
        .animation(.spring(duration: 0.3, bounce: 0), value: recoloring?.persistentModelID)
        .onChange(of: renameFocused) { _, focused in
            if !focused && !renameChanged { renaming = nil }
        }
        .onChange(of: collections.map(\.persistentModelID), initial: true) { syncEditOrder() }
        .animation(.smooth(duration: 0.25), value: renameChanged)
        .sheetConfirm(isPresented: Binding(get: { pendingDelete != nil },
                                           set: { if !$0 { pendingDelete = nil } }),
                      title: "Delete \u{201C}\(pendingDelete?.name ?? "")\u{201D}?",
                      message: "Its words stay in your library.",
                      confirm: "Delete") {
            if let c = pendingDelete {
                if isRecoloring(c) { recoloring = nil }
                withAnimation(.spring(duration: 0.3, bounce: 0)) { context.delete(c) }
            }
        }
    }

    @ViewBuilder private var header: some View {
        switch step {
        case .edit:
            SheetHeader(title: "Edit collections") {
                SheetIconButton(systemImage: "checkmark", label: "Done editing") {
                    commitRename()
                    onDone()
                }
            }
        case .name:
            SheetHeader(leading: .back, title: "New collection", onLeading: backToEdit) {
                SheetTrailingButton(title: "Save", action: create)
                    .disabled(trimmedName.isEmpty)
                    .opacity(trimmedName.isEmpty ? 0.4 : 1)
            }
        }
    }

    @ViewBuilder private var bottomBar: some View {
        switch step {
        case .edit:
            if renameChanged {
                HStack(spacing: 12) {
                    Button(action: cancelRename) {
                        Text("Cancel")
                            .font(.headline)
                            .foregroundStyle(.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Theme.control, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressStyle())
                    Button(action: commitRename) {
                        Text("Done")
                            .font(.headline)
                            .foregroundStyle(Theme.page)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.ink, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .transition(.blurFade)
            } else if let c = recoloring {
                swatchBar(for: c)
                    .id(c.persistentModelID)
                    .transition(.blurFade)
            } else {
                Button(action: startNaming) {
                    Label("New collection", systemImage: "plus")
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
        case .name:
            EmptyView()
        }
    }

    private func swatchBar(for c: WordCollection) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(CollectionColor.allCases) { color in
                        let on = c.color == color
                        Button {
                            guard !on else { return }
                            recolors += 1
                            withAnimation(.snappy(duration: 0.3)) { c.color = color }
                        } label: {
                            CollectionMark(color: color, size: 44)
                                .padding(4)
                                .overlay {
                                    Circle()
                                        .strokeBorder(Color.ink, lineWidth: 2)
                                        .opacity(on ? 1 : 0)
                                }
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressStyle())
                        .id(color)
                        .accessibilityLabel(color.title)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(c.color, anchor: .center) }
        }
        .frame(height: 56)
        .padding(.top, 8)
    }

    private func isRecoloring(_ c: WordCollection) -> Bool {
        recoloring?.persistentModelID == c.persistentModelID
    }

    private func toggleRecolor(_ c: WordCollection) {
        commitRename()
        recoloring = isRecoloring(c) ? nil : c
    }

    private var editList: some View {
        ScrollView {
            VStack(spacing: Self.rowGap) {
                ForEach(Array(editOrder.enumerated()), id: \.element.persistentModelID) { i, c in
                    let lifted = dragging?.persistentModelID == c.persistentModelID
                    editRow(c)
                        .offset(y: lifted ? dragY : shift(for: i))
                        .scaleEffect(lifted ? 1.02 : 1)
                        .shadow(color: .black.opacity(lifted ? 0.15 : 0), radius: 12, y: 4)
                        .zIndex(lifted ? 1 : 0)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .sheetEdgeFade { header }
        .scrollDisabled(dragging != nil)
    }

    static let rowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    @Environment(\.dynamicTypeSize) private var typeSize
    private var rowHeight: CGFloat { typeSize.isAccessibilitySize ? 96 : 60 }
    private var nameLines: Int { typeSize.isAccessibilitySize ? 2 : 1 }
    private static let rowGap: CGFloat = 8
    private var rowPitch: CGFloat { rowHeight + Self.rowGap }

    private func editRow(_ c: WordCollection) -> some View {
        let editing = renaming?.persistentModelID == c.persistentModelID
        return HStack(spacing: 12) {
            dragHandle(for: c)
            colorButton(for: c)
            if editing {
                TextField("Name", text: $renameText)
                    .capped($renameText, at: TextLimit.collectionName)
                    .font(.headline)
                    .foregroundStyle(.ink)
                    .focused($renameFocused)
                    .submitLabel(.done)
                    .onSubmit(commitRename)
            } else {
                Button { beginRename(c) } label: {
                    Text(c.name)
                        .font(.headline)
                        .foregroundStyle(.ink)
                        .lineLimit(nameLines)
                        .padding(.bottom, 3)
                        .overlay(alignment: .bottom) { DashedUnderline() }
                }
                .buttonStyle(PressStyle(pressedScale: 0.97))
                .accessibilityHint("Edits the name")
            }
            Spacer(minLength: 8)
            Button { pendingDelete = c } label: {
                Image(systemName: "trash.fill")
                    .font(.body)
                    .foregroundStyle(.ink3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Delete \(c.name)")
        }
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .frame(height: rowHeight)
        .background(Theme.row, in: Self.rowShape)
    }

    private func colorButton(for c: WordCollection) -> some View {
        let on = isRecoloring(c)
        return Button { toggleRecolor(c) } label: {
            CollectionMark(color: c.color, size: 22)
                .padding(3)
                .overlay {
                    Circle()
                        .strokeBorder(Color.ink, lineWidth: 1.5)
                        .opacity(on ? 1 : 0)
                }
                .frame(width: 28, height: rowHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Colour: \(c.color.title)")
        .accessibilityHint(on ? "Closes the colours" : "Shows colours to choose from")
    }

    private func dragHandle(for c: WordCollection) -> some View {
        GripDots()
            .foregroundStyle(.ink4)
            .frame(width: 24, height: rowHeight)
            .contentShape(Rectangle())
            .highPriorityGesture(
                HoldToDrag.gesture(onLift: { lift(c) }, onChanged: { value in
                        lift(c)
                        var t = Transaction()
                        t.disablesAnimations = true
                        withTransaction(t) { dragY = value.translation.height }
                        let slot = dragStart + Int((dragY / rowPitch).rounded())
                        let target = min(max(slot, 0), editOrder.count - 1)
                        if target != dragTarget {
                            withAnimation(.smooth(duration: 0.2)) { dragTarget = target }
                        }
                    }, onEnded: drop)
            )
            .accessibilityLabel("Reorder \(c.name)")
            .accessibilityAdjustableAction { direction in
                let i = index(of: c)
                let target = direction == .increment ? i + 1 : i - 1
                guard target >= 0, target < editOrder.count else { return }
                editOrder.move(fromOffsets: [i], toOffset: target > i ? target + 1 : target)
                saveEditOrder()
            }
    }

    private func lift(_ c: WordCollection) {
        guard dragging == nil else { return }
        commitRename()
        withAnimation(.smooth(duration: 0.15)) { dragging = c }
        dragStart = index(of: c)
        dragTarget = dragStart
        dragY = 0
        lifts += 1
    }

    private func index(of c: WordCollection) -> Int {
        editOrder.firstIndex { $0.persistentModelID == c.persistentModelID } ?? 0
    }

    private func shift(for i: Int) -> CGFloat {
        guard dragging != nil else { return 0 }
        if dragStart < dragTarget, i > dragStart, i <= dragTarget { return -rowPitch }
        if dragTarget < dragStart, i >= dragTarget, i < dragStart { return rowPitch }
        return 0
    }

    private func drop() {
        guard dragging != nil else { return }
        let from = dragStart, to = dragTarget
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            if to != from {
                editOrder.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
            }
            dragY -= CGFloat(to - from) * rowPitch
            dragStart = to
        }
        saveEditOrder()
        withAnimation(.smooth(duration: 0.25)) {
            dragY = 0
        } completion: {
            withAnimation(.smooth(duration: 0.15)) { dragging = nil }
        }
    }

    private func saveEditOrder() {
        for (i, c) in editOrder.enumerated() { c.order = i + 1 }
    }

    private func syncEditOrder() {
        guard dragging == nil else { return }
        editOrder = collections.filter { !$0.isFavorites }
    }

    private func beginRename(_ c: WordCollection) {
        commitRename()
        recoloring = nil
        renameText = c.name
        renaming = c
        renameFocused = true
    }

    private var renameChanged: Bool {
        guard let c = renaming else { return false }
        return renameText.trimmingCharacters(in: .whitespaces) != c.name
    }

    private func cancelRename() {
        renaming = nil
        renameFocused = false
    }

    private func commitRename() {
        guard let c = renaming else { return }
        let name = renameText.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { c.name = name }
        renaming = nil
        renameFocused = false
    }

    private var nameField: some View {
        TextField("", text: $newName, prompt: Text("Collection name").foregroundStyle(.ink4))
            .capped($newName, at: TextLimit.collectionName)
            .font(.title2.weight(.semibold))
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .focused($nameFocused)
            .onSubmit(create)
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .padding(.bottom, 16)
    }

    private var trimmedName: String { newName.trimmingCharacters(in: .whitespaces) }

    private func startNaming() {
        recoloring = nil
        step = .name
        nameFocused = true
    }

    private func create() {
        guard !trimmedName.isEmpty else { return }
        let c = WordCollection(name: trimmedName, order: WordCollection.nextOrder(in: context),
                               color: WordCollection.nextColor(among: collections.filter { !$0.isFavorites }))
        context.insert(c)
        word?.collections.append(c)
        creates += 1
        backToEdit()
    }

    private func backToEdit() {
        nameFocused = false
        newName = ""
        step = .edit
    }
}

private struct DashedUnderline: View {
    var body: some View {
        GeometryReader { g in
            Path { p in
                p.move(to: CGPoint(x: 0, y: 0.5))
                p.addLine(to: CGPoint(x: g.size.width, y: 0.5))
            }
            .stroke(Color.ink4, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
        .frame(height: 1)
    }
}

struct GripDots: View {
    var body: some View {
        VStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 3) {
                    Circle().frame(width: 4, height: 4)
                    Circle().frame(width: 4, height: 4)
                }
            }
        }
    }
}
