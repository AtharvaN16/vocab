import SwiftUI
import SwiftData

struct WordDetailView: View {
    let word: Word
    var onAsk: (Word, String?) -> Void = { _, _ in }
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var details: WordDetails?
    @Query private var saved: [Word]
    @State private var openWord: Word?
    @State private var adding: Set<String> = []
    @State private var folded: Set<String> = []
    @State private var savedCount = 0
    @State private var failCount = 0
    @State private var ranked: SenseRanker.Result?
    @State private var pageTags: [SenseTag]?
    @State private var detailsLoading = false
    @State private var currentID = Chunk.meaningID
    @State private var motifSection = Chunk.meaningID
    @State private var landedFromCopy = false
    @State private var viewport: CGFloat = 0
    @State private var scrollTop: CGFloat = 0
    @State private var headerWidth: CGFloat = 0
    @State private var entering: Relation?
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool
    @State private var editing = false
    @State private var snapshot: Curated?
    @State private var reordering = false
    @State private var writingInto: AITarget?
    @State private var entryDraft = ""
    @State private var rewriting: UUID?
    @State private var rewriteDraft = ""
    private var typingEntry: Bool { writingInto != nil || rewriting != nil || entering != nil }
    @State private var ai: [AITarget: AIState] = [:]
    @State private var aiSpent: Set<AITarget> = []
    @State private var suggested: [Relation: [String]] = [:]
    @State private var written: [UUID: Double] = [:]
    @State private var writtenWords: [UUID: [Int]] = [:]
    @State private var toolsWaiting: Set<UUID> = []
    @State private var entryGroup: UUID?
    private static let originRowID = UUID()
    @AppStorage("engine") private var engineRaw = Engine.automatic.rawValue
    @AppStorage("accent") private var accentRaw = Accent.ink.rawValue
    private var accent: Accent { Accent(rawValue: accentRaw) ?? .ink }
    @AppStorage("groqKey") private var groqKey = ""
    @AppStorage("groqModel") private var groqModel = GroqExplainer.defaultModel

    enum AIState: Equatable { case idle, working, failed }
    enum AITarget: Hashable { case definitions, usage, synonyms, antonyms, origin }
    @State private var removeCount = 0
    @State private var namedByCache: (synonyms: [String], antonyms: [String]) = ([], [])
    @State private var toaster = Toaster()

    private static let move = Animation.spring(duration: 0.3, bounce: 0)
    private static let change = Animation.strongEaseOut(0.25)
    @Namespace private var pillZoom
    private var soft: AnyTransition { reduceMotion ? .opacity : AnyTransition(.blurReplace) }
    private var swap: AnyTransition {
        .asymmetric(insertion: reduceMotion ? .opacity : AnyTransition(SoftFocus()), removal: swapOut)
    }
    private var swapOut: AnyTransition { .opacity.animation(.strongEaseOut(0.12)) }
    @State private var swapFade = false
    @State private var swapping = false
    @State private var editStill: UIView?
    @State private var editStillGone = false
    @State private var stagePick: SearchPick?
    @State private var stageKind: Relation?
    @State private var stageAsk: String?
    @State private var sayShown = false
    @State private var playing = false
    @State private var spotlit = false
    @State private var sayRun = 0
    @State private var looping = false
    @State private var scrollIdle = true
    static let dim: Double = 0.25

    private var typingSection: String? {
        if entering != nil { return "similar" }
        if let w = writingInto { return w == .usage ? "usage" : Chunk.meaningID }
        if let id = rewriting {
            if id == Self.originRowID { return "origin" }
            return editList.senses.contains { $0.id == id } ? Chunk.meaningID : "usage"
        }
        return nil
    }

    private func quiet(_ on: Bool) -> some ViewModifier { Quieted(on: on) }
    private static let shownRelations = 4

    var body: some View {
        let list = chunks
        let index = list.firstIndex { $0.id == currentID } ?? 0
        wordPage(list, index)
        .overlay {
            if let still = editStill {
                EditStill(view: still)
                    .ignoresSafeArea()
                    .opacity(editStillGone ? 0 : 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .background(Theme.page.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: currentID) { old, _ in !editing && old != Chunk.loopID }
        .sensoryFeedback(.impact(weight: .light), trigger: removeCount)
        .onChange(of: saved.map(\.persistentModelID), initial: true) {
            namedByCache = namedBy
            for w in Array(adding) { settle(w) }
        }
        .onChange(of: currentID) { _, id in
            if id == Chunk.loopID { landLoop() }
            if id != Chunk.meaningID { landedFromCopy = false }
            motifSection = id
        }
        .sensoryFeedback(.success, trigger: savedCount)
        .sensoryFeedback(.error, trigger: failCount)
        .fullScreenCover(item: $openWord) { w in
            WordDetailView(word: w, onAsk: onAsk)
                .navigationTransition(.zoom(sourceID: w.text, in: pillZoom))
        }
        .pageOverlay(item: stagePick) { pick in
            let kind = stageKind
            SearchWordStage(pick: pick,
                            onAsk: { _ in stageAsk = "How is \(pick.text) different from \(word.text)?" },
                            onDone: {
                                stagePick = nil
                                if let q = stageAsk { stageAsk = nil; askAI(q) }
                            },
                            onAdded: { added in
                                withAnimation(Self.change) { link(added, kind: kind) }
                                try? context.save()
                            })
        }
        .interactiveDismissDisabled(editing)
        .task { await loadDetails() }
        .pageOverlayHost()
        .toastHost(toaster)
    }

    private func wordPage(_ list: [Chunk], _ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar(list[index])
                .padding(.horizontal, -12)
                .padding(.bottom, editing ? 20 : 28)
                .opacity(spotlit ? Self.spotDim : 1)
                .zIndex(1)
            if !editing {
                let respell = self.respell
                header(respell)
                    .padding(.bottom, respell == nil ? 48 : 30)
                    .transition(.asymmetric(insertion: reduceMotion ? .opacity : AnyTransition(SoftFocus(rise: -8)),
                                            removal: swapOut))
            }
            pageStack(list, index)
                .opacity(spotlit ? Self.spotDim : 1)
                .contentShape(Rectangle())
            .gesture(SidewaysSwipe { dx, vx in
                guard !typingEntry else { return }
                if dx < -40 || vx < -400 { go(1) } else if dx > 40 || vx > 400 { go(-1) }
            })
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: editing ? 0 : Self.barHeight)
        }
        .overlay(alignment: .bottom) {
            let away = editing || typingEntry
            bottomBar(list, index)
                .opacity(away ? 0 : spotlit ? Self.spotDim : 1)
                .allowsHitTesting(!away)
                .accessibilityHidden(away)
                .animation(.strongEaseOut(0.2), value: away)
        }
        .ignoresSafeArea(.keyboard, edges: fieldFocused ? [] : .bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .opacity(swapFade ? 0 : 1)
        .background(CardSurface().ignoresSafeArea())
    }

    private func askAI(_ question: String?) {
        if typingEntry { cancelTyping() }
        dismissKeyboard()
        onAsk(word, question)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func topBar(_ chunk: Chunk) -> some View {
        let canEdit = Self.editable(chunk)
        return HStack {
            ZStack(alignment: .leading) {
                Button { if let onClose { onClose() } else { dismiss() } } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 36, height: 36)
                        .background(Theme.control, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Close")
                .modifier(BarFace(shown: !editing && !typingEntry))
                Button(action: cancelTyping) {
                    barPill("Cancel", ink: .ink, fill: Theme.control)
                }
                .buttonStyle(PressStyle())
                .modifier(BarFace(shown: typingEntry))
            }
            Spacer()
            ZStack(alignment: .trailing) {
                HStack(spacing: 8) {
                    Button { askAI(nil) } label: {
                        AISparkle(size: 19)
                            .frame(width: 36, height: 36)
                            .background(Theme.control, in: Circle())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Ask AI")
                    .accessibilityHint("Closes the page and opens Ask AI about \(word.text)")
                    Button { toggleEditing() } label: {
                        EditIcon()
                            .stroke(style: TrashIcon.style(1.8))
                            .frame(width: 16, height: 16)
                            .foregroundStyle(canEdit ? Color.ink : Color.ink4)
                            .frame(width: 36, height: 36)
                            .background(Theme.control, in: Circle())
                    }
                    .buttonStyle(PressStyle())
                    .disabled(!canEdit)
                    .accessibilityLabel("Edit")
                    .accessibilityHint(canEdit ? "" : "Nothing to edit on this page")
                }
                .modifier(BarFace(shown: !editing && !typingEntry))
                Button { toggleEditing() } label: {
                    barPill("Done", ink: accent.glyph, fill: accent.fill)
                }
                .buttonStyle(PressStyle())
                .modifier(BarFace(shown: editing && !typingEntry))
                Button(action: saveTyping) {
                    barPill("Save", ink: accent.glyph, fill: accent.fill)
                }
                .buttonStyle(PressStyle())
                .modifier(BarFace(shown: typingEntry))
            }
        }
        .animation(.strongEaseOut(0.2), value: editing)
        .animation(.strongEaseOut(0.2), value: typingEntry)
        .overlay {
            if editing {
                BarTitle(text: "Edit")
                    .padding(.horizontal, 92)
                    .transition(swap)
            }
        }
        .animation(Self.move, value: chunk.title)
    }

    private func barPill(_ title: String, ink: Color, fill: Color) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(fill, in: Capsule())
    }

    private func saveTyping() {
        if let kind = entering { addCustom(kind) }
        else if let target = writingInto { addEntry(target) }
        else if let id = rewriting { saveRewrite(id) }
    }

    private func cancelTyping() {
        fieldFocused = false
        withAnimation(Self.change) {
            entering = nil
            writingInto = nil
            rewriting = nil
        }
        draft = ""
        entryDraft = ""
        rewriteDraft = ""
    }

    private static func editable(_ chunk: Chunk) -> Bool {
        switch chunk.kind {
        case .related, .definitions, .usage, .origin: true
        default: false
        }
    }

    private func toggleEditing() {
        guard !swapping else { return }
        toaster.clearUndo()
        entryGroup = nil
        written = [:]
        writtenWords = [:]
        toolsWaiting = []
        if editing {
            fieldFocused = false
            entering = nil
            draft = ""
            writingInto = nil
            entryDraft = ""
            rewriting = nil
            rewriteDraft = ""
            keepSuggestions()
            ai = ai.filter { $0.value == .working }
        } else {
            snapshot = word.curate(tags: pageTags)
        }
        guard editing || reduceMotion else {
            withAnimation(Self.change) { editing.toggle() }
            return
        }
        swapping = true
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        editStill = window?.snapshotView(afterScreenUpdates: false)
        editStillGone = false
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            swapFade = true
            editing.toggle()
        }
        Task { @MainActor in
            await DisplayFrames.wait(4)
            withAnimation(.strongEaseOut(0.12)) { editStillGone = true }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .strongEaseOut(0.25).delay(0.04)) {
                swapFade = false
            }
            try? await Task.sleep(for: .seconds(0.34))
            editStill = nil
            swapping = false
        }
    }

    private var displayWord: String { word.text.capitalizedFirst }

    private func header(_ respell: Respelling?) -> some View {
        VStack(alignment: .leading, spacing: Self.respellGap) {
            wordButton
            if let respell {
                PronunciationLine(respelling: respell, shown: sayShown, playing: playing)
                    .allowsHitTesting(false)
                    .transition(.identity)
            }
        }
        .animation(Self.change, value: respell == nil)
    }

    private var wordButton: some View {
        let wordWidth = Self.width(of: displayWord)
        let fits = headerWidth == 0 || wordWidth + Self.speakerRoom <= headerWidth
        return Button(action: pronounce) {
            Group {
                if fits {
                    HStack(alignment: .firstTextBaseline, spacing: Self.speakerGap) {
                        Text(displayWord).lineLimit(1)
                        speaker
                    }
                } else {
                    TickerWord(text: Text(displayWord), wordWidth: wordWidth, width: headerWidth)
                        .overlay(alignment: Alignment(horizontal: .trailing, vertical: .firstTextBaseline)) { speaker }
                }
            }
            .font(Theme.detailWordFont)
            .tracking(Theme.wordTracking)
            .foregroundStyle(.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(pressedScale: 0.98))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { headerWidth = $0 }
        .accessibilityLabel(word.text)
        .accessibilityHint("Pronounces the word")
        .accessibilityAddTraits(.isHeader)
    }

    private var speaker: some View {
        Image(systemName: "speaker.wave.2.fill")
            .font(.system(size: Self.speakerSize, weight: .semibold))
            .foregroundStyle(.ink3)
            .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing,
                          options: .repeating, isActive: playing)
            .offset(y: -Self.speakerLift)
    }

    private var respell: Respelling? {
        let accent = SpeechAccent.current
        guard let ipa = (details ?? word.details)?.ipa(for: accent) else { return nil }
        return Pronunciation.respell(ipa, accent: accent)
    }

    private static let respellGap: CGFloat = 4

    private static let spotDim: Double = 0.18
    private static let spotHold: Duration = .seconds(1.2)
    private static let respellHold: Duration = .seconds(5)

    private func pronounce() {
        sayRun += 1
        let run = sayRun
        Speaker.say(word.text, onStart: {
            guard run == sayRun else { return }
            sayShown = true
            playing = true
            if respell != nil {
                withAnimation(.strongEaseOut(0.25)) { spotlit = true }
            }
        }, onFinish: {
            guard run == sayRun else { return }
            let after = run + 1
            sayRun = after
            playing = false
            Task { @MainActor in
                try? await Task.sleep(for: Self.spotHold)
                guard after == sayRun else { return }
                withAnimation(.easeInOut(duration: 0.6)) { spotlit = false }
            }
            Task { @MainActor in
                try? await Task.sleep(for: Self.respellHold)
                guard after == sayRun, !UIAccessibility.isVoiceOverRunning else { return }
                sayShown = false
            }
        })
    }

    private static let speakerSize: CGFloat = 24
    private static let speakerLift: CGFloat = {
        let word = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: .bold).capHeight
        let glyph = UIFont.systemFont(ofSize: speakerSize, weight: .semibold).capHeight
        return (word - glyph) / 2
    }()
    private static let speakerGap: CGFloat = {
        let font = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: .bold)
        return ("\u{00A0}\u{00A0}" as NSString).size(withAttributes: [.font: font]).width
    }()
    private static let speakerRoom: CGFloat = {
        let gap = speakerGap
        let glyph = UIImage(systemName: "speaker.wave.2.fill",
                            withConfiguration: UIImage.SymbolConfiguration(pointSize: speakerSize, weight: .semibold))?
            .size.width ?? speakerSize
        return gap + glyph
    }()

    private static func width(of text: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: .bold)
        return ceil((text as NSString).size(withAttributes: [.font: font, .kern: Theme.wordTracking]).width)
    }

    enum Relation { case synonyms, antonyms, roots }

    struct Chunk: Identifiable {
        enum Kind {
            case definitions([String])
            case usage([(index: Int?, text: String)], lettered: Bool)
            case related(similar: [String], opposite: [String])
            case origin(WordOrigin?)
        }
        static let meaningID = "meaning"
        let id: String
        let title: String
        let kind: Kind
        var heading: String? = nil
    }

    private var chunks: [Chunk] {
        let senses = word.shownSenses(tags: pageTags)
        var out: [Chunk] = []
        out.append(Chunk(id: Chunk.meaningID, title: senses.count == 1 ? "Definition" : "Definitions",
                         kind: .definitions(senses.map(\.definition))))
        let examples: [(index: Int?, text: String)]
        if let c = word.curated {
            examples = c.examplesInSenseOrder.map { ex in (index: c.senses.firstIndex { $0.id == ex.senseID }, text: ex.text) }
        } else {
            examples = senses.enumerated().compactMap { i, s in s.examples.first.map { (index: i, text: $0) } }
        }
        out.append(Chunk(id: "usage", title: "Examples", kind: .usage(examples, lettered: senses.count > 1)))
        let byText = savedByText
        let (backSyn, backAnt) = namedByCache
        let synonyms = top(merge(details?.synonyms ?? [], backSyn), saved: byText, always: Set(backSyn.map { $0.lowercased() }))
        let antonyms = top(merge(details?.antonyms ?? [], backAnt), saved: byText, always: Set(backAnt.map { $0.lowercased() }))
        out.append(Chunk(id: "similar", title: "Similar words", kind: .related(similar: synonyms, opposite: antonyms),
                         heading: "Synonyms"))
        out.append(Chunk(id: "origin", title: "Origin", kind: .origin(word.origin)))
        return out
    }

    @ViewBuilder
    private func chunkView(_ chunk: Chunk) -> some View {
        Group {
            switch chunk.kind {
            case .definitions(let defs):
                if editing { definitionsEditor.transition(swap) } else { definitions(defs).transition(swap) }
            case .usage(let examples, let lettered):
                if editing { usageEditor.transition(swap) } else { usage(examples, lettered: lettered).transition(swap) }
            case .related(let similar, let opposite):
                related(similar: similar, opposite: opposite, heading: chunk.heading ?? chunk.title)
            case .origin(let origin):
                originView(origin)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func originView(_ origin: WordOrigin?) -> some View {
        if let origin {
            VStack(alignment: .leading, spacing: editing ? 24 : 40) {
                if editing {
                    editRow(Self.originRowID, Self.originText(origin.text).foregroundStyle(.ink3), grip: false,
                            current: origin.text, remove: "Remove origin",
                            onRemove: { removeOrigin() })
                        .transition(swap)
                } else {
                    Self.originText(origin.text)
                        .font(Theme.detailDefinitionFont)
                        .tracking(Theme.definitionTracking)
                        .foregroundStyle(.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(origin.text.replacingOccurrences(of: "*", with: ""))
                        .transition(swap)
                }
                VStack(alignment: .leading, spacing: 16) {
                    if !origin.relatives.isEmpty {
                        Text("Same root")
                            .font(.system(size: 15))
                            .foregroundStyle(.ink4)
                            .modifier(quiet(typingEntry))
                    }
                    pills(origin.relatives, kind: .roots, emptyNote: false)
                }
            }
        } else if editing {
            VStack(alignment: .leading, spacing: 18) {
                emptyEditNote("No word origin yet.")
                VStack(alignment: .leading, spacing: 10) {
                    if !typingEntry {
                        aiButton(.origin, big: false)
                    }
                    aiError(.origin)
                }
                .padding(.top, 32)
            }
            .transition(swap)
        } else {
            emptyReadingSection("No origin added yet", target: .origin)
                .transition(swap)
        }
    }

    private static func originText(_ text: String) -> Text {
        var out = Text(verbatim: "")
        let parts = text.components(separatedBy: "*")
        let unclosed = parts.count % 2 == 0 ? parts.count - 1 : nil
        for (i, part) in parts.enumerated() where !part.isEmpty {
            var piece = Text(verbatim: part)
            if i % 2 == 1, i != unclosed { piece = piece.foregroundStyle(.ink).fontWeight(.semibold) }
            out = Text("\(out)\(piece)")
        }
        return out
    }

    private func emptyReadingSection(_ note: String, target: AITarget) -> some View {
        let (verb, object, working) = switch target {
        case .definitions: ("Generate", " a definition", "Generating definitions…")
        case .usage: ("Generate", " an example", "Generating examples…")
        case .synonyms: ("Find", " synonyms", "Finding synonyms…")
        case .antonyms: ("Find", " antonyms", "Finding antonyms…")
        case .origin: ("Look up", " its origin", "Looking up its origin…")
        }
        let canAdd = target != .origin
        return InlineGenerate(note: note, state: ai[target] ?? .idle, failure: Self.failure(target),
                              canRetry: !aiSpent.contains(target),
                              verb: verb, object: object, working: working,
                              onAdd: canAdd ? { addOwn(target) } : nil) { writeWithAI(target) }
    }

    private func addOwn(_ target: AITarget) {
        if !editing { toggleEditing() }
        draft = ""
        entryDraft = ""
        rewriting = nil
        entryGroup = nil
        withAnimation(Self.change) {
            switch target {
            case .synonyms: writingInto = nil; entering = .synonyms
            case .antonyms: writingInto = nil; entering = .antonyms
            case .definitions, .usage: entering = nil; writingInto = target
            case .origin: break
            }
        }
        fieldFocused = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if entering != nil || writingInto != nil { fieldFocused = true }
        }
    }

    @ViewBuilder
    private func definitions(_ defs: [String]) -> some View {
        if defs.isEmpty {
            emptyReadingSection("No definitions yet", target: .definitions)
        } else if defs.count == 1 {
            big(defs[0].capitalizedFirst, ink: AnyShapeStyle(.ink3))
        } else {
            VStack(alignment: .leading, spacing: 32) {
                ForEach(Array(defs.enumerated()), id: \.offset) { i, d in
                    Self.lettered(i) {
                        Text(d.capitalizedFirst)
                            .font(Theme.detailDefinitionFont)
                            .tracking(Theme.definitionTracking)
                            .foregroundStyle(.ink3)
                            .minimumScaleFactor(0.6)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(d)
                }
            }
        }
    }

    private static func lettered<Content: View>(_ i: Int, @ViewBuilder _ content: () -> Content) -> some View {
        let markFont = Font.system(size: 15, weight: .regular)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("(m)").font(markFont).hidden()
                .overlay(alignment: .leading) {
                    Text("(\(letter(i)))").font(markFont).foregroundStyle(.ink4).fixedSize()
                }
            content()
        }
    }

    private static func letter(_ i: Int) -> String {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        return String(letters[i % letters.count])
    }

    private func emptySectionNote(_ text: String) -> some View {
        Text(text)
            .font(Theme.detailDefinitionFont)
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.ink5)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func big(_ text: String, ink: AnyShapeStyle = AnyShapeStyle(Color.ink3)) -> some View {
        Text(text)
            .font(Theme.detailDefinitionFont)
            .tracking(Theme.definitionTracking)
            .foregroundStyle(ink)
            .minimumScaleFactor(0.6)
    }

    private func usage(_ examples: [(index: Int?, text: String)], lettered: Bool) -> some View {
        VStack(alignment: .leading, spacing: 32) {
            if examples.isEmpty { emptyReadingSection("No examples yet", target: .usage) }
            ForEach(Array(examples.enumerated()), id: \.offset) { _, ex in
                let quote = Self.highlighting(word.text, in: "“\(ex.text.capitalizedFirst)”")
                let line = quote
                    .font(Theme.detailDefinitionFont)
                    .tracking(Theme.definitionTracking)
                    .foregroundStyle(.ink3)
                    .minimumScaleFactor(0.6)
                    .textRenderer(WordHighlight(fill: Theme.highlight))
                Group {
                    if lettered, let index = ex.index {
                        Self.lettered(index) { line }
                    } else {
                        line
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ex.text)
            }
        }
    }

    static func highlighting(_ word: String, in sentence: String) -> Text {
        let base = word.lowercased()
        var forms = [NSRegularExpression.escapedPattern(for: base) + "(?:s|es|ed|d|ing|ly|ness|er|ers|est)?"]
        if base.hasSuffix("e") {
            forms.append(NSRegularExpression.escapedPattern(for: String(base.dropLast())) + "(?:ing|ed|er|est|ion|ions)")
        }
        if base.hasSuffix("ie") {
            forms.append(NSRegularExpression.escapedPattern(for: String(base.dropLast(2))) + "ying")
        }
        if base.hasSuffix("y") {
            forms.append(NSRegularExpression.escapedPattern(for: String(base.dropLast())) + "(?:ies|ied|ier|iest|ily|iness)")
        }
        guard let regex = try? NSRegularExpression(pattern: "\\b(?:" + forms.joined(separator: "|") + ")\\b",
                                                   options: .caseInsensitive) else {
            return Text(verbatim: sentence)
        }
        var out = Text(verbatim: "")
        var last = sentence.startIndex
        let ns = sentence as NSString
        for match in regex.matches(in: sentence, range: NSRange(location: 0, length: ns.length)) {
            guard let range = Range(match.range, in: sentence) else { continue }
            let hit = Text(verbatim: String(sentence[range]))
                .foregroundStyle(.ink)
                .customAttribute(ExampleWord())
            out = Text("\(out)\(Text(verbatim: String(sentence[last..<range.lowerBound])))\(hit)")
            last = range.upperBound
        }
        return Text("\(out)\(Text(verbatim: String(sentence[last...])))")
    }

    private func related(similar: [String], opposite: [String], heading: String) -> some View {
        VStack(alignment: .leading, spacing: editing ? Self.cardGap : 56) {
            VStack(alignment: .leading, spacing: Self.labelGap) {
                sectionLabel(heading, motif: .synonyms)
                    .modifier(quiet(typingEntry))
                pills(similar, kind: .synonyms)
            }
            .modifier(EditCard(on: editing))
            VStack(alignment: .leading, spacing: Self.labelGap) {
                sectionLabel("Antonyms", motif: .antonyms)
                    .modifier(quiet(typingEntry))
                pills(opposite, kind: .antonyms)
            }
            .modifier(EditCard(on: editing))
        }
    }

    private func pills(_ words: [String], kind: Relation?, emptyNote: Bool = true) -> some View {
        let byText = savedByText
        let hasPills = !words.isEmpty
            || (editing && kind.map { !(suggested[$0] ?? []).isEmpty || entering == $0 } == true)
        return VStack(alignment: .leading, spacing: 16) {
            if hasPills {
            FlowLayout(spacing: 10, lineSpacing: 10) {
                ForEach(words, id: \.self) { w in
                    if editing, let kind {
                        removablePill(w, saved: byText[w.lowercased()] != nil) {
                            removing(w, other: kind == .roots ? nil : byText[w.lowercased()]) { remove(w, from: kind) }
                        }
                        .modifier(quiet(typingEntry))
                    } else if let target = byText[w.lowercased()], !adding.contains(w) {
                        Button { openWord = target } label: {
                            pillLabel(w)
                                .foregroundStyle(.ink)
                                .background(Theme.control, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressStyle(pressedScale: 0.97))
                        .matchedTransitionSource(id: target.text, in: pillZoom) {
                            $0.background(Theme.control).clipShape(RoundedRectangle(cornerRadius: BigPill.height / 2))
                        }
                        .accessibilityHint("Opens \(target.text)")
                        .transition(swap)
                    } else {
                        HoldToAdd(text: w, added: adding.contains(w)) {
                            add(w, to: kind)
                        } onFolded: {
                            folded.insert(w)
                            settle(w)
                        } onTap: {
                            stageKind = kind
                            stagePick = SearchPick(text: w)
                        }
                        .transition(swap)
                    }
                }
                if editing, let kind {
                    ForEach(suggested[kind] ?? [], id: \.self) { w in
                        suggestedPill(w, kind: kind).modifier(quiet(typingEntry))
                    }
                }
                if editing, let kind, entering == kind {
                    newWordPill(kind)
                }
            }
            }
            if editing, let kind, kind != .roots, words.isEmpty, (suggested[kind] ?? []).isEmpty, entering != kind {
                emptyEditNote(kind == .synonyms ? "No synonyms added yet." : "No antonyms added yet.")
            }
            if editing, let kind, !typingEntry {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        if kind != .roots { addPill(kind) }
                        aiPill(kind)
                    }
                    aiError(Self.target(for: kind))
                }
                .padding(.top, kind == .roots && words.isEmpty ? 8 : 24)
                .transition(swap)
            }
            if words.isEmpty && !editing && emptyNote {
                if detailsLoading {
                    PillSkeleton().transition(.opacity)
                } else {
                    let note = kind == .antonyms ? "No antonyms yet" : "No synonyms yet"
                    if let kind {
                        emptyReadingSection(note, target: Self.target(for: kind))
                    } else {
                        emptySectionNote(note + ".")
                    }
                }
            }
        }
    }

    private func pillLabel(_ text: String) -> some View {
        Text(text)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .font(BigPill.wordFont)
            .padding(.horizontal, BigPill.padding)
            .frame(height: BigPill.height)
    }

    private func removablePill(_ text: String, saved: Bool, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(text).lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityHidden(true)
            Button { withAnimation(Self.change) { onRemove() } } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.ink3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(pressedScale: 0.9))
            .padding(.horizontal, -Self.removeSlack)
            .accessibilityLabel("Remove \(text)")
        }
        .font(BigPill.wordFont)
        .foregroundStyle(saved ? Color.ink : Color.ink3)
        .padding(.leading, BigPill.padding)
        .padding(.trailing, 14)
        .frame(height: BigPill.height)
        .background { if saved { Capsule().fill(Theme.cardControl) } }
        .overlay { if !saved { Capsule().strokeBorder(Theme.cardOutline, lineWidth: BigPill.stroke) } }
        .transition(swap)
    }

    private static let removeSlack: CGFloat = {
        let glyph = UIImage(systemName: "xmark",
                            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))?
            .size.width ?? 11
        return (44 - glyph) / 2
    }()

    @ViewBuilder
    private func addPill(_ kind: Relation) -> some View {
        Button {
            draft = ""
            writingInto = nil
            rewriting = nil
            withAnimation(Self.change) { entering = kind }
            fieldFocused = true
        } label: {
            SmallAction(systemImage: "plus", title: "Add")
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(entering == kind)
        .opacity(entering == kind ? 0.4 : 1)
        .transition(soft)
    }

    private func newWordPill(_ kind: Relation) -> some View {
        HStack(spacing: 0) {
            TextField("Add word", text: $draft)
                .font(BigPill.wordFont)
                .foregroundStyle(.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($fieldFocused)
                .onSubmit { addCustom(kind) }
                .fixedSize()
                .frame(minWidth: 70, alignment: .leading)
        }
        .padding(.horizontal, BigPill.padding)
        .frame(height: BigPill.height)
        .overlay { Capsule().strokeBorder(Color.ink4, style: StrokeStyle(lineWidth: BigPill.stroke, dash: [5, 4])) }
        .transition(soft)
    }

    private func remove(_ text: String, from kind: Relation) {
        let key = text.lowercased(), me = word.text.lowercased()
        if kind == .roots {
            guard var o = word.origin else { return }
            o.relatives.removeAll { $0.lowercased() == key }
            withAnimation(Self.change) { word.origin = o }
            try? context.save()
            return
        }
        var d = details ?? WordDetails()
        let (backSyn, backAnt) = namedByCache
        let byText = savedByText
        let shown = kind == .synonyms
            ? top(merge(d.synonyms, backSyn), saved: byText, always: Set(backSyn.map { $0.lowercased() }))
            : top(merge(d.antonyms, backAnt), saved: byText, always: Set(backAnt.map { $0.lowercased() }))
        let keep = shown.filter { $0.lowercased() != key }
        switch kind {
        case .synonyms: d.synonyms = keep
        case .antonyms: d.antonyms = keep
        case .roots: break
        }
        var mine = Set(d.userAdded ?? [])
        mine.remove(key)
        mine.formUnion(keep.map { $0.lowercased() })
        d.userAdded = Array(mine)
        if let other = byText[key], var od = other.details {
            switch kind {
            case .synonyms: od.synonyms.removeAll { $0.lowercased() == me }
            case .antonyms: od.antonyms.removeAll { $0.lowercased() == me }
            case .roots: break
            }
            other.details = od
        }
        withAnimation(Self.change) {
            details = d
            namedByCache = namedBy
        }
        word.details = d
        try? context.save()
    }

    private var editList: Curated { word.curated ?? snapshot ?? word.curate(tags: pageTags) }

    private func mutate(animated: Bool = true, keepUndo: Bool = false, _ change: (inout Curated) -> Void) {
        if !keepUndo { toaster.clearUndo() }
        var c = editList
        change(&c)
        if animated {
            withAnimation(Self.change) { word.curated = c }
        } else {
            word.curated = c
        }
        try? context.save()
    }

    private func removing(_ label: String, other: Word? = nil, _ change: () -> Void) {
        let detailsData = word.detailsData, curatedData = word.curatedData, originData = word.originData
        let otherData = other?.detailsData
        let shown = details
        change()
        removeCount += 1
        let name = label.replacingOccurrences(of: "*", with: "")
        let short = name.count > 24 ? name.prefix(22).trimmingCharacters(in: .whitespaces) + "…" : name
        toaster.show("Removed “\(short)”", undo: {
            withAnimation(Self.change) {
                word.detailsData = detailsData
                word.curatedData = curatedData
                word.originData = originData
                if let other { other.detailsData = otherData }
                details = shown
                namedByCache = namedBy
            }
            try? context.save()
        })
    }

    private func removeOrigin() {
        removing(word.origin?.text ?? "Origin") {
            if rewriting == Self.originRowID { rewriting = nil }
            withAnimation(Self.change) { word.origin = nil }
            try? context.save()
        }
    }

    private func emptyEditNote(_ text: String) -> some View {
        Text(text)
            .font(Self.editFont)
            .foregroundStyle(.ink5)
            .fixedSize(horizontal: false, vertical: true)
            .modifier(quiet(typingEntry))
            .transition(swap)
    }

    private static let editFont = Font.system(size: 18, weight: .medium)

    private func rowIcon<Glyph: Shape>(_ label: String, _ glyph: Glyph, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            glyph
                .stroke(style: TrashIcon.style(1.6))
                .frame(width: 16, height: 16)
                .foregroundStyle(.ink4)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func editRow(_ id: UUID, _ text: Text, letter: Int? = nil, hangs: Bool = false, grip: Bool = true,
                         current: String, remove label: String, onRemove: @escaping () -> Void) -> some View {
        if rewriting == id {
            entryField($rewriteDraft, placeholder: "") { saveRewrite(id) }
                .background { RaisedPlate().padding(.leading, grip ? -32 : -12) }
                .transition(soft)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                let body = text.font(Self.editFont)
                Group {
                    if let letter {
                        Self.lettered(letter) { body }
                    } else if hangs {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("(m)").font(.system(size: 15, weight: .regular)).hidden()
                            body
                        }
                    } else {
                        body
                    }
                }
                .textRenderer(WordHighlight(fill: Theme.highlight, elapsed: written[id] ?? WordHighlight.all,
                                             words: writtenWords[id] ?? []))
                .padding(.top, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 0) {
                    rowIcon("Edit", EditIcon()) { startRewrite(id, current) }
                    rowIcon(label, TrashIcon(), action: onRemove)
                }
                .padding(.leading, -16)
                .opacity(toolsWaiting.contains(id) ? 0 : 1)
                .offset(y: toolsWaiting.contains(id) ? 4 : 0)
                .blur(radius: toolsWaiting.contains(id) ? 2 : 0)
            }
            .transition(soft)
        }
    }

    private func startRewrite(_ id: UUID, _ current: String) {
        writingInto = nil
        entryGroup = nil
        entering = nil
        rewriteDraft = current
        withAnimation(Self.change) { rewriting = id }
        fieldFocused = true
    }

    private func saveRewrite(_ id: UUID) {
        toaster.clearUndo()
        let text = rewriteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        fieldFocused = false
        if id == Self.originRowID {
            if !text.isEmpty, var o = word.origin {
                o.text = text
                withAnimation(Self.change) { word.origin = o }
                try? context.save()
            }
        } else if !text.isEmpty {
            mutate { c in
                if let i = c.senses.firstIndex(where: { $0.id == id }) { c.senses[i].definition = text }
                else if let i = c.examples.firstIndex(where: { $0.id == id }) { c.examples[i].text = text }
            }
        }
        withAnimation(Self.change) { rewriting = nil }
        rewriteDraft = ""
    }

    private func entryField(_ draft: Binding<String>, placeholder: String, onDone: @escaping () -> Void) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(placeholder, text: draft, axis: .vertical)
                .font(Self.editFont)
                .foregroundStyle(.ink)
                .lineLimit(1...6)
                .submitLabel(.done)
                .focused($fieldFocused)
                .onChange(of: draft.wrappedValue) { _, t in
                    guard t.contains("\n") else { return }
                    draft.wrappedValue = t.replacingOccurrences(of: "\n", with: "")
                    onDone()
                }
                .onSubmit(onDone)
                .padding(.vertical, 11)
        }
        .padding(.trailing, 12)
    }

    private var definitionsEditor: some View {
        let c = editList
        return VStack(alignment: .leading, spacing: 18) {
            if c.senses.isEmpty && writingInto != .definitions {
                emptyEditNote("No definitions added yet.")
            }
            ReorderList(items: c.senses, quiet: typingEntry, focus: rewriting, dragging: $reordering, onMove: { from, to in
                mutate(animated: false) { $0.senses.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to) }
            }) { sense in
                editRow(sense.id, Text(sense.definition.capitalizedFirst).foregroundStyle(.ink3),
                        current: sense.definition,
                        remove: "Remove definition",
                        onRemove: { removing(sense.definition) { mutate(keepUndo: true) { $0.removeSense(sense.id) } } })
            }
            entryControls(.definitions, placeholder: "Your definition")
                .padding(.top, 14)
        }
    }

    private var usageEditor: some View {
        let c = editList
        let lettered = c.senses.count > 1
        let groups = c.examples.isEmpty ? []
            : c.exampleGroups().filter { $0.senseID != nil || !$0.examples.isEmpty || c.senses.isEmpty }
        return VStack(alignment: .leading, spacing: 18) {
            if c.examples.isEmpty && writingInto != .usage {
                emptyEditNote("No examples added yet.")
            }
            VStack(alignment: .leading, spacing: 24) {
                ForEach(groups.map { $0.senseID }, id: \.self) { senseID in
                    let group = groups.first { $0.senseID == senseID } ?? (senseID: senseID, examples: [])
                    let at = senseID.flatMap { id in c.senses.firstIndex { $0.id == id } }
                    let letter = lettered ? at : nil
                    VStack(alignment: .leading, spacing: 8) {
                        if !group.examples.isEmpty {
                        ReorderList(items: group.examples, quiet: typingEntry, focus: rewriting, dragging: $reordering,
                                    onMove: { from, to in
                            let id = group.examples[from].id
                            mutate(animated: false) { $0.moveExample(id, toIndexInGroup: to) }
                        }) { ex in
                            let quote = Self.highlighting(word.text, in: "“\(ex.text.capitalizedFirst)”")
                            let first = ex.id == group.examples.first?.id
                            editRow(ex.id, quote.foregroundStyle(.ink3), letter: first ? letter : nil,
                                    hangs: !first && letter != nil,
                                    current: ex.text, remove: "Remove example",
                                    onRemove: {
                                        removing(ex.text) {
                                            mutate(keepUndo: true) { $0.examples.removeAll { $0.id == ex.id } }
                                        }
                                    })
                        }
                        }
                        groupAdd(group.senseID, letter: group.examples.isEmpty ? letter : nil)
                    }
                }
            }
            entryControls(.usage, placeholder: "Your example")
                .padding(.top, 14)
        }
    }

    @ViewBuilder
    private func groupAdd(_ senseID: UUID?, letter: Int?) -> some View {
        if writingInto == .usage && entryGroup == senseID {
            entryField($entryDraft, placeholder: "Your example") { addEntry(.usage) }
                .padding(.leading, 32)
                .background { RaisedPlate() }
                .transition(soft)
        } else if !typingEntry {
            Button {
                entering = nil
                rewriting = nil
                entryDraft = ""
                entryGroup = senseID
                withAnimation(Self.change) { writingInto = .usage }
                fieldFocused = true
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if let letter {
                        Text("(\(Self.letter(letter)))").font(.system(size: 15, weight: .regular))
                    }
                    Text(Image(systemName: "plus")).font(.system(size: 13, weight: .bold))
                    Text("Add")
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.ink4)
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))
            .padding(.leading, 32)
            .accessibilityLabel(letter.map { "Add example for (\(Self.letter($0)))" } ?? "Add example")
            .transition(soft)
        }
    }

    @ViewBuilder
    private func entryControls(_ target: AITarget, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if target == .usage && !editList.examples.isEmpty {
                if !typingEntry {
                    aiButton(target, big: false)
                }
            } else if writingInto == target {
                entryField($entryDraft, placeholder: placeholder) { addEntry(target) }
                .padding(.leading, 32)
                .background { RaisedPlate() }
                .transition(soft)
            } else if !typingEntry {
                HStack(spacing: 8) {
                    Button {
                        entering = nil
                        rewriting = nil
                        entryDraft = ""
                        withAnimation(Self.change) { writingInto = target }
                        fieldFocused = true
                    } label: {
                        SmallAction(systemImage: "plus", title: "Add")
                    }
                    .buttonStyle(PressStyle(pressedScale: 0.97))
                    aiButton(target, big: false)
                }
                .transition(soft)
            }
            aiError(target)
        }
    }

    private func addEntry(_ target: AITarget) {
        toaster.clearUndo()
        let text = entryDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = entryGroup
        entryDraft = ""
        fieldFocused = false
        withAnimation(Self.change) { writingInto = nil }
        entryGroup = nil
        rewriting = nil
        guard !text.isEmpty else { return }
        switch target {
        case .definitions: mutate { $0.senses.append(CuratedSense(partOfSpeech: "", definition: text)) }
        case .usage: mutate { $0.addExample(text, to: group) }
        case .synonyms, .antonyms, .origin: break
        }
    }

    private static func target(for kind: Relation) -> AITarget {
        switch kind {
        case .synonyms: .synonyms
        case .antonyms: .antonyms
        case .roots: .origin
        }
    }

    private func aiPill(_ kind: Relation) -> some View {
        aiButton(Self.target(for: kind), big: false)
    }

    private func aiButton(_ target: AITarget, big: Bool) -> some View {
        let working = ai[target] == .working
        return Button { writeWithAI(target) } label: {
            Group {
                if big {
                    ZStack(alignment: .leading) {
                        let label = working ? "Generating…" : "Generate"
                        Text(label).id(label).transition(soft)
                    }
                    .font(BigPill.font)
                    .foregroundStyle(.ink)
                    .padding(.horizontal, BigPill.padding)
                    .frame(height: BigPill.height)
                    .background(Theme.control, in: Capsule())
                    .contentShape(Capsule())
                } else {
                    SmallAction(systemImage: nil, title: working ? "Generating…" : "Generate")
                }
            }
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(working)
        .animation(.strongEaseOut(0.2), value: working)
        .transition(soft)
    }

    @ViewBuilder
    private func aiError(_ target: AITarget) -> some View {
        if ai[target] == .failed {
            Text(aiSpent.contains(target) ? "\(Self.failure(target))." : "\(Self.failure(target)). Tap Generate to try again.")
                .font(.footnote)
                .foregroundStyle(.ink3)
                .transition(soft)
        }
    }

    private static func failure(_ target: AITarget) -> String {
        switch target {
        case .definitions, .usage: "Couldn’t generate any"
        case .synonyms, .antonyms: "Couldn’t find any"
        case .origin: "Couldn’t find its origin"
        }
    }

    private func writeWithAI(_ target: AITarget) {
        guard ai[target] != .working else { return }
        let retry = ai[target] == .failed
        let selected = Engine.resolve(Engine(rawValue: engineRaw) ?? .automatic, groqKey: groqKey, groqModel: groqModel)
        let cloud = Engine.cloud(groqKey: groqKey, groqModel: groqModel)
        let explainer: any Explainer = (target == .origin || retry) ? (cloud ?? selected) : selected
        let history = details?.etymology?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let retell = target == .origin && retry && !history.isEmpty
        func fail() {
            let spent = target == .origin && (retell || history.isEmpty)
            withAnimation(.strongEaseOut(0.2)) {
                ai[target] = .failed
                if spent { aiSpent.insert(target) }
            }
        }
        guard !(explainer is TemplateExplainer) else { return fail() }
        let term = word.text
        let list = editList
        let definitions = list.senses.map(\.definition)
        let examples = list.examples.map(\.text)
        let synonyms = details?.synonyms ?? [], antonyms = details?.antonyms ?? []
        let (instructions, prompt): (String, String) = switch target {
        case .definitions: (DefinitionPrompt.instructions, DefinitionPrompt.user(word: term, existing: definitions))
        case .usage: (ExamplePrompt.instructions, ExamplePrompt.user(word: term, definitions: definitions, existing: examples))
        case .synonyms: (RelatedPrompt.instructions, RelatedPrompt.user(word: term, opposite: false, existing: synonyms))
        case .antonyms: (RelatedPrompt.instructions, RelatedPrompt.user(word: term, opposite: true, existing: antonyms))
        case .origin: (retell ? OriginPrompt.retellInstructions : OriginPrompt.instructions,
                       OriginPrompt.user(word: term, definitions: definitions, etymology: details?.etymology))
        }
        withAnimation(.strongEaseOut(0.2)) { ai[target] = .working }
        Task {
            var text = ""
            do {
                for try await partial in explainer.respond(instructions: instructions, prompt: prompt) { text = partial }
            } catch { return fail() }
            var added = false
            switch target {
            case .definitions:
                let new = DefinitionPrompt.parse(text, existing: definitions)
                if !new.isEmpty {
                    added = true
                    let senses = new.map { CuratedSense(partOfSpeech: "", definition: $0) }
                    writeIn(senses.map { ($0.id, $0.definition.capitalizedFirst) }) { mutate { c in c.senses += senses } }
                }
            case .usage:
                let new = ExamplePrompt.parse(text, meanings: list.senses.count, existing: examples)
                if !new.isEmpty {
                    added = true
                    let examples = new.map { ex in
                        CuratedExample(text: ex.text, senseID: ex.index.map { list.senses[$0].id })
                    }
                    writeIn(examples.map { ($0.id, "“\($0.text.capitalizedFirst)”") }) { mutate { c in c.examples += examples } }
                }
            case .synonyms, .antonyms:
                let kind: Relation = target == .antonyms ? .antonyms : .synonyms
                let waiting = suggested[kind] ?? []
                let new = RelatedPrompt.parse(text, word: term,
                                              existing: (kind == .antonyms ? antonyms : synonyms) + waiting)
                if !new.isEmpty {
                    added = true
                    if editing { dealIn(new, to: kind) } else { keep(new, in: kind) }
                }
            case .origin:
                if let origin = OriginPrompt.parse(text, word: term) {
                    added = true
                    toaster.clearUndo()
                    withAnimation(Self.change) { word.origin = origin }
                    try? context.save()
                }
            }
            if added {
                withAnimation(.strongEaseOut(0.2)) {
                    ai[target] = .idle
                    aiSpent.remove(target)
                }
            } else { fail() }
        }
    }

    private func writeIn(_ rows: [(id: UUID, text: String)], insert: () -> Void) {
        guard !reduceMotion else { return insert() }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            for row in rows {
                written[row.id] = 0
                writtenWords[row.id] = WordHighlight.wordMap(row.text)
                toolsWaiting.insert(row.id)
            }
        }
        insert()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.15))
            for row in rows {
                let words = (writtenWords[row.id]?.last ?? 0) + 1
                let lastStart = Double(words - 1) * WordHighlight.step
                let total = lastStart + WordHighlight.duration
                withAnimation(.linear(duration: total)) {
                    written[row.id] = total
                } completion: {
                    withTransaction(still) {
                        _ = written.removeValue(forKey: row.id)
                        _ = writtenWords.removeValue(forKey: row.id)
                    }
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(lastStart + WordHighlight.duration * 0.5))
                    withAnimation(.strongEaseOut(0.35)) { _ = toolsWaiting.remove(row.id) }
                }
                try? await Task.sleep(for: .seconds(lastStart + 0.12))
            }
        }
    }

    private func dealIn(_ words: [String], to kind: Relation) {
        guard !reduceMotion else {
            withAnimation(Self.change) { suggested[kind, default: []] += words }
            return
        }
        Task { @MainActor in
            for (i, w) in words.enumerated() {
                if i > 0 { try? await Task.sleep(for: .milliseconds(70)) }
                guard editing else { return }
                withAnimation(Self.move) { suggested[kind, default: []].append(w) }
            }
        }
    }

    private func bottomBar(_ list: [Chunk], _ index: Int) -> some View {
        let nextTitle = list[(index + 1) % list.count].title
        return HStack(spacing: 10) {
                if index > 0 {
                    Button { go(-1) } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.ink)
                            .frame(width: 56, height: 56)
                            .contentShape(Circle())
                    }
                    .buttonStyle(RaisedButtonStyle(shape: Circle()))
                    .accessibilityLabel("Back to \(list[index - 1].title)")
                    .transition(soft)
                }
                Spacer(minLength: 0)
                Button { go(1) } label: {
                    HStack(spacing: 10) {
                        ZStack(alignment: .leading) {
                            ForEach(Array(Set(list.map(\.title))).sorted(), id: \.self) { t in
                                Text(t).hidden()
                            }
                            Text(nextTitle)
                                .id(nextTitle)
                                .transition(soft)
                        }
                        .accessibilityHidden(true)
                        Image(systemName: "chevron.down")
                    }
                    .font(Theme.pillFont)
                    .padding(.horizontal, 22)
                    .foregroundStyle(.ink)
                    .frame(height: 56)
                    .contentShape(Capsule())
                }
                .buttonStyle(RaisedButtonStyle(shape: Capsule()))
                .accessibilityLabel("Next: \(nextTitle)")
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .animation(Self.move, value: index)
    }

    private func page(_ chunk: Chunk, copy: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if case .related = chunk.kind {
                    chunkView(chunk)
                } else {
                    VStack(alignment: .leading, spacing: Self.labelGap) {
                        sectionLabel(chunk.heading ?? chunk.title, motif: Self.motif(for: chunk))
                            .modifier(quiet(typingEntry))
                        chunkView(chunk)
                    }
                    .modifier(EditCard(on: editing))
                }
            }
        }
        .modifier(quiet(typingEntry && typingSection != chunk.id))
        .environment(\.motifActive, motifSection == (copy ? Chunk.loopID : chunk.id))
        .environment(\.motifSkipEntrance, !copy && chunk.id == Chunk.meaningID && landedFromCopy)
        .environment(\.motifStandIn, copy)
        .modifier(Recede(on: !editing, rest: Self.topFade))
    }

    private func sectionLabel(_ text: String, motif: SectionMotif.Kind?) -> some View {
        HStack(spacing: 11) {
            if let motif { SectionMotif(kind: motif, size: 32, grey: editing) }
            Text(text)
                .font(Theme.detailLabelFont)
                .foregroundStyle(.ink2)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private static func motif(for chunk: Chunk) -> SectionMotif.Kind? {
        switch chunk.kind {
        case .definitions: .definitions
        case .usage: .examples
        case .related: .synonyms
        case .origin: .origin
        }
    }

    private static let labelGap: CGFloat = 28
    private static let sectionGap: CGFloat = 88
    private static let cardGap: CGFloat = 48
    private static let topFade: CGFloat = 32
    private static let bottomFade: CGFloat = 108
    private static let editBottomFade: CGFloat = 48
    private static let barHeight: CGFloat = 76
    private var bottomFadeHeight: CGFloat { editing ? Self.editBottomFade : Self.bottomFade }
    private static let peek: CGFloat = 54

    private func pageStack(_ list: [Chunk], _ index: Int) -> some View {
        let shortest = editing ? 0 : max(0, viewport - Self.topFade - Self.peek - Self.sectionGap)
        let last = max(0, viewport - Self.topFade - bottomFadeHeight)
        let loops = !editing && list.count > 1
        return ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: editing ? Self.cardGap : Self.sectionGap) {
                ForEach(list) { chunk in
                    let isLast = chunk.id == list.last?.id
                    page(chunk)
                        .frame(maxWidth: .infinity, minHeight: isLast && !loops ? last : shortest,
                               alignment: .topLeading)
                        .id(chunk.id)
                }
                if loops, let first = list.first {
                    page(first, copy: true)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: last, maxHeight: last, alignment: .topLeading)
                        .id(Chunk.loopID)
                        .accessibilityHidden(true)
                }
            }
            .scrollTargetLayout()
        }
        .onScrollPhaseChange { _, phase in
            scrollIdle = phase == .idle
            if scrollIdle { landLoop() }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
            if h.isFinite, abs(h - viewport) > 0.5 { viewport = h }
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(reordering)
        .scrollClipDisabled()
        .scrollPosition(id: Binding(get: { currentID }, set: { if let id = $0 { currentID = id } }),
                        anchor: .top)
        .contentMargins(.top, Self.topFade, for: .scrollContent)
        .contentMargins(.bottom, bottomFadeHeight, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { y in
            if y.isFinite, abs(y - scrollTop) > 0.5 { scrollTop = y }
        }
        .mask {
            PageFadeMask(editing: editing ? 1 : 0, topFade: Self.topFade, reachUp: max(0, scrollTop),
                         bottomFade: Self.bottomFade, editBottomFade: Self.editBottomFade,
                         reachDown: homeIndicator, readingReachDown: Self.barHeight + homeIndicator)
        }
        .padding(.top, -Self.topFade)
    }

    private var homeIndicator: CGFloat { keyWindow?.safeAreaInsets.bottom ?? 0 }

    private var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }

    private func go(_ delta: Int) {
        guard !looping else { return }
        let list = chunks
        let index = list.firstIndex { $0.id == currentID } ?? 0
        if delta == 1, index == list.count - 1, list.count > 1, !editing, let first = list.first {
            if typingEntry { cancelTyping() }
            guard !reduceMotion else {
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) { currentID = first.id }
                return
            }
            looping = true
            withAnimation(Self.move) {
                currentID = Chunk.loopID
            } completion: {
                looping = false
                landLoop()
            }
            return
        }
        var next = index + delta
        if next == list.count, list.count > 1 { next = 0 }
        guard list.indices.contains(next), next != index else { return }
        if typingEntry { cancelTyping() }
        let id = list[next].id
        if reduceMotion {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { currentID = id }
        } else {
            withAnimation(Self.move) { currentID = id }
        }
    }

    private func landLoop() {
        guard currentID == Chunk.loopID, !looping, scrollIdle, let first = chunks.first else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            landedFromCopy = true
            currentID = first.id
        }
    }

    private var savedByText: [String: Word] {
        Dictionary(saved.map { ($0.text.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
    }

    private func top(_ words: [String], saved: [String: Word], always: Set<String> = []) -> [String] {
        let me = word.text.lowercased()
        let mine = Set(details?.userAdded ?? [])
        var plain = 0
        return words.filter { w in
            let key = w.lowercased()
            guard key != me else { return false }
            if mine.contains(key) { return true }
            plain += 1
            return plain <= Self.shownRelations || always.contains(key)
        }
    }

    private var namedBy: (synonyms: [String], antonyms: [String]) {
        let me = word.text.lowercased()
        var syn: [String] = [], ant: [String] = []
        for other in saved where other.text.lowercased() != me {
            guard let d = other.details else { continue }
            if d.synonyms.contains(where: { $0.lowercased() == me }) { syn.append(other.text) }
            if d.antonyms.contains(where: { $0.lowercased() == me }) { ant.append(other.text) }
        }
        return (syn, ant)
    }

    private func merge(_ list: [String], _ more: [String]) -> [String] {
        var out = list
        for w in more where !out.contains(where: { $0.lowercased() == w.lowercased() }) { out.append(w) }
        return out
    }

    private func keepSuggestions() {
        guard suggested.values.contains(where: { !$0.isEmpty }) else { suggested = [:]; return }
        let waiting = suggested
        withAnimation(Self.change) { suggested = [:] }
        for (kind, words) in waiting where !words.isEmpty { keep(words, in: kind) }
    }

    private func keep(_ words: [String], in kind: Relation) {
        toaster.clearUndo()
        if kind == .roots {
            guard var o = word.origin else { return }
            for w in words where !o.relatives.contains(where: { $0.lowercased() == w.lowercased() }) {
                o.relatives.append(w)
            }
            withAnimation(Self.change) { word.origin = o }
            try? context.save()
            return
        }
        var d = details ?? WordDetails()
        var mine = d.userAdded ?? []
        for w in words {
            let key = w.lowercased()
            switch kind {
            case .synonyms: if !d.synonyms.contains(where: { $0.lowercased() == key }) { d.synonyms.append(w) }
            case .antonyms: if !d.antonyms.contains(where: { $0.lowercased() == key }) { d.antonyms.append(w) }
            case .roots: break
            }
            if !mine.contains(key) { mine.append(key) }
        }
        d.userAdded = mine
        withAnimation(Self.change) { details = d }
        word.details = d
        try? context.save()
    }

    private func suggestedPill(_ text: String, kind: Relation) -> some View {
        Button {
            withAnimation(Self.change) { suggested[kind]?.removeAll { $0 == text } }
        } label: {
            HStack(spacing: 6) {
                AISparkle(size: 14, muted: true)
                Text(text).lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.ink3)
            }
            .font(BigPill.wordFont)
            .foregroundStyle(.ink)
            .padding(.leading, BigPill.iconLead)
            .padding(.trailing, 14)
            .frame(height: BigPill.height)
            .background(Color.ink.opacity(0.05), in: Capsule())
            .overlay { Capsule().strokeBorder(Theme.cardOutline, lineWidth: BigPill.stroke) }
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .accessibilityLabel("\(text), suggested by AI")
        .accessibilityHint("Removes the suggestion")
        .transition(swap)
    }

    private func addCustom(_ kind: Relation) {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        defer { draft = ""; fieldFocused = false; withAnimation(Self.change) { entering = nil } }
        guard !text.isEmpty, text.lowercased() != word.text.lowercased() else { return }
        toaster.clearUndo()
        if kind == .roots { return keep([text], in: .roots) }
        var d = details ?? WordDetails()
        switch kind {
        case .synonyms:
            d.synonyms.removeAll { $0.lowercased() == text.lowercased() }
            d.synonyms.append(text)
        case .antonyms:
            d.antonyms.removeAll { $0.lowercased() == text.lowercased() }
            d.antonyms.append(text)
        case .roots: break
        }
        var mine = d.userAdded ?? []
        if !mine.contains(text.lowercased()) { mine.append(text.lowercased()) }
        d.userAdded = mine
        withAnimation(Self.change) { details = d }
        word.details = d
        try? context.save()
    }

    private func settle(_ w: String) {
        guard folded.contains(w), savedByText[w.lowercased()] != nil else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            adding.remove(w)
            folded.remove(w)
        }
    }

    private func add(_ text: String, to kind: Relation?) {
        guard !adding.contains(text) else { return }
        adding.insert(text)
        savedCount += 1
        toaster.show("Word added")
        Task {
            do {
                let entry = try await Wiktionary.resolve(text)
                commit(text, as: entry.headword, kind: kind, senses: entry.senses, details: entry.details)
            } catch {
                withAnimation(Self.change) {
                    _ = adding.remove(text)
                    _ = folded.remove(text)
                }
                failCount += 1
                toaster.show("Couldn't add “\(text)”")
            }
        }
    }

    private func link(_ added: Word, kind: Relation?) {
        toaster.clearUndo()
        var back = added.details ?? WordDetails()
        let me = word.text, key = word.text.lowercased()
        var linksBack = false
        switch kind {
        case .synonyms:
            if !back.synonyms.contains(where: { $0.lowercased() == key }) { back.synonyms.insert(me, at: 0) }
            linksBack = true
        case .antonyms:
            if !back.antonyms.contains(where: { $0.lowercased() == key }) { back.antonyms.insert(me, at: 0) }
            linksBack = true
        default: break
        }
        if linksBack {
            var mine = back.userAdded ?? []
            if !mine.contains(key) { mine.append(key) }
            back.userAdded = mine
            added.details = back
        }
        if !word.linked.contains(where: { $0 === added }) { word.linksOut.append(added) }
    }

    private func commit(_ pill: String, as target: String, kind: Relation?, senses: [Sense],
                        details new: WordDetails?) {
        let existing = saved.first { $0.text.lowercased() == target.lowercased() }
        let added = existing ?? Word(text: target, senses: senses)
        if existing == nil, let new { added.details = new }
        withAnimation(Self.change) {
            if existing == nil { context.insert(added) }
            link(added, kind: kind)
            if target.lowercased() != pill.lowercased(), var d = details {
                func swap(_ list: [String]) -> [String] {
                    var out: [String] = []
                    for w in list {
                        let next = w.lowercased() == pill.lowercased() ? target : w
                        if !out.contains(where: { $0.lowercased() == next.lowercased() }) { out.append(next) }
                    }
                    return out
                }
                d.synonyms = swap(d.synonyms)
                d.antonyms = swap(d.antonyms)
                details = d
                word.details = d
                adding.remove(pill)
                folded.remove(pill)
                adding.insert(target)
                folded.insert(target)
            }
        }
        do {
            try context.save()
        } catch {
            withAnimation(Self.change) {
                adding.remove(pill)
                folded.remove(pill)
            }
            failCount += 1
            toaster.show("Couldn't add “\(pill)”")
        }
        settle(target)
    }

    private func loadDetails() async {
        defer { ranked = SenseRanker.rank(word.senses, tags: pageTags) }
        if let saved = word.details, saved.senseTags != nil {
            details = saved
            pageTags = saved.senseTags
            return
        }
        details = word.details
        detailsLoading = true
        defer { detailsLoading = false }
        guard let fetched = try? await Wiktionary.details(for: word.text) else {
            withAnimation(Self.change) { detailsLoading = false }
            return
        }
        withAnimation(Self.change) { details = fetched }
        if word.shownSenses(tags: fetched.senseTags).map(\.definition)
            == word.shownSenses(tags: pageTags).map(\.definition) {
            pageTags = fetched.senseTags
        }
        word.details = fetched
        try? context.save()
    }
}


private struct TickerWord: View {
    let text: Text
    let wordWidth: CGFloat
    let width: CGFloat
    @State private var atEnd = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageObscured) private var obscured

    private static let speakerSpace: CGFloat = 40
    private static func glide(_ d: Double) -> Animation { .timingCurve(0.45, 0, 0.55, 1, duration: d) }

    private var travel: CGFloat { max(0, wordWidth - (width - 50)) }

    var body: some View {
        text
            .lineLimit(1)
            .fixedSize()
            .offset(x: atEnd ? -travel : 0)
            .frame(width: width, alignment: .leading)
            .clipped()
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 36)
                    Color.black.frame(width: fill)
                }
                .offset(x: atEnd ? 0 : -36)
                .frame(width: width, alignment: .leading)
            }
            .mask {
                HStack(spacing: 0) {
                    Color.black.frame(width: fill)
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 80)
                }
                .scaleEffect(x: atEnd ? 0.1 : 1, anchor: .trailing)
                .frame(width: max(0, width - Self.speakerSpace), alignment: .trailing)
                .frame(width: width, alignment: .leading)
            }
            .onChange(of: travel) { atEnd = false }
            .task(id: Run(travel: travel, paused: obscured)) {
                guard !reduceMotion, travel > 0 else {
                    atEnd = false
                    return
                }
                guard !obscured else { return }
                while !Task.isCancelled {
                    if !atEnd {
                        try? await Task.sleep(for: .seconds(5))
                        guard !Task.isCancelled else { return }
                        withAnimation(Self.glide(3)) { atEnd = true }
                        try? await Task.sleep(for: .seconds(3))
                    }
                    try? await Task.sleep(for: .seconds(3.4))
                    guard !Task.isCancelled else { return }
                    withAnimation(Self.glide(2.6)) { atEnd = false }
                    try? await Task.sleep(for: .seconds(2.6))
                }
            }
    }

    private struct Run: Hashable {
        let travel: CGFloat
        let paused: Bool
    }

    private var fill: CGFloat { max(width, 1) * 10 }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat? = nil
    private var rowGap: CGFloat { lineSpacing ?? spacing }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + rowGap * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.items {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                  proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + rowGap
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].items.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append(i)
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.items.isEmpty }
    }
}

private struct BarTitle: View {
    let text: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            line
            line
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
                .mask {
                    HStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 28)
                    }
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }

    private var line: some View {
        Text(text)
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(.ink)
            .lineLimit(1)
            .fixedSize()
    }
}

nonisolated struct ExampleWord: TextAttribute {}

private struct WordHighlight: TextRenderer {
    let fill: Color
    var elapsed: Double = all
    var words: [Int] = []
    static let all: Double = 1_000_000
    static let step: Double = 0.02
    static let duration: Double = StreamingAnswer.duration
    private static let rise: CGFloat = 6
    private static let outset: CGFloat = 4

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    var displayPadding: EdgeInsets {
        EdgeInsets(top: 6, leading: Self.outset + 6, bottom: Self.rise + 6, trailing: Self.outset + 6)
    }

    static func wordMap(_ text: String) -> [Int] {
        var map: [Int] = [], word = 0, afterSpace = false
        for ch in text {
            if !ch.isWhitespace, afterSpace { word += 1 }
            afterSpace = ch.isWhitespace
            map.append(word)
        }
        return map
    }

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        let streaming = elapsed < Self.all
        var index = 0
        for line in layout {
            for run in line {
                if run[ExampleWord.self] != nil {
                    let p = streaming ? progress(index) : 1
                    if p > 0 {
                        var c = ctx
                        c.opacity = p
                        let r = run.typographicBounds.rect.insetBy(dx: -Self.outset, dy: 0)
                        c.fill(Path(roundedRect: r, cornerRadius: 7, style: .continuous), with: .color(fill))
                    }
                }
                index += run.count
            }
        }
        guard streaming else {
            for line in layout { ctx.draw(line) }
            return
        }
        index = 0
        for line in layout {
            for run in line {
                for glyph in run {
                    let p = progress(index)
                    index += 1
                    guard p > 0 else { continue }
                    var c = ctx
                    if p < 1 {
                        c.opacity = p
                        c.translateBy(x: 0, y: (1 - p) * Self.rise)
                        c.addFilter(.blur(radius: (1 - p) * 5))
                    }
                    c.draw(glyph)
                }
            }
        }
    }

    private func progress(_ i: Int) -> Double {
        let word = words.isEmpty ? 0 : words[min(i, words.count - 1)]
        let t = min(max((elapsed - Double(word) * Self.step) / Self.duration, 0), 1)
        return 1 - pow(1 - t, 3)
    }
}

private struct HoldToAdd: View {
    let text: String
    let added: Bool
    let onAdd: () -> Void
    let onFolded: () -> Void
    let onTap: () -> Void

    @State private var progress: CGFloat = 0
    @State private var pressing = false
    @State private var holding = false
    @State private var holdStart: Task<Void, Never>?
    @State private var completed = false
    @State private var pressStart = Date.distantPast
    @State private var ticking = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let hold = 1.0
    private static let tapGrace = 0.15
    private static let tickFor = 0.6
    private static let fold = Animation.spring(duration: 0.3, bounce: 0)
    private static let tickIn = Animation.spring(duration: 0.35, bounce: 0.2)
    private static let button: CGFloat = 28

    private var filled: Bool { added && !ticking }
    private var mark: AddMark { completed ? .tick : holding && !added ? .gone : .plus }

    var body: some View {
        let showButton = !filled
        HStack(spacing: showButton ? 8 : 0) {
            addButton
                .frame(width: showButton ? Self.button : 0, alignment: .leading)
                .scaleEffect(showButton || reduceMotion ? 1 : 0.4)
                .opacity(showButton ? 1 : 0)
                .blur(radius: showButton || reduceMotion ? 0 : 2)
            Text(text).lineLimit(1).minimumScaleFactor(0.7)
        }
        .font(BigPill.wordFont)
        .foregroundStyle(filled ? Color.ink : Color.ink3)
        .padding(.leading, showButton ? (BigPill.height - Self.button) / 2 : BigPill.padding)
        .padding(.trailing, BigPill.padding)
        .frame(height: BigPill.height)
        .background(filled ? Theme.control : Theme.quietControl, in: Capsule())
        .contentShape(Capsule())
        .scaleEffect(pressing ? 0.97 : 1, anchor: .leading)
        .animation(pressing ? .spring(duration: 0.12, bounce: 0) : .spring(duration: 0.2, bounce: 0), value: pressing)
        .onTapGesture {
            guard !added, !completed else { return }
            onTap()
        }
        .onLongPressGesture(minimumDuration: Self.hold, maximumDistance: 12) {
            guard !added, !completed else { return }
            complete()
        } onPressingChanged: { isDown in
            guard !added, !completed else { pressing = false; return }
            pressing = isDown
            if isDown {
                pressStart = .now
                holdStart?.cancel()
                holdStart = Task {
                    try? await Task.sleep(for: .seconds(Self.tapGrace))
                    guard !Task.isCancelled, pressing, !completed else { return }
                    holding = true
                    withAnimation(.linear(duration: Self.hold - Self.tapGrace)) { progress = 1 }
                    FillHaptics.shared.start(duration: Self.hold - Self.tapGrace)
                }
            } else {
                holdStart?.cancel()
                holding = false
                FillHaptics.shared.stop()
                if Date.now.timeIntervalSince(pressStart) >= Self.hold - 0.05 {
                    complete()
                } else {
                    withAnimation(.strongEaseOut(0.2)) { progress = 0 }
                }
            }
        }
        .onChange(of: added) { _, now in
            guard !now else { return }
            withAnimation(.strongEaseOut(0.2)) {
                completed = false
                ticking = false
                progress = 0
            }
        }
        .onDisappear {
            holdStart?.cancel()
            if pressing { FillHaptics.shared.stop() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(text), not in your Vocab")
        .accessibilityHint(added ? "" : "Hold to add to Vocab")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Add to Vocab") { if !added && !completed { complete() } }
    }

    private func complete() {
        guard !completed else { return }
        completed = true
        ticking = true
        pressing = false
        holding = false
        holdStart?.cancel()
        progress = 1
        onAdd()
        Task {
            try? await Task.sleep(for: .seconds(Self.tickFor))
            guard completed else { return }
            withAnimation(Self.fold) { ticking = false } completion: { onFolded() }
        }
    }

    private var morphed: Bool { (holding && !added) || completed }
    private var glyphInk: Color { completed ? Self.mintTick : Color.ink }

    private static let mint = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0x1B / 255, green: 0x44 / 255, blue: 0x29 / 255, alpha: 1)
        : UIColor(red: 0xCF / 255, green: 0xF2 / 255, blue: 0xD9 / 255, alpha: 1) })
    private static let mintTick = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0x5E / 255, green: 0xE0 / 255, blue: 0x8A / 255, alpha: 1)
        : UIColor(red: 0x12 / 255, green: 0x81 / 255, blue: 0x3A / 255, alpha: 1) })

    private var addButton: some View {
        ZStack {
            RaisedFace(shape: Circle(), down: pressing)
                .opacity(morphed ? 0 : 1)
                .scaleEffect(morphed && !reduceMotion ? 0.9 : 1)
            RaisedRing(progress: progress)
                .opacity(morphed && !completed ? 1 : 0)
            RaisedKey(fill: Self.mint)
                .opacity(completed ? 1 : 0)
                .scaleEffect(completed || reduceMotion ? 1 : 0.6)
                .animation(reduceMotion ? .strongEaseOut(0.2) : Self.tickIn, value: completed)
            glyph
                .frame(width: completed ? 13 : 11, height: completed ? 13 : 11)
        }
        .animation(.strongEaseOut(0.2), value: morphed)
        .animation(.strongEaseOut(0.15), value: completed)
        .frame(width: Self.button, height: Self.button)
    }

    @ViewBuilder
    private var glyph: some View {
        let style = StrokeStyle(lineWidth: completed ? 2.8 : 2.2, lineCap: .round, lineJoin: .round)
        if reduceMotion {
            ZStack {
                MorphGlyph(lines: AddMark.plus.lines).stroke(glyphInk, style: style).opacity(mark == .plus ? 1 : 0)
                MorphGlyph(lines: AddMark.tick.lines).stroke(glyphInk, style: style).opacity(mark == .tick ? 1 : 0)
            }
            .animation(.strongEaseOut(0.2), value: mark)
        } else {
            MorphGlyph(lines: mark.lines)
                .stroke(glyphInk, style: style)
                .animation(mark == .tick ? Self.tickIn : .strongEaseOut(0.2), value: mark)
                .opacity(mark == .gone ? 0 : 1)
                .animation(.strongEaseOut(0.15), value: mark)
        }
    }
}

extension WordDetailView.Chunk {
    static let loopID = "loop"
}

private struct RaisedRing: View {
    var progress: CGFloat
    @Environment(\.colorScheme) private var scheme

    private static let width: CGFloat = 4

    var body: some View {
        let dark = scheme == .dark
        let ring = Circle().inset(by: Self.width / 2)
        ZStack {
            ring.stroke(LinearGradient(colors: [Color(white: dark ? 0.23 : 1), Color(white: dark ? 0.17 : 0.945)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: Self.width)
            ring.rotation(.degrees(-90))
                .trim(from: 0, to: progress)
                .stroke(Color(.systemOrange).gradient, style: StrokeStyle(lineWidth: Self.width, lineCap: .round))
            Circle().strokeBorder(dark ? Color.white.opacity(0.07) : Color.black.opacity(0.14), lineWidth: 0.5)
            Circle().inset(by: Self.width)
                .stroke(dark ? Color.white.opacity(0.07) : Color.black.opacity(0.1), lineWidth: 0.5)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(dark ? 0.35 : 0.08), radius: 0.5, y: 1)
        .shadow(color: .black.opacity(dark ? 0.28 : 0.064), radius: 1.5, y: 2)
    }
}

private struct RaisedKey: View {
    let fill: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        Circle().fill(fill.gradient)
            .overlay {
                Circle().strokeBorder(LinearGradient(colors: [.white.opacity(dark ? 0.25 : 0.45), .clear, .black.opacity(0.18)],
                                                     startPoint: .top, endPoint: .bottom),
                                      lineWidth: 1)
            }
            .overlay { Circle().strokeBorder(.black.opacity(dark ? 0.3 : 0.12), lineWidth: 0.5) }
            .shadow(color: .black.opacity(dark ? 0.4 : 0.14), radius: 0.5, y: 1)
            .shadow(color: .black.opacity(dark ? 0.35 : 0.1), radius: 1.5, y: 2)
    }
}

private enum AddMark: Equatable {
    case plus, gone, tick
    var lines: GlyphLines {
        switch self {
        case .plus: .plus
        case .gone: .centre
        case .tick: .tick
        }
    }
}

nonisolated private struct MorphGlyph: Shape {
    var lines: GlyphLines
    var animatableData: GlyphLines {
        get { lines }
        set { lines = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let v = lines.v
        func p(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(v[0], v[1])); path.addLine(to: p(v[2], v[3]))
        path.move(to: p(v[4], v[5])); path.addLine(to: p(v[6], v[7]))
        return path
    }
}

nonisolated struct GlyphLines: VectorArithmetic {
    var v: SIMD8<Double>

    static let plus = GlyphLines(v: [0.5, 0, 0.5, 1, 0, 0.5, 1, 0.5])
    static let centre = GlyphLines(v: SIMD8(repeating: 0.5))
    static let tick = GlyphLines(v: [0.02, 0.55, 0.36, 0.88, 0.36, 0.88, 1, 0.14])

    static var zero: GlyphLines { GlyphLines(v: .zero) }
    static func + (a: GlyphLines, b: GlyphLines) -> GlyphLines { GlyphLines(v: a.v + b.v) }
    static func - (a: GlyphLines, b: GlyphLines) -> GlyphLines { GlyphLines(v: a.v - b.v) }
    mutating func scale(by rhs: Double) { v *= rhs }
    var magnitudeSquared: Double { (v * v).sum() }
}

private struct BarFace: ViewModifier {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 2)
            .scaleEffect(shown || reduceMotion ? 1 : 0.96)
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
    }
}

private struct Quieted: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        content
            .opacity(on ? WordDetailView.dim : 1)
            .allowsHitTesting(!on)
            .animation(.strongEaseOut(0.2), value: on)
    }
}

private struct InlineGenerate: View {
    let note: String
    let state: WordDetailView.AIState
    var failure = "Couldn’t generate any"
    var canRetry = true
    var verb = "Generate"
    var object = " an example"
    var working = "Generating examples…"
    var onAdd: (() -> Void)?
    let onGenerate: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    private static let scheme = "vocab-inline"

    var body: some View {
        let working = state == .working
        sentence(working: working)
            .font(Theme.detailDefinitionFont)
            .tracking(Theme.definitionTracking)
            .tint(.inkAction)
            .fixedSize(horizontal: false, vertical: true)
            .textRenderer(InlineActions(opacity: dim ? 0.4 : 1))
            .contentTransition(.opacity)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == Self.scheme else { return .systemAction }
                switch url.host() {
                case "generate": onGenerate()
                case "add": onAdd?()
                default: break
                }
                return .handled
            })
            .accessibilityActions {
                if !working && (state != .failed || canRetry) {
                    Button("\(verb) with AI", action: onGenerate)
                }
                if !working, let onAdd { Button("Add your own", action: onAdd) }
            }
            .task(id: working) {
                guard working, !reduceMotion else {
                    if dim { withAnimation(.easeOut(duration: 0.2)) { dim = false } }
                    return
                }
                while !Task.isCancelled {
                    withAnimation(.easeInOut(duration: 0.7)) { dim.toggle() }
                    try? await Task.sleep(for: .seconds(0.7))
                }
            }
    }

    private func sentence(working: Bool) -> Text {
        if working {
            return Text(verbatim: self.working).foregroundStyle(.inkAction).customAttribute(PulsingRun())
        }
        let addTail = onAdd == nil ? [] : [plain(" or "), action("add", "add"), plain(" your own")]
        guard state == .failed else {
            return join([plain("\(note). "), action(verb, "generate"), plain(object)] + addTail)
        }
        if canRetry {
            return join([plain("\(failure). "), action("Try again", "generate")] + addTail + [plain(".")])
        }
        if onAdd != nil {
            return join([plain("\(failure). "), action("Add", "add"), plain(" your own.")])
        }
        return plain("\(failure).")
    }

    private func plain(_ s: String) -> Text { Text(verbatim: s).foregroundStyle(.ink5) }

    private func action(_ s: String, _ host: String) -> Text {
        var run = AttributedString(s)
        run.link = URL(string: "\(Self.scheme)://\(host)")
        return Text(run).customAttribute(DashedRun())
    }

    private func join(_ parts: [Text]) -> Text {
        parts.dropFirst().reduce(parts.first ?? Text(verbatim: "")) { Text("\($0)\($1)") }
    }
}

private struct PulsingRun: TextAttribute {}

private struct DashedRun: TextAttribute {}

private struct InlineActions: TextRenderer {
    var opacity: Double

    var animatableData: Double {
        get { opacity }
        set { opacity = newValue }
    }

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        for line in layout {
            for run in line {
                if run[PulsingRun.self] != nil {
                    var c = ctx
                    c.opacity = opacity
                    c.draw(run)
                } else {
                    ctx.draw(run)
                }
                if run[DashedRun.self] != nil {
                    let b = run.typographicBounds
                    let y = b.origin.y + 4.5
                    var dash = Path()
                    dash.move(to: CGPoint(x: b.rect.minX, y: y))
                    dash.addLine(to: CGPoint(x: b.rect.maxX, y: y))
                    ctx.stroke(dash, with: .color(.ink5), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
        }
    }
}

private struct SmallAction: View {
    let systemImage: String?
    let title: String
    var pulsing = false
    var tint: Color? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint ?? .ink)
                    .symbolEffect(.pulse, isActive: pulsing)
            }
            ZStack(alignment: .leading) {
                Text(title).id(title)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
            }
        }
        .font(.system(size: 17, weight: .semibold))
        .foregroundStyle(.ink)
        .padding(.leading, systemImage == nil ? 18 : 16)
        .padding(.trailing, 18)
        .frame(height: 44)
        .background(Theme.cardControl, in: Capsule())
        .contentShape(Capsule())
    }
}

private struct Recede: ViewModifier {
    let on: Bool
    let rest: CGFloat

    func body(content: Content) -> some View {
        let on = on, rest = rest
        return content.visualEffect { c, proxy in
            let below = on ? proxy.frame(in: .scrollView).minY - rest - 60 : 0
            let t = min(1, max(0, below / 240))
            let e = t * t * (3 - 2 * t)
            return c.opacity(1 - 0.8 * e)
        }
    }
}

private struct SoftFocus: Transition {
    var rise: CGFloat = 0

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .blur(radius: phase.isIdentity ? 0 : 2)
            .offset(y: phase == .willAppear ? rise : 0)
    }
}

private struct PageFadeMask: View, Animatable {
    var editing: Double
    let topFade: CGFloat
    let reachUp: CGFloat
    let bottomFade: CGFloat
    let editBottomFade: CGFloat
    let reachDown: CGFloat
    let readingReachDown: CGFloat

    var animatableData: Double {
        get { editing }
        set { editing = newValue }
    }

    var body: some View {
        let m = editing
        let up = reachUp * m, down = readingReachDown * (1 - m) + reachDown * m
        let readingHeight = bottomFade + readingReachDown
        let solid = Double(0.2 * bottomFade / max(readingHeight, 1))
        VStack(spacing: 0) {
            LinearGradient(stops: Self.stops(m, Self.readingTop, Self.editingTop), startPoint: .top, endPoint: .bottom)
                .frame(height: topFade + up)
            Rectangle()
            LinearGradient(stops: Self.stops(m, { Self.readingBottom($0, solid: solid) }, Self.editingBottom),
                           startPoint: .top, endPoint: .bottom)
                .frame(height: readingHeight * (1 - m) + (editBottomFade + reachDown) * m)
        }
        .padding(.horizontal, -32)
        .padding(.top, -up)
        .padding(.bottom, -down)
    }

    private static func stops(_ m: Double, _ reading: (Double) -> Double, _ editing: (Double) -> Double) -> [Gradient.Stop] {
        (0...20).map { i in
            let t = Double(i) / 20
            let a = reading(t) + (editing(t) - reading(t)) * m
            return .init(color: .black.opacity(a), location: t)
        }
    }

    private static func edge(_ s: Double, peak: Double, curve: Double) -> Double { 1 - pow(s, curve) * peak }
    private static func fromTop(_ t: Double) -> Double { (1 - t) * (1 - t) * (1 + 2 * t) }
    private static func fromBottom(_ t: Double) -> Double { t * t * (3 - 2 * t) }

    private static func readingTop(_ t: Double) -> Double { edge(fromTop(t), peak: 1, curve: 2) }
    private static func editingTop(_ t: Double) -> Double { edge(fromTop(t), peak: 0.82, curve: 1.6) }
    private static func readingBottom(_ t: Double, solid: Double) -> Double {
        if t <= solid { return 1 }
        let s = (t - solid) / (1 - solid)
        return 1 - pow(fromBottom(s), 0.7) * 0.95
    }
    private static func editingBottom(_ t: Double) -> Double { edge(fromBottom(t), peak: 0.6, curve: 2) }
}

private struct EditCard: ViewModifier {
    let on: Bool
    private static let inset: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, on ? Self.inset : 0)
            .padding(.top, on ? 22 : 0)
            .padding(.bottom, on ? 16 : 0)
            .frame(minHeight: on ? 200 : 0, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Theme.editCard)
                    .opacity(on ? 1 : 0)
                    .animation(.strongEaseOut(on ? 0.25 : 0.12), value: on)
            }
            .padding(.horizontal, on ? -Self.inset : 0)
            .geometryGroup()
    }
}

private struct PillSkeleton: View {
    private let widths: [CGFloat] = [84, 104, 72]
    var body: some View {
        HStack(spacing: 10) {
            ForEach(widths.indices, id: \.self) { i in
                Capsule().fill(Color.ink.opacity(0.08)).frame(width: widths[i], height: BigPill.height)
            }
        }
        .accessibilityLabel("Loading")
    }
}

private enum BigPill {
    static let height: CGFloat = 44
    static let font = Font.system(size: 17, weight: .semibold)
    static let wordFont = Font.system(size: 15, weight: .semibold)
    static let padding: CGFloat = 18
    static let iconLead: CGFloat = 14
    static let icon: CGFloat = 12
    static let stroke: CGFloat = 1.5
}

private struct SidewaysSwipe: UIGestureRecognizerRepresentable {
    var onEnded: (_ translation: CGFloat, _ velocity: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        if pan.state == .ended {
            onEnded(pan.translation(in: nil).x, pan.velocity(in: nil).x)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: nil)
            return abs(v.x) > abs(v.y) * 1.5
        }

        func gestureRecognizer(_ g: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

@MainActor
private final class DisplayFrames: NSObject {
    private var left: Int
    private var done: CheckedContinuation<Void, Never>?
    private var link: CADisplayLink?

    private init(_ n: Int) { left = n }

    static func wait(_ n: Int) async {
        let waiter = DisplayFrames(n)
        await withCheckedContinuation { c in
            waiter.done = c
            let link = CADisplayLink(target: waiter, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            waiter.link = link
        }
    }

    @objc private func tick() {
        left -= 1
        guard left <= 0 else { return }
        link?.invalidate()
        link = nil
        done?.resume()
        done = nil
    }
}

private struct EditStill: UIViewRepresentable {
    let view: UIView
    func makeUIView(context: Context) -> UIView {
        let host = UIView()
        host.isUserInteractionEnabled = false
        view.frame = host.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(view)
        return host
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
