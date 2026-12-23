import SwiftUI
import SwiftData

struct CollectionEditor: View {
    var word: Word?
    let onDone: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]
    @State private var editor = StackEditor()
    @FocusState private var field: StackEditor.Field?

    static let rowShape = StackMetrics.editRowShape
    private static let ghostID = "sheet-new-collection"
    private static let inset: CGFloat = 16

    private var motion: Animation { StackEditor.motion(reduce: reduceMotion) }

    var body: some View {
        VStack(spacing: 0) {
            list
                .overlay {
                    if editor.recoloring != nil { StackRecolorDismiss(editor: editor) }
                }
            StackEditBar(editor: editor, editing: true, inset: Self.inset, newCollection: startNaming)
        }
        .onChange(of: collections.map(\.persistentModelID), initial: true) { editor.sync(collections) }
        .modifier(StackEditSupport(editor: editor, focus: $field, created: added))
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: StackMetrics.editRowGap) {
                    ForEach(editor.order.filter { $0.modelContext != nil }, id: \.persistentModelID) { c in
                        StackEditRow(collection: c, editor: editor, focus: $field)
                            .id(c.persistentModelID)
                    }
                    if editor.naming {
                        StackNamingTile(editor: editor, focus: $field, create: saveTyping)
                            .id(Self.ghostID)
                            .transition(.blurFade)
                    }
                }
                .padding(.horizontal, Self.inset)
                .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDisabled(editor.dragging != nil)
            .sheetEdgeFade { header }
            .onChange(of: editor.field) { _, f in
                field = f
                guard let f else { return }
                let target: AnyHashable? = f == .name ? Self.ghostID : editor.renaming.map { AnyHashable($0) }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(80))
                    guard let target else { return }
                    withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(target, anchor: UnitPoint(x: 0.5, y: 0.4)) }
                }
            }
        }
    }

    private var header: some View {
        SheetKeyHeader(title: "Edit") {
            StackTypingKeys(editor: editor, cancel: cancelTyping, save: saveTyping) {
                SheetCloseKey { dismiss() }
            } trailing: {
                Button(action: finish) {
                    CircleKey(inked: 1) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 17, weight: Theme.glyphWeight))
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Done")
            }
        }
    }

    private func startNaming() {
        withAnimation(motion) { editor.beginNaming() }
    }

    private func cancelTyping() {
        withAnimation(motion) { editor.cancelTyping() }
    }

    private func saveTyping() {
        withAnimation(motion) { if let c = editor.finishTyping(in: context) { added(c) } }
    }

    private func added(_ c: WordCollection) {
        word?.collections.append(c)
    }

    private func finish() {
        editor.commitRename()
        onDone()
    }
}

struct SheetKeyHeader<Keys: View>: View {
    let title: String
    var forming: (title: String, touched: String, follow: SheetFollow?)? = nil
    @ViewBuilder var keys: () -> Keys

    var body: some View {
        ZStack {
            label(title)
                .modifier(SheetFormingHidden(follow: forming?.follow))
            if let forming {
                label(forming.title, keyed: false)
                    .modifier(SheetFormingHidden(follow: forming.follow, whileForming: true, touched: false))
                label(forming.touched, keyed: false)
                    .modifier(SheetFormingHidden(follow: forming.follow, whileForming: true, touched: true))
            }
            keys()
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func label(_ text: String, keyed: Bool = true) -> some View {
        Text(text)
            .font(.title3.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, keyed ? Theme.headerKey + 24 : 0)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SheetCloseKey: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CircleKey { PlusCloseGlyph(morph: 1) }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Close")
    }
}

struct DashedUnderline: View {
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
