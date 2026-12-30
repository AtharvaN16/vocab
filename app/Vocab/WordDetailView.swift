import SwiftUI
import SwiftData

struct WordDetailView: View {
    let word: Word
    var onAsk: (Word, String?) -> Void = { _, _ in }
    var onClose: (() -> Void)? = nil
    private let opening: PageOpening?
    private let onPulledShut: () -> Void

    init(word: Word, onAsk: @escaping (Word, String?) -> Void = { _, _ in }, onClose: (() -> Void)? = nil,
         opening: PageOpening? = nil, onPulledShut: @escaping () -> Void = {}) {
        self.word = word
        self.opening = opening
        self.onPulledShut = onPulledShut
        self.onAsk = onAsk
        self.onClose = onClose
        let saved = word.details.flatMap { $0.senseTags == nil ? nil : $0 }
        _details = State(initialValue: saved)
        _pageTags = State(initialValue: saved?.senseTags)
        _slot = State(initialValue: Self.loopBlocks / 2 * Chunk.sections(for: word.language))
    }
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
    @State private var pageTags: [SenseTag]?
    @State private var detailsLoading = false
    @State private var currentID = Chunk.meaningID
    @State private var picked = PilePick()
    @State private var landedInto: String?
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
    private var redoing: UUID? { redo?.open == true ? redo?.id : nil }
    private var focusing: Bool { typingEntry || redoing != nil }
    @State private var ai: [AITarget: AIState] = [:]
    @State private var glowRun: GenerateGlowRun?
    @State private var glowClear: Task<Void, Never>?
    @State private var glowTargets: Set<AITarget> = []
    @State private var holding: Set<AITarget> = []
    @State private var glowAnchor: CGRect = .zero
    @State private var light = GenerateLight()
    @State private var problems: [AITarget: AIFailure] = [:]
    @State private var trail: [OriginTrail.Step] = []
    @State private var showsSettings = false
    @State private var suggested: [Relation: [String]] = [:]
    @State private var written: [UUID: Double] = [:]
    @State private var writtenWords: [UUID: [Int]] = [:]
    @State private var toolsWaiting: Set<UUID> = []
    @State private var streamByText: [String: UUID] = [:]
    @State private var exampleSlot: ExampleSlot?
    @State private var redo: RedoFocus?
    @State private var redoFog = false
    @State private var redoJobs: [UUID: RedoJob] = [:]
    @State private var redoLanded: UUID?
    @State private var redoToken = 0
    @State private var redoDraft = ""
    @State private var redoAsking = false
    @State private var redoPillsHeight: CGFloat = 0
    @State private var pageFrame: CGRect = .zero
    @State private var rowFrames = RowFrames()
    private static let originRowID = UUID()
    @AppStorage("engine") private var engineRaw = Engine.automatic.rawValue
    @AppStorage(WordPageStyle.key) private var pageStyleRaw = WordPageStyle.standard
    @State private var meaningPage: [String: Int] = [:]
    @State private var meaningDrag = MeaningDrag()
    @State private var meaningExit: CGFloat = 0
    private var style: WordPageStyle { WordPageStyle(rawValue: pageStyleRaw) ?? .pile }
    private var usesStack: Bool { style == .stack && !editing }
    private var usesCards: Bool { style == .tabs && !editing }
    private var usesPile: Bool { style == .pile && !editing }
    private var usesSheet: Bool { style.isSheet && !editing }
    @State private var pile = PileTrack(cards: CardTrack())
    private var cardTrack: CardTrack { pile.cards }
    @State private var writer = CardWriter()
    @State private var expecting: Set<Relation> = []
    @State private var grown: Set<Relation> = []
    @State private var writingSense: UUID?
    @State private var waitingSenses: [UUID] = []
    private let accent = Accent.ink

    enum AIState: Equatable { case idle, working, failed }
    enum AITarget: Hashable { case definitions, usage, synonyms, antonyms, related, origin }
    struct RedoFocus: Equatable {
        let id: UUID
        var open = true
        var rect: CGRect = .zero
        var local: CGRect = .zero
        var pageHeight: CGFloat = 0
        var letter: Int? = nil
        var hangs = false
        var sub = false
    }
    struct RedoJob: Equatable { let style: RedoStyle; let token: Int; let started: Date }
    @State private var removeCount = 0
    @State private var namedByCache: (synonyms: [String], antonyms: [String]) = ([], [])
    private var toaster: Toaster { .shared }

    private static let move = Animation.spring(duration: 0.3, bounce: 0)
    private static let change = Animation.strongEaseOut(0.25)
    @Namespace private var pillZoom
    private var soft: AnyTransition { reduceMotion ? .opacity : AnyTransition(.blurReplace) }
    private var swap: AnyTransition {
        .asymmetric(insertion: reduceMotion ? .opacity : AnyTransition(SoftFocus()).animation(Self.change.delay(0.06)),
                    removal: swapOut)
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
    @State private var slot: Int?
    @State private var pagerWidth: CGFloat = 0
    @State private var pagerSettled = false
    @State private var collecting: Word?

    private var typingSection: String? {
        if let kind = entering { return kind == .antonyms ? Chunk.antonymsID : Chunk.synonymsID }
        if let w = writingInto { return w == .usage ? Chunk.usageID : Chunk.meaningID }
        if let id = rewriting {
            if id == Self.originRowID { return "origin" }
            return editList.senses.contains { $0.id == id } ? Chunk.meaningID : Chunk.usageID
        }
        if let id = redoing {
            return editList.senses.contains { $0.id == id } ? Chunk.meaningID : Chunk.usageID
        }
        return nil
    }

    private func quiet(_ on: Bool) -> some ViewModifier { Quieted(on: on) }
    private var shownRelations: Int { style.isSheet ? 8 : 4 }

    var body: some View {
        let all = chunks
        let list = usesSheet ? Self.tabs(all) : all
        let index = position(in: list)
        wordPage(list, index, all)
        .environment(\.fogPace, redoFog ? .slow : .snappy)
        .overlay {
            if let still = editStill {
                EditStill(view: still)
                    .ignoresSafeArea()
                    .opacity(editStillGone ? 0 : 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .background {
            Theme.page.ignoresSafeArea().modifier(OpeningLanded(opening: opening))
        }
        .modifier(OpeningPage(opening: opening))
        .modifier(OpeningTicks(opening: opening))
        .task { await opening?.takeOff(wordFits: style == .pile || titleFit.fits) { deckTextMatches } }
        .sensoryFeedback(.selection, trigger: currentID) { _, _ in !editing && !usesSheet }
        .sensoryFeedback(.impact(weight: .light), trigger: removeCount)
        .onChange(of: saved.map(\.persistentModelID), initial: true) {
            namedByCache = namedBy
            for w in Array(adding) { settle(w) }
        }
        .onChange(of: currentID) { _, id in
            if id != landedInto { landedInto = nil }
        }
        .onChange(of: aiState(.usage)) { _, state in
            guard state != .working, !waitingSenses.isEmpty else { return }
            writeWithAI(.usage, slot: ExampleSlot(senseID: waitingSenses.removeFirst(), count: 2))
        }
        .sensoryFeedback(.success, trigger: savedCount)
        .sensoryFeedback(.error, trigger: failCount)
        .onChange(of: openWord == nil) { _, closed in if !closed { toaster.clearUndo() } }
        .fullScreenCover(item: $openWord) { w in
            WordDetailView(word: w, onAsk: onAsk)
                .navigationTransition(.zoom(sourceID: w.token, in: pillZoom))
        }
        .pageOverlay(item: stagePick) { pick in
            let kind = stageKind
            SearchWordStage(pick: pick,
                            onAsk: kind == nil ? nil : { _ in stageAsk = "How is \(pick.text) different from \(word.text)?" },
                            onDone: {
                                stagePick = nil
                                if let q = stageAsk { stageAsk = nil; askAI(q) }
                            },
                            onAdded: { added in
                                guard kind != nil else { return }
                                withAnimation(Self.change) { link(added, kind: kind) }
                                try? context.save()
                            })
        }
        .bottomSheet(item: $collecting, size: .tall) { AddToCollectionView(word: $0) }
        .bottomSheet(isPresented: $showsSettings, size: .tall) { MenuView(notify: { toaster.show($0) }) }
        .onChange(of: showsSettings) { _, shown in if !shown { forgetKeyProblems() } }
        .interactiveDismissDisabled(editing || writer.isOpen)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
            guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            writer.keyboard(top: end.minY)
        }
        .task { await loadDetails() }
        .onChange(of: reduceMotion, initial: true) { _, calm in light.setCalm(calm) }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in light.sleep() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in light.wake() }
        .onAppear {
            light.wake()
            MeaningSorter.open.insert(word.key)
        }
        .onDisappear {
            closeEntry(keeping: true)
            light.sleep()
            MeaningSorter.open.remove(word.key)
            guard !(word.curated?.guessedExamples.isEmpty ?? true) else { return }
            MeaningSorter.enqueue(word.key)
            Task { await MeaningSorter.sweep(context) }
        }
        #if DEBUG
        .task { await demoEdit() }
        #endif
        .pageOverlayHost()
        .environment(\.pageOpening, opening)
    }

    private func wordPage(_ list: [Chunk], _ index: Int, _ all: [Chunk]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar(list[index])
                .padding(.horizontal, -12)
                .padding(.bottom, editing ? 20 : usesSheet ? 24 : 28)
                .backdropFaded(spotlit ? 1 : 0)
                .modifier(quiet(redoing != nil))
                .modifier(BehindEntry(on: writer.isOpen))
                .zIndex(1)
            if !editing {
                Group { if usesPile { wordHead } else { tallHeader } }
                    .modifier(BehindEntry(on: writer.isOpen))
                    .transition(.asymmetric(insertion: reduceMotion ? .opacity : AnyTransition(SoftFocus(rise: -8)),
                                            removal: swapOut))
                    .zIndex(usesPile && !writer.isOpen ? 1 : 0)
            }
            Group {
                if usesPile { cardPile(all) } else if usesCards { tabbedCards(list, index, all) } else if usesStack { cardStack(list, index) } else { pageStack(list, index) }
            }
            .backdropFaded(spotlit ? 1 : 0)
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: editing || usesSheet ? 0 : Self.sectionBarHeight)
        }
        .overlay(alignment: .bottom) {
            let away = editing || typingEntry || usesStack || usesSheet
            bottomBar(list, index)
                .backdropFaded(spotlit ? 1 : 0)
                .opacity(away ? 0 : 1)
                .allowsHitTesting(!away)
                .accessibilityHidden(away)
                .animation(.strongEaseOut(0.2), value: away)
        }
        .overlay(alignment: .bottom) { if style == .pile { pageKeys } }
        .ignoresSafeArea(.keyboard, edges: fieldFocused ? [] : .bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .topLeading) { redoLayer }
        .overlay(alignment: .topLeading) {
            if let opening { OpeningWord(opening: opening, text: displayWord, size: titleFit.size, plan: headPlan) }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pageFrame = $0 }
        .opacity(swapFade ? 0 : 1)
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { closeEntry(keeping: true) }
                .allowsHitTesting(writer.isOpen)
                .accessibilityHidden(true)
                .ignoresSafeArea()
        }
        .background {
            ZStack {
                Theme.grey(style.pageGrey).ignoresSafeArea().modifier(OpeningLanded(opening: opening))
                WordLamp(opening: opening, shown: usesPile).ignoresSafeArea()
                if let opening { OpeningPlate(opening: opening, word: word) }
                if let glowRun { GenerateGlow(run: glowRun, anchor: glowAnchor).ignoresSafeArea() }
                if !usesPile {
                    LightBehindCard(light: light, card: glowAnchor, opening: opening, covered: writer.isOpen).ignoresSafeArea()
                }
            }
        }
    }

    private func askAI(_ question: String?) {
        if typingEntry { cancelTyping() }
        dismissKeyboard()
        onAsk(word, question)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private var keyFill: Color { Theme.grey(style.keyGrey) }

    private func topBar(_ chunk: Chunk) -> some View {
        let canEdit = Self.editable(chunk)
        return HStack {
            ZStack(alignment: .leading) {
                Button(action: closeTop) {
                    OpeningGlyph(opening: opening, film: style.keyFilm) {
                        Image(systemName: "xmark")
                            .font(.system(size: 17, weight: Theme.glyphWeight))
                    } deck: {
                        DeckLeadGlyph(back: opening?.origin.leadsBack ?? false)
                    }
                }
                .buttonStyle(PressStyle())
                .modifier(CloseLabel(pile: usesPile ? pile : nil))
                .modifier(OpeningKey(opening: opening, slot: .lead))
                .modifier(BarFace(shown: !editing && !typingEntry))
                Button(action: cancelTyping) {
                    barPill("Cancel", ink: .ink, fill: keyFill)
                }
                .buttonStyle(PressStyle())
                .modifier(BarFace(shown: typingEntry))
            }
            Spacer()
            ZStack(alignment: .trailing) {
                HStack(spacing: 8) {
                    if style != .pile {
                        askKey {
                            AISparkle(size: 22, tint: .ink)
                                .frame(width: Theme.headerButton, height: Theme.headerButton)
                                .background(Theme.film(style.keyFilm), in: Circle())
                        }
                        .transition(soft)
                        .modifier(OpeningKeyFades(opening: opening))
                        saveKey {
                            FilledIcon(glyph: BookmarkIcon(), lineWidth: 2)
                                .frame(width: 19, height: 19)
                                .foregroundStyle(.ink)
                                .frame(width: Theme.headerButton, height: Theme.headerButton)
                                .background(Theme.film(style.keyFilm), in: Circle())
                        }
                        .modifier(OpeningKeyFades(opening: opening))
                    }
                    Button { toggleEditing() } label: {
                        OpeningGlyph(opening: opening, ink: canEdit ? 0.88 : 0.40, inked: true, film: style.keyFilm) {
                            FilledIcon(glyph: EditIcon(), lineWidth: 2).frame(width: 19, height: 19)
                        } deck: {
                            PlusCloseGlyph(morph: 0)
                        }
                    }
                    .buttonStyle(PressStyle())
                    .disabled(!canEdit)
                    .accessibilityLabel("Edit")
                    .accessibilityHint(canEdit ? "" : "Nothing to edit on this page")
                    .modifier(OpeningKey(opening: opening, slot: .trail))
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

    private func askKey(@ViewBuilder _ face: () -> some View) -> some View {
        Button(action: { askAI(nil) }, label: face)
            .buttonStyle(PressStyle())
            .accessibilityLabel("Ask AI")
            .accessibilityHint("Closes the page and opens Ask AI about \(word.text)")
    }

    private func saveKey(@ViewBuilder _ face: () -> some View) -> some View {
        Button(action: { collecting = word }, label: face)
            .buttonStyle(PressStyle())
            .accessibilityLabel("Add to collection")
    }

    private var pageKeys: some View {
        let shown = !editing && !typingEntry && !writer.isOpen
        return HStack {
            saveKey {
                PageKey(opening: opening, slot: .list) {
                    FilledIcon(glyph: BookmarkIcon(), lineWidth: 2.6).frame(width: 24.7, height: 24.7)
                } deck: {
                    CardsCrossGlyph(cross: 0)
                }
            }
            .modifier(OpeningKey(opening: opening, slot: .list))
            Spacer()
            askKey {
                PageKey(opening: opening, slot: .study) {
                    AISparkle(size: 28.6, tint: .ink)
                } deck: {
                    QuestionCardGlyph()
                }
            }
            .modifier(OpeningKey(opening: opening, slot: .study))
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .backdropFaded(spotlit ? 1 : 0)
        .modifier(BarFace(shown: shown))
        .animation(.strongEaseOut(0.2), value: shown)
    }

    private var cardIsOpen: Bool { usesPile && pile.isOpen }

    private func closeTop() {
        if cardIsOpen {
            light.leave()
            return pile.close()
        }
        if let onClose { onClose() } else { dismiss() }
    }

    private func barPill(_ title: String, ink: Color, fill: Color) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, 18)
            .frame(height: Theme.headerButton)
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
        opening?.finish()
        if style.isSheet { passLight() }
        toaster.clearUndo()
        written = [:]
        writtenWords = [:]
        toolsWaiting = []
        streamByText = [:]
        if editing {
            fieldFocused = false
            entering = nil
            draft = ""
            writingInto = nil
            entryDraft = ""
            rewriting = nil
            rewriteDraft = ""
            redo = nil
            redoFog = false
            keepSuggestions()
            ai = ai.filter { $0.value == .working }
            if style == .tabs {
                if currentID == Chunk.usageID { currentID = Chunk.meaningID }
                if [Chunk.synonymsID, Chunk.antonymsID].contains(currentID) { currentID = Chunk.relatedID }
                let meant = writingSense.flatMap { id in editList.senses.firstIndex { $0.id == id } }
                cardTrack.jump(to: position(in: Self.tabs(chunks(tabbed: true))), page: meant ?? cardTrack.page)
                writingSense = nil
            }
            if style == .pile {
                if currentID == Chunk.usageID { currentID = Chunk.meaningID }
                let meant = writingSense.flatMap { id in editList.senses.firstIndex { $0.id == id } }
                let open = cardTrack.section < senseCount ? cardTrack.section : 0
                if pile.isOpen { cardTrack.jump(to: currentID == Chunk.meaningID ? meant ?? open : pileIndex(of: currentID)) }
                picked.id = currentID
                writingSense = nil
            }
        } else {
            if style == .pile { currentID = picked.id }
            if currentID == Chunk.relatedID { currentID = Chunk.synonymsID }
            snapshot = word.curate(tags: pageTags)
        }
        guard reduceMotion else {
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

    #if DEBUG
    private func demoLight(_ way: String, at moment: Double) async {
        try? await Task.sleep(for: .seconds(1.5))
        if usesPile { pile.open(section(of: .origin)) } else { cardTrack.pick(section(of: .origin)) }
        try? await Task.sleep(for: .seconds(1))
        HitchMonitor.shared.trace(6)
        writeWithAI(.origin)
        try? await Task.sleep(for: .seconds(moment))
        switch way {
        case "swipe":
            light.leave()
            cardTrack.pick(section(of: .related))
        case "edit":
            toggleEditing()
            try? await Task.sleep(for: .seconds(1))
            toggleEditing()
        case "close": onClose?()
        case "again":
            try? await Task.sleep(for: .seconds(max(0, 6 - moment)))
            cardTrack.pick(section(of: .related))
            try? await Task.sleep(for: .seconds(1))
            HitchMonitor.shared.trace(5)
            writeWithAI(.related)
        default: break
        }
    }

    private func demoPile() async {
        HitchMonitor.shared.trace(2.4)
        try? await Task.sleep(for: .seconds(3))
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-demoPileAt") {
            pile.open(1)
            pile.lift.jump(to: args[safe: i + 1].flatMap(Double.init).map { CGFloat($0) } ?? 0.5)
            return
        }
        for round in 0..<8 {
            HitchMonitor.shared.trace(0.8)
            print("PILE open \(round)")
            pile.open(round % 6)
            try? await Task.sleep(for: .seconds(1))
            HitchMonitor.shared.trace(0.8)
            print("PILE close \(round)")
            pile.close()
            try? await Task.sleep(for: .seconds(1))
        }
        print("PILE done")
        fflush(stdout)
    }

    private func demoEdit() async {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demoPile") { return await demoPile() }
        if let i = args.firstIndex(of: "-demoLight") {
            let moment = args.firstIndex(of: "-demoAt").flatMap { args[safe: $0 + 1] }.flatMap(Double.init) ?? 2.7
            return await demoLight(args[safe: i + 1] ?? "", at: moment)
        }
        if let i = args.firstIndex(of: "-demoSection"), let id = args[safe: i + 1] {
            try? await Task.sleep(for: .seconds(1))
            let list = chunks
            if let index = list.firstIndex(where: { $0.id == id }) { move(to: homeSlot(index, in: list), in: list) }
            if args.contains("-demoEditMode") {
                try? await Task.sleep(for: .seconds(1))
                toggleEditing()
                try? await Task.sleep(for: .seconds(0.6))
                let again = chunks
                if let index = again.firstIndex(where: { $0.id == id }) {
                    move(to: homeSlot(index, in: again) + 1, in: again)
                    try? await Task.sleep(for: .seconds(0.5))
                    move(to: homeSlot(index, in: again), in: again)
                }
                if args.contains("-demoRedo") {
                    try? await Task.sleep(for: .seconds(1.2))
                    let c = editList
                    let row = args.firstIndex(of: "-demoRedoRow").flatMap { args[safe: $0 + 1] }.flatMap(Int.init) ?? 0
                    let ids = id == Chunk.usageID ? c.examples.map(\.id) : c.senses.map(\.id)
                    if let target = ids[safe: row] {
                        let hangs = id == Chunk.usageID && c.senses.count > 1
                            && c.examples.first(where: { $0.id == target })?.senseID.map { sid in c.senses.contains { $0.id == sid } } == true
                        openRedo(target, hangs: hangs, sub: id == Chunk.usageID)
                        if let i = args.firstIndex(of: "-demoRedoDraft"), let text = args[safe: i + 1] {
                            try? await Task.sleep(for: .seconds(1.2))
                            redoDraft = text
                        }
                        if args.contains("-demoRedoRun") {
                            try? await Task.sleep(for: .seconds(1.5))
                            startRedo(target, .simpler)
                        }
                    }
                }
            }
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-demoGenerate") {
            currentID = Chunk.usageID
            try? await Task.sleep(for: .seconds(1.5))
            toggleEditing()
            try? await Task.sleep(for: .seconds(1.5))
            writeWithAI(.usage)
            return
        }
        guard ProcessInfo.processInfo.arguments.contains("-demoEdit") else { return }
        for _ in 0..<3 {
            try? await Task.sleep(for: .seconds(2.5))
            toggleEditing()
            try? await Task.sleep(for: .seconds(2.5))
            toggleEditing()
        }
    }
    #endif

    private var displayWord: String { word.title.capitalizedFirst }
    private var pullsShut: Bool { !editing && !focusing && !writer.isOpen }
    private var wordRoom: CGFloat { headerWidth > 0 ? headerWidth : KeyWindow.metrics.size.width - (style.isSheet ? 66 : 64) }
    private var titleFit: TitleFit { TitleFit(displayWord, in: wordRoom - Self.speakerRoom) }

    private var headPlan: HeadPlan { HeadPlan(displayWord, page: KeyWindow.metrics.size.width) }

    private var wordHead: some View {
        WordHead(text: displayWord, spoken: word.text, plan: headPlan, track: pile, opening: opening, respelling: respell,
                 sayShown: sayShown, playing: playing, onSay: pronounce)
            .padding(.horizontal, -32)
    }

    private var tallHeader: some View {
        header(respell)
            .padding(.leading, usesSheet ? 2 : 0)
            .padding(.bottom, usesSheet ? 24 : 30)
            .modifier(OpeningPull(opening: opening, enabled: pullsShut, landed: onPulledShut))
    }

    private func header(_ respell: Respelling?) -> some View {
        VStack(alignment: .leading, spacing: Self.respellGap) {
            wordRow
            if let respell {
                PronunciationLine(respelling: respell, shown: sayShown, playing: playing)
                    .modifier(OpeningHeaderText(opening: opening))
                    .allowsHitTesting(false)
                    .transition(.identity)
            } else {
                Text(" ")
                    .font(.system(size: PronunciationLine.fontSize, weight: .medium))
                    .hidden()
                    .accessibilityHidden(true)
            }
        }
    }

    private var wordRow: some View {
        let fit = titleFit
        return Group {
            if fit.fits {
                HStack(alignment: .firstTextBaseline, spacing: Self.speakerGap) {
                    title(Text(displayWord).lineLimit(1))
                    speaker(beside: fit.size)
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { opening?.settle(word: $0) }
            } else {
                title(TickerWord(text: Text(displayWord), wordWidth: fit.width, width: wordRoom))
                    .overlay(alignment: Alignment(horizontal: .trailing, vertical: .firstTextBaseline)) { speaker(beside: fit.size) }
            }
        }
        .font(.system(size: fit.size, weight: Theme.titleWeight))
        .tracking(fit.tracking)
        .padding(.top, fit.above)
        .padding(.bottom, fit.below)
        .foregroundStyle(.ink)
        .modifier(OpeningHeaderText(opening: opening, isWord: true))
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { headerWidth = $0 }
    }

    private func title(_ content: some View) -> some View {
        content
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(word.text)
            .accessibilityAddTraits(.isHeader)
    }

    private func speaker(beside size: CGFloat) -> some View {
        Button(action: pronounce) {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: Self.speakerSize, weight: .semibold))
                .foregroundStyle(.ink3)
                .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing,
                              options: .repeating, isActive: playing)
                .contentShape(Rectangle().inset(by: -Self.speakerReach))
        }
        .buttonStyle(PressStyle())
        .offset(y: -Self.speakerLift(beside: size))
        .accessibilityLabel("Pronounce \(word.text)")
    }

    private var respell: Respelling? {
        let accent = SpeechAccent.current
        guard !word.language.isForeign, let ipa = (details ?? word.details)?.ipa(for: accent) else { return nil }
        return Pronunciation.respell(ipa, accent: accent)
    }

    private static let respellGap: CGFloat = 4

    private static let spotHold: Duration = .seconds(1.2)
    private static let respellHold: Duration = .seconds(5)

    private func pronounce() {
        sayRun += 1
        let run = sayRun
        Speaker.say(word.title, in: word.language, onStart: {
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

    static let speakerSize: CGFloat = 24
    private static let speakerReach: CGFloat = 12
    private static let titleCap = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: Theme.titleUIWeight).capHeight / Theme.detailWordSize
    private static let speakerCap = UIFont.systemFont(ofSize: speakerSize, weight: .semibold).capHeight
    static func speakerLift(beside size: CGFloat, part: CGFloat = 1) -> CGFloat { (titleCap * size - speakerCap * part) / 2 }
    static let speakerGap: CGFloat = {
        let font = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: Theme.titleUIWeight)
        return ("\u{00A0}\u{00A0}" as NSString).size(withAttributes: [.font: font]).width
    }()
    private static let speakerRoom: CGFloat = {
        let gap = speakerGap
        let glyph = UIImage(systemName: "speaker.wave.2.fill",
                            withConfiguration: UIImage.SymbolConfiguration(pointSize: speakerSize, weight: .semibold))?
            .size.width ?? speakerSize
        return gap + glyph
    }()

    enum Relation { case synonyms, antonyms, roots }

    struct Example {
        var index: Int?
        var text: String
        var lines: ExampleLines? = nil

        var spoken: String { [text, lines?.english].compactMap { $0 }.joined(separator: ". ") }
    }

    struct Chunk: Identifiable {
        enum Kind {
            case definitions([String])
            case usage([Example], lettered: Bool)
            case related([String], Relation)
            case relatives(similar: [String], opposite: [String])
            case origin(WordOrigin?)
        }
        static let meaningID = "meaning"
        static let usageID = "usage"
        static let relatedID = "related"
        static let synonymsID = "synonyms"
        static let antonymsID = "antonyms"
        static func sections(for language: Language) -> Int { language.isForeign ? 4 : 5 }
        let id: String
        let title: String
        let kind: Kind
    }

    private static func tabs(_ all: [Chunk]) -> [Chunk] { all.filter { $0.id != Chunk.usageID } }

    private var chunks: [Chunk] { chunks(tabbed: usesCards) }

    private func title(of kind: Relation) -> String {
        let plain = style == .pile
        return switch kind {
        case .synonyms: plain ? "Synonyms" : "Similar"
        case .antonyms: plain ? "Antonyms" : "Opposite"
        case .roots: "Same root"
        }
    }

    private func several(_ kind: Relation) -> String {
        style == .pile ? title(of: kind).lowercased() : kind == .antonyms ? "opposites" : "similar words"
    }

    private func chunks(tabbed: Bool) -> [Chunk] {
        let senses = word.shownSenses(tags: pageTags)
        var out: [Chunk] = []
        let meaning = translated ? "Translation" : "Definition"
        out.append(Chunk(id: Chunk.meaningID, title: senses.count == 1 || tabbed || (usesStack && !translated) ? meaning : meaning + "s",
                         kind: .definitions(senses.map(\.definition))))
        let examples: [Example]
        if let c = translated ? word.translations : word.curated {
            examples = c.examplesInSenseOrder.map { ex in
                Example(index: c.senses.firstIndex { $0.id == ex.senseID }, text: ex.text, lines: ex.lines)
            }
        } else {
            examples = senses.enumerated().compactMap { i, s in s.examples.first.map { Example(index: i, text: $0) } }
        }
        out.append(Chunk(id: Chunk.usageID, title: "Examples", kind: .usage(examples, lettered: senses.count > 1)))
        let similar = relatives(.synonyms), opposite = relatives(.antonyms)
        if tabbed {
            out.append(Chunk(id: Chunk.relatedID, title: "Related", kind: .relatives(similar: similar, opposite: opposite)))
        } else {
            out.append(Chunk(id: Chunk.synonymsID, title: title(of: .synonyms), kind: .related(similar, .synonyms)))
            out.append(Chunk(id: Chunk.antonymsID, title: title(of: .antonyms), kind: .related(opposite, .antonyms)))
        }
        if !translated { out.append(Chunk(id: "origin", title: "Origin", kind: .origin(word.origin))) }
        return out
    }

    @ViewBuilder
    private func chunkView(_ chunk: Chunk) -> some View {
        Group {
            switch chunk.kind {
            case .definitions(let defs):
                if editing { AnyView(definitionsEditor).transition(swap) } else { AnyView(definitions(defs)).transition(swap) }
            case .usage(let examples, let lettered):
                if editing { AnyView(usageEditor).transition(swap) } else { AnyView(usage(examples, lettered: lettered)).transition(swap) }
            case .related(let words, let kind):
                AnyView(related(words, kind: kind))
            case .relatives:
                EmptyView()
            case .origin(let origin):
                AnyView(originView(origin))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func originView(_ origin: WordOrigin?) -> some View {
        if let origin {
            VStack(alignment: .leading, spacing: editing ? 24 : 40) {
                if editing {
                    editRow(Self.originRowID, Self.originText(origin.text), grip: false,
                            current: origin.text, remove: "Remove origin",
                            onRemove: { removeOrigin() })
                        .transition(swap)
                } else {
                    Self.originText(origin.text)
                        .font(Theme.detailDefinitionFont)
                        .tracking(Theme.definitionTracking)
                        .foregroundStyle(.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(origin.text.replacingOccurrences(of: "*", with: ""))
                        .transition(swap)
                }
                VStack(alignment: .leading, spacing: 16) {
                    if !origin.relatives.isEmpty {
                        Text("Same root")
                            .font(.system(size: 15))
                            .foregroundStyle(.ink4)
                            .modifier(quiet(focusing))
                    }
                    pills(origin.relatives, kind: .roots, emptyNote: false)
                }
            }
        } else if editing {
            VStack(alignment: .leading, spacing: 18) {
                emptyEditNote("No word origin yet.")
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

    private func emptyReadingSection(_ note: String, target: AITarget, sense: Int? = nil,
                                     font: Font = Theme.detailDefinitionFont, opening: Bool = false) -> some View {
        let (verb, object, working) = switch target {
        case .definitions: ("Generate", " a definition", "Generating definitions…")
        case .usage: ("Generate", " an example", "Generating examples…")
        case .synonyms: ("Generate", "", "Generating \(several(.synonyms))…")
        case .antonyms: ("Generate", "", "Generating \(several(.antonyms))…")
        case .related: ("Generate", "", "Generating related words…")
        case .origin: ("Look up", " its origin", "Looking up its origin…")
        }
        let canAdd = target != .origin
        if translated, target == .definitions {
            return InlineGenerate(note: note, state: .failed, failure: .init(lead: "No translation yet"),
                                  onAdd: { addOwn(target) }) {}
        }
        return InlineGenerate(note: note, state: opening ? .working : sense.map(exampleState) ?? aiState(target),
                              failure: .init(problems[target] ?? .silent, origin: target == .origin),
                              verb: verb, object: object, working: working, font: font,
                              onAdd: canAdd ? { addOwn(target, sense: sense) } : nil,
                              onDictionary: target == .origin && !history.isEmpty ? { useDictionaryOrigin() } : nil,
                              onSettings: { showsSettings = true }) {
            if let sense { writeExamples(for: sense) } else { writeWithAI(target) }
        }
    }

    private func exampleState(_ sense: Int) -> AIState {
        let state = aiState(.usage), mine = editList.senses[safe: sense]?.id
        if let mine, waitingSenses.contains(mine) { return .working }
        guard state != .idle, let id = exampleSlot?.senseID else { return state }
        return mine == id ? state : .idle
    }

    private func steadyList() -> Curated {
        if word.curated == nil, !translated, snapshot == nil { snapshot = word.curate(tags: pageTags) }
        return editList
    }

    private func writeExamples(for sense: Int) {
        let id = steadyList().senses[safe: sense]?.id
        if aiState(.usage) == .working, let id {
            waitingSenses.append(id)
        } else {
            writeWithAI(.usage, slot: ExampleSlot(senseID: id, count: 2))
        }
    }

    private func addOwn(_ target: AITarget, sense: Int? = nil) {
        if usesSheet {
            switch target {
            case .synonyms: return openEntry([.synonyms])
            case .antonyms: return openEntry([.antonyms])
            case .related: return openEntry([.synonyms, .antonyms])
            case .definitions, .usage, .origin: break
            }
        }
        if target == .usage, currentID != Chunk.usageID { currentID = Chunk.usageID }
        if target == .usage { picked.id = Chunk.usageID }
        if !editing { toggleEditing() }
        writingSense = sense.flatMap { editList.senses[safe: $0]?.id }
        draft = ""
        entryDraft = ""
        rewriting = nil
        withAnimation(Self.change) {
            switch target {
            case .synonyms: writingInto = nil; entering = .synonyms
            case .antonyms: writingInto = nil; entering = .antonyms
            case .definitions, .usage: entering = nil; writingInto = target
            case .related, .origin: break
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
        } else if translated {
            VStack(alignment: .leading, spacing: 32) {
                ForEach(Array(defs.enumerated()), id: \.offset) { i, d in
                    if defs.count > 1 { Self.lettered(i) { translation(d) } } else { translation(d) }
                }
            }
        } else if defs.count == 1 {
            big(defs[0].capitalizedFirst, ink: AnyShapeStyle(.inkBody))
                .modifier(StreamIn(renderer: streamed(defs[0].capitalizedFirst)))
        } else {
            VStack(alignment: .leading, spacing: 32) {
                ForEach(Array(defs.enumerated()), id: \.offset) { i, d in
                    Self.lettered(i) {
                        Text(d.capitalizedFirst)
                            .font(Theme.detailDefinitionFont)
                            .tracking(Theme.definitionTracking)
                            .foregroundStyle(.inkBody)
                            .minimumScaleFactor(0.6)
                            .modifier(StreamIn(renderer: streamed(d.capitalizedFirst)))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(d)
                }
            }
        }
    }

    @ViewBuilder
    private func translation(_ text: String, font: Font = Theme.detailDefinitionFont) -> some View {
        if let english = Self.lookedUp(text) {
            let target = saved(in: .english)[english.lowercased()]
            Button {
                guard !cardTrack.busy else { return }
                if let target { return openWord = target }
                stageKind = nil
                stagePick = SearchPick(text: english)
            } label: {
                Text(text.capitalizedFirst)
                    .underline(pattern: .solid, color: .ink4)
                    .font(font)
                    .tracking(Theme.definitionTracking)
                    .modifier(PileInk.text(page: PileInk.link))
                    .multilineTextAlignment(.leading)
                    .contentShape(Rectangle().inset(by: -9))
            }
            .buttonStyle(PressStyle(pressedScale: 0.97, anchor: .leading))
            .modifier(ZoomFrom(id: target?.token ?? "", in: pillZoom))
            .accessibilityHint("Opens the English word")
        } else {
            Text(text.capitalizedFirst)
                .font(font)
                .tracking(Theme.definitionTracking)
                .modifier(PileInk.text(page: PileInk.plain))
                .minimumScaleFactor(0.6)
        }
    }

    private static func lookedUp(_ text: String) -> String? {
        let english = Article.strip(text, in: .english)
        guard english.split(separator: " ").count <= 3,
              english.allSatisfy({ $0.isLetter || " -’'".contains($0) }) else { return nil }
        return english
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
            .foregroundStyle(.ink4)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func big(_ text: String, ink: AnyShapeStyle = AnyShapeStyle(Color.inkBody)) -> some View {
        Text(text)
            .font(Theme.detailDefinitionFont)
            .tracking(Theme.definitionTracking)
            .foregroundStyle(ink)
            .minimumScaleFactor(0.6)
    }

    private func usage(_ examples: [Example], lettered: Bool) -> some View {
        VStack(alignment: .leading, spacing: 32) {
            if examples.isEmpty { emptyReadingSection("No examples yet", target: .usage) }
            ForEach(Array(examples.enumerated()), id: \.offset) { i, ex in
                let line = exampleLine(ex)
                let first = i == 0 || examples[i - 1].index != ex.index
                Group {
                    if lettered, let index = ex.index {
                        if first { Self.lettered(index) { line } } else { Self.hung(true) { line } }
                    } else {
                        line
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ex.spoken)
            }
        }
    }

    private func exampleLine(_ example: Example) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sentence(example.text)
            if let latin = example.lines?.latin?.capitalizedFirst {
                Text(latin)
                    .font(Theme.exampleLatinFont)
                    .foregroundStyle(.ink4)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .modifier(StreamIn(renderer: streamed(latin)))
            }
            if let english = example.lines?.english?.capitalizedFirst {
                Text(english)
                    .font(Theme.detailDefinitionFont)
                    .tracking(Theme.definitionTracking)
                    .foregroundStyle(.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .modifier(StreamIn(renderer: streamed(english)))
            }
        }
    }

    private func sentence(_ text: String) -> some View {
        let quoted = "“\(text.capitalizedFirst)”"
        return Self.highlighting(word.text, in: quoted, language: word.language)
            .font(Theme.detailDefinitionFont)
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.inkBody)
            .minimumScaleFactor(0.6)
            .textRenderer(streamed(quoted) ?? WordHighlight(fill: Theme.highlight))
    }

    static func highlighting(_ word: String, in sentence: String, language: Language = .english, marked: Bool = true) -> Text {
        guard let regex = WordForms.regex(for: word, in: language) else { return Text(verbatim: sentence) }
        var out = Text(verbatim: "")
        var last = sentence.startIndex
        let ns = sentence as NSString
        for match in regex.matches(in: sentence, range: NSRange(location: 0, length: ns.length)) {
            guard let range = Range(match.range, in: sentence) else { continue }
            let lit = Text(verbatim: String(sentence[range])).foregroundStyle(.ink)
            let hit = marked ? lit.customAttribute(ExampleWord()) : lit
            out = Text("\(out)\(Text(verbatim: String(sentence[last..<range.lowerBound])))\(hit)")
            last = range.upperBound
        }
        return Text("\(out)\(Text(verbatim: String(sentence[last...])))")
    }

    private func related(_ words: [String], kind: Relation) -> some View {
        pills(words, kind: kind)
            .frame(maxHeight: editing ? .infinity : nil, alignment: .top)
    }

    private func pills(_ words: [String], kind: Relation?, emptyNote: Bool = true) -> some View {
        let byText = saved(in: language(of: kind))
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
                        .modifier(quiet(focusing))
                    } else if let target = byText[w.lowercased()], !adding.contains(w) {
                        Button { openWord = target } label: {
                            pillLabel(w)
                                .foregroundStyle(.ink)
                                .background(Theme.quietControl, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressStyle(pressedScale: 0.97, anchor: .leading))
                        .matchedTransitionSource(id: target.token, in: pillZoom) {
                            $0.background(Theme.quietControl).clipShape(RoundedRectangle(cornerRadius: BigPill.height / 2))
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
                            stagePick = SearchPick(text: w, language: language(of: kind), hint: hint(for: kind))
                        }
                        .transition(swap)
                    }
                }
                if editing, let kind {
                    ForEach(suggested[kind] ?? [], id: \.self) { w in
                        suggestedPill(w, kind: kind).modifier(quiet(focusing))
                    }
                }
                if editing, let kind, entering == kind {
                    newWordPill(kind)
                }
            }
            }
            if editing, let kind, kind != .roots, words.isEmpty, (suggested[kind] ?? []).isEmpty, entering != kind {
                emptyEditNote("No \(several(kind)) added yet.")
            }
            if words.isEmpty && !editing && emptyNote {
                if detailsLoading {
                    PillSkeleton().transition(.opacity)
                } else {
                    let note = "No \(several(kind ?? .synonyms)) yet"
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
                .capped($draft, at: TextLimit.relatedWord)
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
        let byText = savedByText
        let keep = relatives(kind).filter { $0.lowercased() != key }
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
        toaster.show(.removed(short), undo: {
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
            .foregroundStyle(.ink4)
            .fixedSize(horizontal: false, vertical: true)
            .modifier(quiet(focusing))
            .transition(swap)
    }

    private static let editFont = Font.system(size: 18, weight: .medium)
    private static let subEditFont = Font.system(size: 16, weight: .medium)

    private func rowIcon<Glyph: Shape>(_ label: String, _ glyph: Glyph, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            FilledIcon(glyph: glyph, lineWidth: 1.6)
                .frame(width: 16, height: 16)
                .foregroundStyle(.ink3)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }

    private func rowIcon(_ label: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: Theme.glyphWeight))
                .foregroundStyle(.ink3)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func editRow(_ id: UUID, _ text: Text, lines: ExampleLines? = nil, letter: Int? = nil, hangs: Bool = false,
                         sub: Bool = false, grip: Bool = true, redoes: Bool = true, current: String, remove label: String, onRemove: @escaping () -> Void) -> some View {
        let hideTools = toolsWaiting.contains(id)
        if rewriting == id {
            Self.hung(hangs) {
                entryField($rewriteDraft, placeholder: "") { saveRewrite(id) }
                    .background { RaisedPlate().padding(.leading, grip ? -32 : -12) }
            }
            .transition(soft)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                rowText(id, text, letter: letter, hangs: hangs, sub: sub)
                    .opacity(redo?.id == id && redo?.rect != .zero ? 0 : 1)
                .padding(.top, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { trackRow(id, $0) }
                if let lines { Self.hung(hangs) { editLines(lines) } }
                Self.hung(hangs, alignment: .center) {
                    HStack(spacing: 0) {
                        rowIcon("Edit", EditIcon()) { startRewrite(id, current) }
                        rowIcon(label, systemImage: "trash.fill", action: onRemove)
                        if id != Self.originRowID, redoes {
                            rowIcon("Rewrite with AI", systemImage: "arrow.clockwise") { openRedo(id, letter: letter, hangs: hangs, sub: sub) }
                        }
                    }
                    .padding(.leading, -16)
                }
                .opacity(hideTools ? 0 : 1)
                .offset(y: hideTools ? 4 : 0)
                .blur(radius: hideTools ? 2 : 0)
            }
            .transition(soft)
        }
    }

    private func editLines(_ lines: ExampleLines) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let latin = lines.latin?.capitalizedFirst {
                Text(latin).font(.system(size: 14)).foregroundStyle(.ink4).modifier(StreamIn(renderer: streamed(latin)))
            }
            if let english = lines.english?.capitalizedFirst {
                Text(english).font(Self.subEditFont).foregroundStyle(.ink3).modifier(StreamIn(renderer: streamed(english)))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 6)
    }

    private func rowText(_ id: UUID, _ text: Text, letter: Int?, hangs: Bool, sub: Bool = false) -> some View {
        let lit = redoing == id
        let thinking = redoJobs[id] != nil
        let body = text.font(sub ? Self.subEditFont : Self.editFont)
        return Group {
            if let letter {
                Self.lettered(letter) { body }
            } else {
                Self.hung(hangs) { body }
            }
        }
        .textRenderer(WordHighlight(fill: Theme.highlight, elapsed: written[id] ?? WordHighlight.all,
                                     words: writtenWords[id] ?? []))
        .opacity(thinking ? 0.4 : 1)
        .blur(radius: thinking && !reduceMotion ? 1.5 : 0)
        .animation(thinking ? .strongEaseInOut(0.6) : .strongEaseOut(0.25), value: thinking)
        .foregroundStyle(lit ? Color.ink : Color.inkBody)
        .animation(.easeInOut(duration: lit ? 0.45 : 0.7), value: lit)
    }

    @ViewBuilder
    private static func hung<Content: View>(_ on: Bool, alignment: VerticalAlignment = .firstTextBaseline,
                                            @ViewBuilder _ content: () -> Content) -> some View {
        if on {
            HStack(alignment: alignment, spacing: 6) {
                Text("(m)").font(.system(size: 15, weight: .regular)).hidden()
                content()
            }
        } else {
            content()
        }
    }

    private func redoText(_ target: (example: Bool, text: String, meaning: String?)) -> Text {
        target.example ? Self.highlighting(word.text, in: "“\(target.text.capitalizedFirst)”", language: word.language)
                       : Text(target.text.capitalizedFirst)
    }

    private var redoLayer: some View {
        ZStack(alignment: .topLeading) {
            if let f = redo { redoFocus(f) }
        }
        .ignoresSafeArea(.keyboard)
    }

    private func redoLift(_ f: RedoFocus) -> CGFloat {
        let top = f.local.maxY + 16
        let bottom = top + (redoAsking ? 36 : redoPillsHeight)
        var limit = f.pageHeight - 16
        if redoAsking { limit = min(limit, f.pageHeight - Self.keyboardRoom - 8) }
        return max(0, bottom - limit)
    }

    private var liftMotion: Animation? {
        reduceMotion ? nil : .drawer(0.42).delay(redoAsking ? 0.15 : 0)
    }

    private func redoFocus(_ f: RedoFocus) -> some View {
            let lift = redoLift(f)
            return ZStack(alignment: .topLeading) {
                FogLayer(on: f.open)
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { closeRedo() }
                    .allowsHitTesting(f.open)
                if f.rect != .zero, let target = redoTarget(f.id) {
                    Color.clear.overlay(alignment: .topLeading) {
                        rowText(f.id, redoText(target), letter: f.letter, hangs: f.hangs, sub: f.sub)
                            .frame(width: f.local.width, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, f.local.minY)
                            .padding(.leading, f.local.minX)
                            .offset(y: -lift)
                            .animation(liftMotion, value: lift)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    Color.clear.overlay(alignment: .topLeading) {
                        RedoPills(styles: RedoStyle.styles(example: target.example),
                                  example: target.example,
                                  working: redoJobs[f.id]?.style,
                                  landed: redoLanded == f.id,
                                  shown: f.open,
                                  unavailable: target.text.split(separator: " ").count <= 4 ? [.shorter] : [],
                                  hint: "e.g. at an interview",
                                  draft: $redoDraft,
                                  asking: $redoAsking,
                                  onPick: { startRedo(f.id, $0) },
                                  onCustom: { startRedo(f.id, .custom, custom: $0) },
                                  startAsking: Self.demoAsking)
                            .frame(width: max(0, f.local.width - Self.letterIndent(f)))
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { redoPillsHeight = $0 }
                            .padding(.top, f.local.maxY + 16)
                            .padding(.leading, f.local.minX + Self.letterIndent(f))
                            .offset(y: -lift)
                            .animation(liftMotion, value: lift)
                            .id(f.id)
                            .allowsHitTesting(f.open)
                    }
                }
            }
            .accessibilityAction(.escape) { closeRedo() }
    }

    private static let letterMark: CGFloat = {
        ("(m)" as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 15, weight: .regular)]).width.rounded(.up) + 6
    }()

    private static func letterIndent(_ f: RedoFocus) -> CGFloat {
        f.letter != nil || f.hangs ? letterMark : 0
    }

    private static func textRect(_ frame: CGRect) -> CGRect {
        CGRect(x: frame.minX, y: frame.minY + 9, width: frame.width, height: max(0, frame.height - 9))
    }

    private func trackRow(_ id: UUID, _ frame: CGRect) {
        rowFrames.all[id] = frame
        let r = Self.textRect(frame)
        if let f = redo, f.id == id, f.rect != r {
            if f.rect == .zero {
                redo?.rect = r
                redo?.local = r.offsetBy(dx: -pageFrame.minX, dy: -pageFrame.minY)
            } else {
                withAnimation(Self.change) {
                    redo?.rect = r
                    redo?.local = r.offsetBy(dx: -pageFrame.minX, dy: -pageFrame.minY)
                }
            }
        }
    }

    private static let keyboardRoom: CGFloat = 310
    private static let redoMinimum = 1.2
    #if DEBUG
    private static let demoAsking = ProcessInfo.processInfo.arguments.contains("-demoRedoAsk")
    #else
    private static let demoAsking = false
    #endif


    private func redoTarget(_ id: UUID) -> (example: Bool, text: String, meaning: String?)? {
        let c = editList
        if let s = c.senses.first(where: { $0.id == id }) { return (false, s.definition, nil) }
        if let e = c.examples.first(where: { $0.id == id }) {
            return (true, e.text, e.senseID.flatMap { sid in c.senses.first { $0.id == sid }?.definition })
        }
        return nil
    }

    private func openRedo(_ id: UUID, letter: Int? = nil, hangs: Bool = false, sub: Bool = false) {
        guard !typingEntry, redoTarget(id) != nil else { return }
        redoFog = true
        redoLanded = nil
        if redo?.id == id {
            redo?.open = true
            return
        }
        var f = RedoFocus(id: id, letter: letter, hangs: hangs, sub: sub)
        f.pageHeight = pageFrame.height
        if let frame = rowFrames.all[id] {
            f.rect = Self.textRect(frame)
            f.local = f.rect.offsetBy(dx: -pageFrame.minX, dy: -pageFrame.minY)
        }
        redoDraft = ""
        redoAsking = false
        redo = f
    }

    private func closeRedo() {
        guard let f = redo, f.open else { return }
        redo?.open = false
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.76))
            guard redo?.id == f.id, redo?.open == false else { return }
            redo = nil
            redoFog = false
        }
    }

    private func startRedo(_ id: UUID, _ style: RedoStyle, custom: String? = nil) {
        guard let target = redoTarget(id) else { return }
        if let job = redoJobs[id], job.style == style, style != .custom { return }
        let explainer = Engine.resolve(Engine(rawValue: engineRaw) ?? .automatic)
        guard !(explainer is TemplateExplainer) else {
            toaster.show(.note("Needs AI. Pick one in Settings."))
            return
        }
        redoToken += 1
        let token = redoToken
        let tapped = Date.now
        redoJobs[id] = RedoJob(style: style, token: token, started: tapped)
        let instructions = RedoPrompt.instructions(example: target.example, language: word.language)
        let prompt = RedoPrompt.user(word: word.language.naming(word.text), text: target.text, style: style, custom: custom,
                                     meaning: target.meaning, example: target.example)
        Task { @MainActor in
            var text = ""
            do {
                for try await partial in explainer.respond(instructions: instructions, prompt: prompt) { text = partial }
            } catch {
                text = ""
            }
            let wait = Self.redoMinimum - Date.now.timeIntervalSince(tapped)
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard redoJobs[id]?.token == token else { return }
            switch RedoPrompt.outcome(text, original: target.text, language: target.example ? word.language : .english) {
            case .text(let new): landRedo(id, new, example: target.example)
            case .unchanged: failRedo(id, style.unchanged)
            case .failed: failRedo(id, "Couldn’t rewrite. Try again.")
            }
        }
    }

    private func landRedo(_ id: UUID, _ new: WrittenExample, example: Bool) {
        redoJobs[id] = nil
        let text = new.text
        guard redoTarget(id) != nil else { return }
        redoLanded = id
        let shown = example ? "“\(text.capitalizedFirst)”" : text.capitalizedFirst
        let map = WordHighlight.wordMap(shown)
        let count = (map.last ?? 0) + 1
        var still = Transaction()
        still.disablesAnimations = true
        if !reduceMotion {
            withTransaction(still) {
                written[id] = 0
                writtenWords[id] = map
            }
        }
        mutate { c in
            if let i = c.senses.firstIndex(where: { $0.id == id }) { c.senses[i].definition = text }
            else if let i = c.examples.firstIndex(where: { $0.id == id }) {
                c.examples[i].text = text
                c.examples[i].lines = new.lines
            }
        }
        let total = Double(count - 1) * WordHighlight.step + WordHighlight.duration
        if !reduceMotion {
            withAnimation(.linear(duration: total)) {
                written[id] = total
            } completion: {
                withTransaction(still) {
                    _ = written.removeValue(forKey: id)
                    _ = writtenWords.removeValue(forKey: id)
                }
            }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds((reduceMotion ? 0 : total) + 0.4))
            if redo?.id == id, redo?.open == true, redoJobs[id] == nil { closeRedo() }
        }
    }

    private func failRedo(_ id: UUID, _ message: String) {
        redoJobs[id] = nil
        toaster.show(.failed(message))
    }


    private func startRewrite(_ id: UUID, _ current: String) {
        writingInto = nil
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
                else if let i = c.examples.firstIndex(where: { $0.id == id }), c.examples[i].text != text {
                    c.examples[i].text = text
                    c.examples[i].lines = nil
                }
            }
        }
        withAnimation(Self.change) { rewriting = nil }
        rewriteDraft = ""
    }

    private func entryField(_ draft: Binding<String>, placeholder: String, onDone: @escaping () -> Void) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(placeholder, text: draft, axis: .vertical)
                .capped(draft, at: TextLimit.entry)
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
                emptyEditNote(translated ? "No translation yet." : "No definitions added yet.")
            }
            ReorderList(items: c.senses, quiet: focusing, focus: rewriting ?? redoing, dragging: $reordering, onMove: { from, to in
                mutate(animated: false) { $0.senses.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to) }
            }) { sense in
                editRow(sense.id, Text(sense.definition.capitalizedFirst), redoes: !translated,
                        current: sense.definition,
                        remove: translated ? "Remove translation" : "Remove definition",
                        onRemove: { removing(sense.definition) { mutate(keepUndo: true) { $0.removeSense(sense.id) } } })
            }
            .fixedSize(horizontal: false, vertical: true)
            .zIndex(redoing != nil ? 1 : 0)
            entryField(for: .definitions, placeholder: translated ? "Your translation" : "Your definition")
        }
    }

    private var usageEditor: some View {
        let c = editList
        let lettered = c.senses.count > 1
        let groups = c.exampleGroups().filter { $0.senseID != nil || !$0.examples.isEmpty }
        return VStack(alignment: .leading, spacing: 18) {
            if c.examples.isEmpty && c.senses.isEmpty && writingInto != .usage {
                emptyEditNote("No examples added yet.")
            }
            VStack(alignment: .leading, spacing: 24) {
                ForEach(groups.map { $0.senseID }, id: \.self) { senseID in
                    let group = groups.first { $0.senseID == senseID } ?? (senseID: senseID, examples: [])
                    let at = senseID.flatMap { id in c.senses.firstIndex { $0.id == id } }
                    let nested = at != nil
                    let hangs = lettered && nested
                    VStack(alignment: .leading, spacing: 8) {
                        if let at {
                            meaningHeader(c.senses[at], letter: lettered ? at : nil)
                        }
                        if group.examples.isEmpty && nested {
                            Self.hung(hangs) {
                                Text("No examples yet")
                                    .font(Self.subEditFont)
                                    .foregroundStyle(.ink4)
                            }
                            .padding(.top, 9)
                            .fixedSize(horizontal: false, vertical: true)
                            .modifier(quiet(focusing))
                            .transition(swap)
                        }
                        if !group.examples.isEmpty {
                            ReorderList(items: group.examples, quiet: focusing, focus: rewriting ?? redoing, grips: false,
                                        dragging: $reordering, onMove: { _, _ in }) { ex in
                                let quote = Self.highlighting(word.text, in: "“\(ex.text.capitalizedFirst)”", language: word.language)
                                editRow(ex.id, quote, lines: ex.lines, hangs: hangs, sub: nested, grip: false,
                                        current: ex.text, remove: "Remove example",
                                        onRemove: {
                                            removing(ex.text) {
                                                mutate(keepUndo: true) { $0.examples.removeAll { $0.id == ex.id } }
                                            }
                                        })
                            }
                        }
                        groupAdd(group.senseID, button: c.senses.isEmpty)
                    }
                    .zIndex(group.examples.contains { $0.id == redoing } ? 1 : 0)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .zIndex(redoing != nil ? 1 : 0)
            entryField(for: .usage, placeholder: "Your example")
        }
    }

    private func meaningHeader(_ sense: CuratedSense, letter: Int?) -> some View {
        let text = Text(sense.definition.capitalizedFirst)
            .font(Self.editFont)
            .foregroundStyle(.ink2)
        return HStack(alignment: .top, spacing: 8) {
            Group {
                if let letter { Self.lettered(letter) { text } } else { text }
            }
            .padding(.top, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            let busy = generatingExample(for: sense.id)
            Button { generateExample(for: sense.id) } label: {
                ZStack {
                    if busy {
                        AISparkle(size: 16, pulsing: true).transition(soft)
                    } else {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: Theme.glyphWeight))
                            .foregroundStyle(.ink3)
                            .transition(soft)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .disabled(aiState(.usage) == .working)
            .animation(.strongEaseOut(0.2), value: busy)
            .padding(.top, -2)
            .padding(.trailing, -14)
            .opacity(typingEntry ? 0 : 1)
            .allowsHitTesting(!typingEntry)
            .accessibilityLabel(letter.map { "Generate an example for (\(Self.letter($0)))" } ?? "Generate an example")
        }
        .modifier(quiet(redoing != nil))
    }

    private func generateExample(for senseID: UUID?) {
        writeWithAI(.usage, slot: ExampleSlot(senseID: senseID, count: 1))
    }

    private func generatingExample(for senseID: UUID?) -> Bool {
        aiState(.usage) == .working && exampleSlot.map { $0.senseID == senseID } == true
    }

    @ViewBuilder
    private func groupAdd(_ senseID: UUID?, button: Bool) -> some View {
        if button && !typingEntry {
            Button { generateExample(for: senseID) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    ZStack {
                        if generatingExample(for: senseID) {
                            AISparkle(size: 13, pulsing: true).transition(soft)
                        } else {
                            Text(Image(systemName: "plus")).font(.system(size: 13, weight: .bold)).transition(soft)
                        }
                    }
                    Text("Add")
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.inkAction)
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))
            .disabled(aiState(.usage) == .working)
            .animation(.strongEaseOut(0.2), value: generatingExample(for: senseID))
            .accessibilityLabel("Generate an example")
            .modifier(quiet(redoing != nil))
            .transition(soft)
        }
    }

    private func groupsTheirOwnAdd(_ target: AITarget) -> Bool {
        target == .usage && (!editList.examples.isEmpty || !editList.senses.isEmpty)
    }

    @ViewBuilder
    private func entryField(for target: AITarget, placeholder: String) -> some View {
        if writingInto == target {
            entryField($entryDraft, placeholder: placeholder) { addEntry(target) }
                .padding(.leading, 32)
                .background { RaisedPlate() }
                .transition(soft)
        }
    }

    private func entryButtons(_ target: AITarget) -> some View {
        VStack(alignment: .trailing, spacing: 10) {
            if !typingEntry {
                HStack(spacing: 8) {
                    if !groupsTheirOwnAdd(target) {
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
                    }
                    if !(translated && target == .definitions) { aiButton(target, big: false) }
                }
                .modifier(quiet(redoing != nil))
                .transition(soft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func addEntry(_ target: AITarget) {
        toaster.clearUndo()
        let text = entryDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        entryDraft = ""
        fieldFocused = false
        withAnimation(Self.change) { writingInto = nil }
        rewriting = nil
        guard !text.isEmpty else { return }
        switch target {
        case .definitions: mutate { $0.senses.append(CuratedSense(partOfSpeech: "", definition: text)) }
        case .usage: mutate { [writingSense] c in c.addExample(text, to: writingSense) }
        case .synonyms, .antonyms, .related, .origin: break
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

    private func aiState(_ target: AITarget) -> AIState {
        holding.contains(target) ? .working : ai[target] ?? .idle
    }

    private func aiButton(_ target: AITarget, big: Bool) -> some View {
        let working = aiState(target) == .working
        return Button { writeWithAI(target) } label: {
            Group {
                if big {
                    HStack(spacing: 6) {
                        AISparkle(size: 15, pulsing: working)
                        ZStack(alignment: .leading) {
                            Text("Generating…").hidden()
                            let label = working ? "Generating…" : "Generate"
                            Text(label).id(label).transition(soft)
                        }
                    }
                    .font(BigPill.font)
                    .foregroundStyle(.ink)
                    .padding(.leading, BigPill.iconLead)
                    .padding(.trailing, BigPill.padding)
                    .frame(height: BigPill.height)
                    .background(Theme.control, in: Capsule())
                    .contentShape(Capsule())
                } else {
                    SmallAction(systemImage: nil, title: "Generate", sparkle: true, pulsing: working)
                }
            }
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(working)
        .animation(.strongEaseOut(0.2), value: working)
        .transition(soft)
    }

    private var history: String {
        details?.etymology?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func useDictionaryOrigin() {
        let text = OriginTrail.dictionaryText(history, trail: trail)
        toaster.clearUndo()
        withAnimation(Self.change) {
            word.origin = WordOrigin(text: text, relatives: [])
            ai[.origin] = .idle
        }
        try? context.save()
    }

    private func forgetKeyProblems() {
        withAnimation(.strongEaseOut(0.2)) {
            for (target, problem) in problems where problem == .noAI || problem == .badKey {
                if ai[target] == .failed { ai[target] = .idle }
                problems[target] = nil
            }
        }
    }

    private func failToast(_ target: AITarget, _ problem: AIFailure) -> Toast {
        switch problem {
        case .offline, .dropped: return .failed("You’re offline")
        case .busy: return .failed("The AI is busy. Try again in a moment.")
        case .noAI: return .note("Needs an AI key. Add one in Settings.")
        case .badKey: return .failed("Your AI key didn’t work")
        case .silent: return .failed("The AI didn’t answer. Try again.")
        case .nothing: break
        }
        return switch target {
        case .definitions, .usage: .note("No good matches found")
        case .synonyms: .note("No \(several(.synonyms)) found")
        case .antonyms: .note("No \(several(.antonyms)) found")
        case .related: .note("No related words found")
        case .origin: .note("No origin found")
        }
    }

    private static var fakeAI: (any Explainer)? {
        #if DEBUG
        if let failing = FailingAI.asked { return failing }
        if ProcessInfo.processInfo.arguments.contains("-fakeAI") { return FakeQuizAI.shared }
        #endif
        return nil
    }

    private func piece(for target: AITarget) -> LightPiece {
        switch target {
        case .definitions: .definitions
        case .usage: .examples(exampleSlot?.senseID.flatMap { id in editList.senses.firstIndex { $0.id == id } } ?? 0)
        case .synonyms: .similar
        case .antonyms: .opposite
        case .related: .related
        case .origin: .origin
        }
    }

    private func section(of piece: LightPiece) -> Int {
        guard style != .pile else {
            return switch piece {
            case .definitions: 0
            case .examples(let i): i
            case .similar, .related: pileIndex(of: Chunk.synonymsID)
            case .opposite: pileIndex(of: Chunk.antonymsID)
            case .origin: pileIndex(of: "origin")
            }
        }
        let id = switch piece {
        case .definitions, .examples: Chunk.meaningID
        case .similar, .opposite, .related: Chunk.relatedID
        case .origin: "origin"
        }
        return Self.tabs(chunks(tabbed: true)).firstIndex { $0.id == id } ?? 0
    }

    private func isEmpty(_ piece: LightPiece) -> Bool {
        switch piece {
        case .similar: return relatives(.synonyms).isEmpty
        case .opposite: return relatives(.antonyms).isEmpty
        case .related: return relatives(.synonyms).isEmpty && relatives(.antonyms).isEmpty
        case .origin: return word.origin == nil
        case .definitions, .examples:
            for chunk in chunks(tabbed: true) {
                if piece == .definitions, case .definitions(let defs) = chunk.kind { return defs.isEmpty }
                if case .examples(let i) = piece, case .usage(let all, _) = chunk.kind { return !all.contains { ($0.index ?? 0) == i } }
            }
            return true
        }
    }

    private func inSight(_ piece: LightPiece) -> Bool {
        let card = section(of: piece)
        guard usesSheet, !writer.isOpen, openWord == nil, stagePick == nil, collecting == nil, isEmpty(piece),
              usesCards || pile.landed,
              !cardTrack.busy, cardTrack.section == card, abs(cardTrack.at - CGFloat(card)) < 0.01,
              opening.map({ $0.stage == .page && abs($0.pull) < 1 }) ?? true else { return false }
        if usesCards, case .examples(let i) = piece { return cardTrack.page == i }
        return true
    }

    private func startLight(_ target: AITarget) {
        guard usesSheet else { return }
        let piece = piece(for: target)
        light.begin(piece, on: section(of: piece))
        Task { await GenerateLight.precompile() }
    }

    private func passLight() {
        let working = ai.filter { $0.value == .working }.map(\.key)
        guard editing else {
            light.handOver()
            if !ai.values.allSatisfy({ $0 != .working }) { trackGlow(true) }
            return
        }
        if glowRun != nil {
            trackGlow(false)
            glowRun?.failed = true
        }
        for target in working {
            let piece = piece(for: target)
            light.begin(piece, on: section(of: piece), waited: true)
        }
    }

    private func arrive(_ target: AITarget, since asked: Date, on card: @escaping GenerateLight.Reveal,
                        elsewhere: @MainActor () -> Void) async {
        if !usesSheet { await AIPacing.holdMinimum(since: asked) }
        guard usesSheet else {
            elsewhere()
            return settle(target)
        }
        let piece = piece(for: target)
        light.answer(piece) { inSight(piece) } reveal: { lit in
            card(lit)
            @MainActor func rest() {
                ai[target] = .idle
            }
            if lit { rest() } else { withAnimation(.strongEaseOut(0.2)) { rest() } }
        }
    }

    private func writeWithAI(_ target: AITarget, slot: ExampleSlot? = nil) {
        guard ai[target] != .working else { return }
        let retry = ai[target] == .failed
        let selected = Engine.resolve(Engine(rawValue: engineRaw) ?? .automatic)
        let explainer: any Explainer = Self.fakeAI ?? ((target == .origin || retry) ? (Engine.cloud() ?? selected) : selected)
        let backup: (any Explainer)? = target == .origin || Self.fakeAI != nil || explainer is AppleExplainer ? nil : AppleExplainer()
        @MainActor func fail(_ problem: AIFailure) {
            light.fail(piece(for: target))
            withAnimation(.strongEaseOut(0.2)) {
                ai[target] = .failed
                problems[target] = problem
            }
            if editing { toaster.show(failToast(target, problem)) }
        }
        if target == .usage { exampleSlot = slot }
        guard Engine.working(explainer) else {
            if target == .origin { Task { trail = await OriginTrail.follow(history, of: word.text, in: word.language) } }
            return fail(.noAI)
        }
        if target == .usage { return generateExamples(with: explainer, backup: backup, only: slot, fail: fail) }
        if target == .related { return generateRelated(with: explainer, backup: backup, fail: fail) }
        let term = word.text, language = word.language, named = language.naming(term)
        let definitions = editList.senses.map(\.definition)
        let history = history
        begin(target)
        let asked = Date.now
        Task {
            @MainActor func run<T>(_ ask: AIAsk, _ parse: (String) -> T?) async -> T? {
                switch await AIRun.answer([ask], from: explainer, backup: backup, usable: { parse($0[0]) }) {
                case .success(let made): return made
                case .failure(let problem):
                    await AIPacing.holdMinimum(since: asked)
                    fail(problem)
                    return nil
                }
            }
            let show: GenerateLight.Reveal, elsewhere: @MainActor () -> Void
            switch target {
            case .usage, .related: return
            case .definitions:
                let ask = AIAsk(instructions: DefinitionPrompt.instructions(for: language),
                                prompt: DefinitionPrompt.user(word: named, existing: definitions), fix: DefinitionPrompt.fix)
                guard let new = await run(ask, { text in
                    let new = DefinitionPrompt.parse(text, existing: definitions)
                    return new.isEmpty ? nil : new
                }) else { return }
                let senses = new.map { CuratedSense(partOfSpeech: "", definition: $0) }
                show = { lit in mutate(animated: !lit) { $0.senses += senses } }
                elsewhere = {
                    writeIn(senses.map { ($0.id, $0.definition.capitalizedFirst) }) { mutate { c in c.senses += senses } }
                }
            case .synonyms, .antonyms:
                let kind: Relation = target == .antonyms ? .antonyms : .synonyms
                @MainActor func listed() -> [String] {
                    ((kind == .antonyms ? details?.antonyms : details?.synonyms) ?? []) + (suggested[kind] ?? [])
                }
                let ask = RelatedPrompt.ask(word: named, meanings: definitions, opposite: kind == .antonyms,
                                            existing: listed(), language: language)
                guard let new = await run(ask, { text in
                    let new = Array(RelatedPrompt.parse(text, word: term, existing: listed()).prefix(room(for: kind)))
                    return new.isEmpty ? nil : new
                }) else { return }
                show = { lit in keepTogether([(kind, new)], animated: !lit || kind == .antonyms) }
                elsewhere = {
                    if editing { dealIn(new, to: kind) } else { keepOneByOne(new.map { (kind, $0) }) }
                }
            case .origin:
                let steps = await OriginTrail.follow(history, of: term, in: language)
                trail = steps
                let ask = AIAsk(instructions: OriginPrompt.instructions(for: language),
                                prompt: OriginPrompt.user(word: named, definitions: definitions, etymology: history, trail: steps),
                                fix: history.isEmpty ? .stop : .instructions(OriginPrompt.instructions(for: language, retell: true)))
                guard let origin = await run(ask, { text in
                    OriginPrompt.parse(text, word: term).flatMap { OriginTrail.shallow($0.text, trail: steps) ? nil : $0 }
                }) else { return }
                @MainActor func write(_ animated: Bool) {
                    toaster.clearUndo()
                    if animated { withAnimation(Self.change) { word.origin = origin } } else { word.origin = origin }
                    try? context.save()
                }
                show = { write(!$0) }
                elsewhere = { write(true) }
            }
            await arrive(target, since: asked, on: show, elsewhere: elsewhere)
        }
    }

    private func begin(_ target: AITarget) {
        glowTargets.insert(target)
        withAnimation(.strongEaseOut(0.2)) { ai[target] = .working }
        startLight(target)
    }

    private func settle(_ target: AITarget) {
        if target != .origin && !reduceMotion { hold(target) }
        withAnimation(.strongEaseOut(0.2)) {
            ai[target] = .idle
        }
    }

    private func room(for kind: Relation) -> Int {
        kind == .antonyms ? max(0, RelatedList.opposites - relatives(kind).count - (suggested[kind] ?? []).count) : .max
    }

    private func generateRelated(with explainer: any Explainer, backup: (any Explainer)?, fail: @escaping @MainActor (AIFailure) -> Void) {
        let term = word.text, language = word.language
        let meanings = editList.senses.map(\.definition)
        let asks = [false, true].map {
            RelatedPrompt.ask(word: language.naming(term), meanings: meanings, opposite: $0, existing: [], language: language)
        }
        begin(.related)
        let asked = Date.now
        Task {
            let reply = await AIRun.answer(asks, from: explainer, backup: backup) { texts -> ([String], [String])? in
                let similar = RelatedPrompt.parse(texts[0], word: term, existing: [])
                let opposite = Array(RelatedPrompt.parse(texts[1], word: term, existing: similar).prefix(room(for: .antonyms)))
                return similar.isEmpty && opposite.isEmpty ? nil : (similar, opposite)
            }
            switch reply {
            case .failure(let problem):
                await AIPacing.holdMinimum(since: asked)
                fail(problem)
            case .success(let (similar, opposite)):
                await arrive(.related, since: asked) { lit in
                    keepTogether([(.synonyms, similar), (.antonyms, opposite)], animated: !lit)
                } elsewhere: {
                    keepOneByOne(similar.map { (.synonyms, $0) } + opposite.map { (.antonyms, $0) })
                }
            }
        }
    }

    private func generateExamples(with explainer: any Explainer, backup: (any Explainer)?, only: ExampleSlot?,
                                  fail: @escaping @MainActor (AIFailure) -> Void) {
        let term = word.text, language = word.language
        let start = editList
        let existing = start.examples.map(\.text)
        let slots = only.map { [$0] } ?? ExampleSlots.pick(start)
        let asks = slots.map { slot in
            let meaning = slot.senseID.flatMap { id in start.senses.first { $0.id == id }?.definition }
            let others = start.senses.filter { $0.id != slot.senseID }.map(\.definition)
            return AIAsk(instructions: ExamplePrompt.instructions(for: language),
                         prompt: ExamplePrompt.user(word: language.naming(term), meaning: meaning, otherMeanings: others,
                                                    existing: existing, count: slot.count),
                         fix: ExamplePrompt.fix(term))
        }
        begin(.usage)
        let asked = Date.now
        Task {
            let reply = await AIRun.answer(asks, from: explainer, backup: backup) { texts -> [CuratedExample]? in
                let results = zip(slots, texts).map { slot, text in
                    (slot: slot, sentences: ExamplePrompt.parse(text, word: term, existing: existing, count: slot.count,
                                                                language: language))
                }
                let new = ExampleSlots.assemble(results, into: editList)
                return new.isEmpty ? nil : new
            }
            switch reply {
            case .failure(let problem):
                await AIPacing.holdMinimum(since: asked)
                fail(problem)
            case .success(let new):
                let rows = new.flatMap { ex in
                    [(ex.id, "“\(ex.text.capitalizedFirst)”")]
                        + [ex.lines?.latin, ex.lines?.english].compactMap { $0.map { (UUID(), $0.capitalizedFirst) } }
                }
                await arrive(.usage, since: asked) { lit in
                    mutate(animated: !lit) { c in c.examples += ExampleSlots.keeping(new, in: c) }
                } elsewhere: {
                    writeIn(rows) { mutate { c in c.examples += ExampleSlots.keeping(new, in: c) } }
                }
            }
        }
    }

    private func hold(_ target: AITarget) {
        holding.insert(target)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.writeDelay))
            withAnimation(.strongEaseOut(0.2)) { _ = holding.remove(target) }
        }
    }

    private func writeIn(_ rows: [(id: UUID, text: String)], insert: @escaping () -> Void) {
        guard !reduceMotion else { return insert() }
        var still = Transaction()
        still.disablesAnimations = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.writeDelay))
            withTransaction(still) {
                for row in rows {
                    written[row.id] = 0
                    writtenWords[row.id] = WordHighlight.wordMap(row.text)
                    toolsWaiting.insert(row.id)
                    streamByText[row.text] = row.id
                }
            }
            insert()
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
                        if streamByText[row.text] == row.id { streamByText[row.text] = nil }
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

    private static let writeDelay = 0.8
    private static func dealGap(_ i: Int) -> Int { [70, 55, 45][safe: i - 1] ?? 40 }

    private func streamed(_ text: String, unquoted: Bool = false) -> WordHighlight? {
        guard let id = streamByText[text] else { return nil }
        let words = writtenWords[id] ?? []
        return WordHighlight(fill: Theme.highlight, elapsed: written[id] ?? WordHighlight.all,
                             words: unquoted ? Array(words.dropFirst()) : words)
    }

    private func keepOneByOne(_ words: [(kind: Relation, text: String)]) {
        let kinds = Set(words.map(\.kind))
        guard !reduceMotion else {
            grown.formUnion(kinds.filter { relatives($0).isEmpty })
            for kind in kinds { keep(words.filter { $0.kind == kind }.map(\.text), in: kind) }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.writeDelay))
            grown.formUnion(kinds.filter { relatives($0).isEmpty })
            expecting = kinds.filter { $0 != words.first?.kind }
            for (i, w) in words.enumerated() {
                if i > 0 { try? await Task.sleep(for: .milliseconds(Self.dealGap(i))) }
                keep([w.text], in: w.kind)
                expecting.remove(w.kind)
            }
        }
    }

    private func keepTogether(_ words: [(kind: Relation, texts: [String])], animated: Bool) {
        toaster.clearUndo()
        grown.formUnion(words.filter { !$0.texts.isEmpty && relatives($0.kind).isEmpty }.map(\.kind))
        var d = details ?? WordDetails()
        for (kind, texts) in words { d.keep(texts, asOpposites: kind == .antonyms) }
        if animated { withAnimation(Self.change) { details = d } } else { details = d }
        word.details = d
        try? context.save()
    }

    private func dealIn(_ words: [String], to kind: Relation) {
        guard !reduceMotion else {
            withAnimation(Self.change) { suggested[kind, default: []] += words }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.writeDelay))
            for (i, w) in words.enumerated() {
                if i > 0 { try? await Task.sleep(for: .milliseconds(Self.dealGap(i))) }
                guard editing else { return }
                withAnimation(Self.move) { suggested[kind, default: []].append(w) }
            }
        }
    }


    private func bottomBar(_ list: [Chunk], _ index: Int) -> some View {
        SectionDots(titles: list.map { $0.title }, current: index) { pickSection($0) }
            .frame(height: Self.sectionBarHeight)
    }

    private func pickSection(_ target: Int) {
        let list = chunks
        guard list.indices.contains(target), target != position(in: list) else { return }
        let from = slot ?? homeSlot(position(in: list), in: list)
        move(to: from - from % list.count + target, in: list)
    }

    private func page(_ chunk: Chunk) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Self.labelGap) {
                sectionLabel(chunk.title, motif: usesStack ? nil : Self.motif(for: chunk))
                    .modifier(quiet(focusing))
                chunkView(chunk)
            }
        }
        .modifier(quiet(focusing && typingSection != chunk.id))
        .environment(\.motifSkipEntrance, chunk.id == landedInto)
    }

    private func sectionLabel(_ text: String, motif: SectionMotif.Kind?) -> some View {
        HStack(spacing: 11) {
            if let motif { SectionMotif(kind: motif, size: 32, still: editing) }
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
        case .related(_, .antonyms): .antonyms
        case .related, .relatives: .synonyms
        case .origin: .origin
        }
    }

    private static let labelGap: CGFloat = 28
    private static let sectionBarHeight: CGFloat = 40

    private func pageStack(_ list: [Chunk], _ index: Int) -> some View {
        pager(list)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { glowAnchor = $0 }
            .onChange(of: ai.values.contains(.working)) { _, working in trackGlow(working) }
    }

    private func cardStack(_ list: [Chunk], _ index: Int) -> some View {
        let shown = list[index]
        let pages = meaningCount(shown)
        return CardStack(count: list.count, current: index, onPick: { pickStacked($0) }, paged: pages > 1,
                         onSwipeX: { dragMeaning(shown.id, pages, $0) },
                         onSwipeXEnd: { endMeaning(shown.id, pages, $0, $1) },
                         onTap: { pickMeaning(shown.id, ((meaningPage[shown.id] ?? 0) + 1) % max(1, pages)) },
                         opening: opening, onPull: opening != nil && pullsShut ? { opening?.drag($0) } : nil,
                         onPullEnd: { opening?.release($0, landed: onPulledShut) }) { i, shift in
            let n = meaningCount(list[i])
            SectionCard(shift: shift, fogged: focusing, footer: n > 1 ? meaningFooter(list[i].id, n) : nil, opening: opening) {
                if n > 1 { pagedPage(list[i]) } else { page(list[i]) }
            }
            .modifier(OpeningBody(opening: opening, on: i == index))
        }
        .modifier(StackPull(opening: opening))
        .padding(.horizontal, -8)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { opening?.settle(card: $0) }
        .padding(.bottom, Self.cardFoot)
        .onGeometryChange(for: CGRect.self) { g in
            let r = g.frame(in: .global)
            return CGRect(x: r.minX.rounded(), y: r.minY.rounded(), width: r.width.rounded(),
                          height: (r.height - Self.cardFoot).rounded())
        } action: { glowAnchor = $0 }
        .onChange(of: ai.values.contains(.working)) { _, working in trackGlow(working) }
    }

    private func tabbedCards(_ list: [Chunk], _ index: Int, _ all: [Chunk]) -> some View {
        WordCards(cards: list.map { wordCard($0, in: all) }, track: cardTrack, current: index,
                  onPick: { if let id = list[safe: $0]?.id { currentID = id } }, opening: opening,
                  onPull: opening == nil ? nil : { opening?.drag($0) },
                  onPullEnd: { opening?.release($0, landed: onPulledShut) },
                  onPlace: {
                      opening?.settle(card: $0)
                      place($0)
                  },
                  pose: writer.pose,
                  keys: AnyView(EntryKeys(writer: writer, onDone: { closeEntry(keeping: true) },
                                          onCancel: { closeEntry(keeping: false) })),
                  light: light,
                  onOutside: { closeEntry(keeping: true) })
            .padding(.horizontal, -32)
    }

    private var senseCount: Int { max(1, word.shownSenses(tags: pageTags).count) }

    private func pileIndex(of id: String) -> Int {
        switch id {
        case Chunk.synonymsID: senseCount
        case Chunk.antonymsID: senseCount + 1
        case "origin": senseCount + 2
        default: 0
        }
    }

    private func cardPile(_ all: [Chunk]) -> some View {
        let cards = pileCards(all), meanings = cards.count - (translated ? 2 : 3)
        return WordPile(cards: cards, track: pile, onPick: { index in
            guard !editing else { return }
            picked.id = index.map { $0 < meanings ? Chunk.meaningID : cards[$0].id } ?? Chunk.meaningID
        }, opening: opening,
                        onPull: opening == nil ? nil : { opening?.drag($0) },
                        onPullEnd: { opening?.release($0, landed: onPulledShut) },
                        onPlace: { place($0) },
                        pose: writer.pose?.alone,
                        keys: AnyView(EntryKeys(writer: writer, onDone: { closeEntry(keeping: true) },
                                                onCancel: { closeEntry(keeping: false) })),
                        light: light, glow: glowAnchor,
                        onOutside: { closeEntry(keeping: true) })
            .padding(.horizontal, -32)
            .onAppear { light.apart = true }
    }

    private func pileCards(_ all: [Chunk]) -> [WordCard] {
        var out: [WordCard] = []
        for chunk in all {
            switch chunk.kind {
            case .definitions(let defs):
                let pages = wordCard(chunk, in: all).pages, name = translated ? "Translation" : "Definition"
                for (i, page) in pages.enumerated() {
                    let count = pages.count > 1 ? "\(i + 1) of \(pages.count)" : nil
                    let title = [name, count].compactMap(\.self).joined(separator: " ")
                    out.append(WordCard(id: chunk.id + "\(i)", title: title, mark: .definitions,
                                        pages: [titled(page, PileTitle(text: name, mark: .definitions, count: count), lent: i == 0)],
                                        spoken: "\(title). \(defs[safe: i] ?? "None yet")"))
                }
            case .related(let words, let kind):
                let page = WordCard.Page(top: AnyView(relatedGroup(kind, words)), padTop: WordCards.notePad)
                out.append(WordCard(id: chunk.id, title: chunk.title, mark: kind == .antonyms ? .antonyms : .synonyms, pages: [page],
                                    spoken: "\(chunk.title). \(words.isEmpty ? "None yet" : words.joined(separator: ", "))"))
            case .origin(let origin):
                let text = origin?.text.replacingOccurrences(of: "*", with: "") ?? "None yet"
                out.append(WordCard(id: chunk.id, title: chunk.title, mark: .origin,
                                    pages: wordCard(chunk, in: all).pages.map {
                                        titled($0, PileTitle(text: chunk.title, mark: .origin))
                                    },
                                    spoken: "\(chunk.title). \(text)"))
            case .usage, .relatives: break
            }
        }
        return out
    }

    private var deckTextMatches: Bool {
        let card = pile.first.size, all = chunks
        guard !translated, writer.pose == nil, !light.open.contains(.definitions), card.width > 0,
              let text = word.primaryDefinition, case .definitions(let shown)? = all.first?.kind, shown.first == text else { return false }
        var examples: [Example] = []
        for case .usage(let list, _) in all.map(\.kind) { examples = list.filter { ($0.index ?? 0) == 0 } }
        return MeaningFit.fits(text, with: examples, in: card.height, column: MeaningFit.column(of: card.width))
            && MeaningFit.sameLines(text, titled: word.title, on: card.width)
    }

    private func titled(_ page: WordCard.Page, _ title: PileTitle, lent: Bool = false) -> WordCard.Page {
        var page = page
        page.top = AnyView(VStack(alignment: .leading, spacing: CardPose.titleGap) {
            title
            page.top.modifier(TextLent(opening: lent ? opening : nil))
        })
        page.padTop = WordCards.notePad
        return page
    }

    private func place(_ card: CGRect) {
        glowAnchor = CGRect(x: card.minX.rounded(), y: card.minY.rounded(), width: card.width.rounded(), height: card.height.rounded())
        writer.box = card
        light.size = card.size
    }

    private func wordCard(_ chunk: Chunk, in all: [Chunk]) -> WordCard {
        let mark = Self.motif(for: chunk) ?? .definitions
        let pages: [WordCard.Page]
        switch chunk.kind {
        case .definitions(let defs) where defs.isEmpty:
            pages = [WordCard.Page(top: AnyView(meaningTop(nil, with: [])), foot: AnyView(meaningFoot([], of: nil)),
                                   padTop: WordCards.notePad, padBottom: WordCards.notePad)]
        case .definitions(let defs):
            var examples: [Example] = []
            for case .usage(let list, _) in all.map(\.kind) { examples = list }
            pages = defs.enumerated().map { i, d in
                let own = examples.filter { ($0.index ?? 0) == i }
                return WordCard.Page(top: i == 0 ? AnyView(meaningTop(d, with: own)) : AnyView(sheetMeaning(d, with: own)),
                              foot: i == 0 ? AnyView(meaningFoot(own, of: 0)) : AnyView(sheetExamples(own, of: i)),
                              padTop: WordCards.meaningPad, padBottom: WordCards.notePad)
            }
        case .usage:
            pages = []
        case .related:
            pages = []
        case .relatives(let similar, let opposite):
            let split = writer.isOpen || !similar.isEmpty || !opposite.isEmpty
            pages = [WordCard.Page(top: AnyView(relatedTop(similar, split: split)),
                                   foot: AnyView(relatedFoot(opposite, split: split)),
                                   padTop: WordCards.notePad)]
        case .origin(let origin):
            pages = [WordCard.Page(top: AnyView(originTop(origin)),
                                   foot: origin?.relatives.isEmpty == true ? nil : AnyView(originFoot(origin)),
                                   padTop: WordCards.notePad)]
        }
        return WordCard(id: chunk.id, title: chunk.title, mark: mark, pages: pages)
    }

    private func arriving(_ piece: LightPiece) -> AnyTransition {
        light.open.contains(piece) ? .asymmetric(insertion: .identity, removal: swapOut) : swap
    }

    private func lit(_ piece: LightPiece) -> LensOpening { LensOpening(light: light, piece: piece) }

    private func waiting(_ note: String, _ target: AITarget, _ piece: LightPiece, sense: Int? = nil,
                         font: Font = Theme.detailDefinitionFont, trail: CGFloat = 0, top: CGFloat = 0) -> some View {
        emptyReadingSection(note, target: target, sense: sense, font: font, opening: light.open.contains(piece))
            .modifier(LensWipe(light: light, piece: piece))
            .padding(.trailing, trail)
            .padding(.top, top)
            .transition(swap)
    }

    private func meaningTop(_ text: String?, with examples: [Example]) -> some View {
        ZStack(alignment: .topLeading) {
            if let text { sheetMeaning(text, with: examples).modifier(lit(.definitions)).transition(arriving(.definitions)) }
            if text == nil || light.open.contains(.definitions) {
                waiting("No definitions yet", .definitions, .definitions, trail: WordCards.textTrail,
                        top: text == nil ? 0 : WordCards.notePad - WordCards.meaningPad)
            }
        }
    }

    private func meaningFoot(_ examples: [Example], of sense: Int?) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let sense { sheetExamples(examples, of: sense).modifier(lit(.definitions)).transition(arriving(.definitions)) }
        }
    }

    private func originTop(_ origin: WordOrigin?) -> some View {
        ZStack(alignment: .topLeading) {
            if let origin { OriginText(text: origin.text).modifier(lit(.origin)).transition(arriving(.origin)) }
            if origin == nil || light.open.contains(.origin) { waiting("No origin added yet", .origin, .origin) }
        }
        .padding(.trailing, WordCards.textTrail)
    }

    private func originFoot(_ origin: WordOrigin?) -> some View {
        ZStack(alignment: .topLeading) {
            if let words = origin?.relatives, !words.isEmpty {
                sameRoot(words).modifier(lit(.origin)).transition(arriving(.origin))
            }
        }
    }

    private func sheetMeaning(_ text: String, with examples: [Example]) -> some View {
        MeaningRoom(text: text, examples: examples, translated: translated) { small in
            let font = small ? Theme.sheetOriginFont : Theme.sheetMeaningFont
            Group {
                if translated {
                    translation(text, font: font)
                } else {
                    Text(text.capitalizedFirst)
                        .font(font)
                        .tracking(Theme.definitionTracking)
                        .modifier(StreamIn(renderer: streamed(text.capitalizedFirst)))
                        .modifier(PileInk.text())
                }
            }
            .lineSpacing(small ? Theme.sheetOriginSpacing : Theme.sheetMeaningSpacing)
        }
        .padding(.trailing, WordCards.textTrail)
    }

    private func sheetExamples(_ examples: [Example], of sense: Int) -> some View {
        let piece = LightPiece.examples(sense), paged = style == .pile && examples.count > 1
        return ZStack(alignment: .bottomLeading) {
            if !examples.isEmpty {
                Group {
                    if paged {
                        PileExamples(track: pile.examples(of: sense), spoken: examples.map(\.spoken)) { sheetExample(examples[$0]) }
                    } else {
                        VStack(alignment: .leading, spacing: 20) {
                            ForEach(Array(examples.enumerated()), id: \.offset) { _, example in
                                sheetExample(example)
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel(example.spoken)
                            }
                        }
                    }
                }
                .modifier(lit(piece))
                .transition(arriving(piece))
            }
            if examples.isEmpty || light.open.contains(piece) {
                waiting("No examples yet", .usage, piece, sense: sense, font: Theme.sheetSmallFont)
                    .frame(maxWidth: WordCards.readingWidth, alignment: .leading)
            }
        }
        .frame(maxWidth: paged ? WordCards.pagedWidth : WordCards.readingWidth, alignment: .leading)
        .padding(.trailing, WordCards.textTrail)
    }

    private func sheetExample(_ example: Example) -> some View {
        let text = example.text.capitalizedFirst
        return VStack(alignment: .leading, spacing: 0) {
            Self.highlighting(word.text, in: text, language: word.language, marked: false)
                .font(Theme.sheetSmallFont.italic())
                .foregroundStyle(example.lines == nil ? Color.ink3 : Color.ink2)
                .modifier(StreamIn(renderer: streamed("“\(text)”", unquoted: true)))
            if let latin = example.lines?.latin?.capitalizedFirst {
                Text(latin)
                    .font(Theme.exampleLatinFont)
                    .foregroundStyle(.ink4)
                    .padding(.top, 8)
                    .modifier(StreamIn(renderer: streamed(latin)))
            }
            if let english = example.lines?.english?.capitalizedFirst {
                Text(english)
                    .font(Theme.sheetSmallFont)
                    .foregroundStyle(.ink3)
                    .padding(.top, 10)
                    .modifier(StreamIn(renderer: streamed(english)))
            }
        }
        .tracking(Theme.definitionTracking)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func relatedTop(_ words: [String], split: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            if split {
                relatedGroup(.synonyms, words).modifier(lit(.related)).transition(arriving(.related))
            } else if detailsLoading {
                TileSkeleton().transition(.opacity)
            }
            if light.open.contains(.related) || !split && !detailsLoading {
                waiting("No related words yet", .related, .related, trail: WordCards.textTrail)
            }
        }
    }

    @ViewBuilder
    private func relatedFoot(_ words: [String], split: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            if split { relatedGroup(.antonyms, words).modifier(lit(.related)).transition(arriving(.related)) }
        }
    }

    private func relatedGroup(_ kind: Relation, _ known: [String]) -> some View {
        let words = merge(known, writer.added[kind] ?? []), writing = writer.kinds.contains(kind), alone = style == .pile
        let waits = words.isEmpty && expecting.contains(kind), piece: LightPiece = kind == .antonyms ? .opposite : .similar
        return VStack(alignment: .leading, spacing: CardPose.headGap) {
            if alone {
                PileTitle(text: title(of: kind), mark: kind == .antonyms ? .antonyms : .synonyms)
            } else {
                groupLabel(title(of: kind))
            }
            ZStack(alignment: .topLeading) {
                if writing || !words.isEmpty {
                    groupWords(words, kind: kind, writing: writing).modifier(lit(piece)).transition(arriving(piece))
                } else if !waits, detailsLoading {
                    PileGrow(track: pileTrack) { TileSkeleton(grown: $0) }
                        .transition(.opacity)
                }
                if light.open.contains(piece) || !writing && words.isEmpty && !waits && !detailsLoading {
                    waiting("None yet", Self.target(for: kind), piece, font: alone ? Theme.detailDefinitionFont : Theme.sheetSmallFont,
                            trail: WordCards.textTrail)
                }
            }
            .modifier(GroupRoom(empty: words.isEmpty, held: writing || grown.contains(kind)))
        }
        .opacity(waits ? 0 : 1)
        .modifier(SetAside(on: writer.isOpen && !writing))
    }

    private struct GroupRoom: ViewModifier {
        let empty: Bool
        let held: Bool
        @Environment(\.pileCopy) private var copy

        private static let open = 2 * WordTile.height + CardPose.tileGap
        private static let small: CGFloat = 88

        func body(content: Content) -> some View {
            content.frame(minHeight: copy ? empty ? Self.small : nil : empty || held ? Self.open : nil, alignment: .topLeading)
        }
    }

    private var pileTrack: PileTrack? { style == .pile ? pile : nil }

    private func groupWords(_ words: [String], kind: Relation, writing: Bool = false) -> some View {
        PileTiles(track: pileTrack, words: words) { tiles(words, kind: kind, writing: writing) }
    }

    private func groupLabel(_ text: String) -> some View {
        Text(text)
            .font(Theme.sheetLabelFont)
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.ink3)
            .frame(height: CardPose.label)
            .accessibilityAddTraits(.isHeader)
    }

    private func openEntry(_ kinds: [Relation]) {
        guard !cardTrack.busy else { return }
        opening?.finish()
        light.leave()
        toaster.clearUndo()
        writer.open(kinds, for: word.text, calm: reduceMotion)
    }

    private func closeEntry(keeping: Bool) {
        guard writer.isOpen else { return }
        let typed = keeping ? writer.finish().filter { !$0.words.isEmpty } : []
        dismissKeyboard()
        guard !typed.isEmpty else { return withAnimation(writer.move) { writer.close() } }
        var d = details ?? WordDetails()
        for (kind, words) in typed { d.keep(words, asOpposites: kind == .antonyms) }
        withAnimation(writer.move) {
            grown.formUnion(typed.map(\.kind))
            details = d
            writer.close()
        }
        word.details = d
        try? context.save()
    }

    private func sameRoot(_ words: [String]) -> some View {
        VStack(alignment: .leading, spacing: CardPose.labelGap) {
            groupLabel("Same root")
            groupWords(words, kind: .roots)
        }
        .modifier(RootsPlace(track: pileTrack))
    }

    private static func tone(of kind: Relation) -> WordTone {
        switch kind {
        case .synonyms: .similar
        case .antonyms: .opposite
        case .roots: .root
        }
    }

    private func tiles(_ words: [String], kind: Relation, writing: Bool = false) -> some View {
        let byText = saved(in: language(of: kind)), tone = style == .pile ? WordTone.plain : Self.tone(of: kind)
        return Group {
            ForEach(words, id: \.self) { w in
                let target = byText[w.lowercased()], typed = writer.wrote.contains(w)
                WordTile(text: w.capitalizedFirst, tone: tone,
                         standing: adding.contains(w) ? .adding : target == nil ? .new : .saved, fresh: typed, pile: pileTrack) {
                    add(w, to: kind)
                } onFolded: {
                    folded.insert(w)
                    settle(w)
                } onTap: {
                    guard !cardTrack.busy else { return }
                    if let target { return openWord = target }
                    stageKind = kind
                    stagePick = SearchPick(text: w, language: language(of: kind), hint: hint(for: kind))
                }
                .modifier(ZoomFrom(id: target?.token ?? "new:" + w, in: pillZoom, fill: target == nil ? tone.dim : tone.deep))
                .allowsHitTesting(!writer.isOpen)
                .transition(typed ? .asymmetric(insertion: .identity, removal: swapOut) : swap)
            }
            if writing {
                EntryTile(writer: writer, kind: kind, tone: tone) { closeEntry(keeping: true) }
                    .transition(.asymmetric(insertion: .identity, removal: swapOut))
            }
        }
    }

    private var translated: Bool { word.language.isForeign }

    private func meaningCount(_ chunk: Chunk) -> Int {
        switch chunk.kind {
        case .definitions(let defs): translated ? min(1, defs.count) : defs.count
        case .usage(let examples, _): examples.count
        case .related, .relatives, .origin: 0
        }
    }

    private func meanings(_ chunk: Chunk) -> [AnyView] {
        switch chunk.kind {
        case .definitions(let defs):
            return defs.map { d in
                AnyView(big(d.capitalizedFirst).modifier(StreamIn(renderer: streamed(d.capitalizedFirst))))
            }
        case .usage(let examples, _):
            return examples.map { ex in AnyView(exampleLine(ex).accessibilityElement(children: .ignore).accessibilityLabel(ex.spoken)) }
        case .related, .relatives, .origin:
            return []
        }
    }

    private func pagedPage(_ chunk: Chunk) -> some View {
        let items = meanings(chunk)
        let p = min(meaningPage[chunk.id] ?? 0, items.count - 1)
        return VStack(alignment: .leading, spacing: Self.labelGap) {
            sectionLabel(chunk.title, motif: usesStack ? nil : Self.motif(for: chunk))
                .modifier(quiet(focusing))
            MeaningPages(count: items.count, current: p, drag: chunk.id == currentID ? meaningDrag : nil,
                         exit: meaningExit) { items[$0] }
        }
        .modifier(quiet(focusing && typingSection != chunk.id))
        .environment(\.motifSkipEntrance, chunk.id == landedInto)
    }

    private func meaningFooter(_ id: String, _ count: Int) -> AnyView {
        AnyView(SectionDots(titles: (1...count).map { "Meaning \($0)" },
                            current: min(meaningPage[id] ?? 0, count - 1)) { pickMeaning(id, $0) }
            .padding(.leading, 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(quiet(focusing)))
    }

    private func pickMeaning(_ id: String, _ target: Int, flung: CGFloat = 0) {
        guard (meaningPage[id] ?? 0) != target else { return }
        withAnimation(reduceMotion ? .strongEaseOut(0.2) : .drawer(0.26)) {
            meaningPage[id] = target
            meaningExit = abs(flung)
            meaningDrag.value = 0
        }
    }

    private func dragMeaning(_ id: String, _ count: Int, _ dx: CGFloat) {
        let p = meaningPage[id] ?? 0
        let atEnd = (dx > 0 && p == 0) || (dx < 0 && p == count - 1)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { meaningDrag.value = reduceMotion ? 0 : (atEnd ? dx * 0.2 : dx) }
    }

    private func endMeaning(_ id: String, _ count: Int, _ dx: CGFloat, _ vx: CGFloat) {
        let p = meaningPage[id] ?? 0
        var next = p
        if (dx < -70 || vx < -500) && p < count - 1 { next += 1 }
        else if (dx > 70 || vx > 500) && p > 0 { next -= 1 }
        if next == p {
            withAnimation(.strongEaseOut(0.2)) { meaningDrag.value = 0 }
        } else {
            pickMeaning(id, next, flung: dx)
        }
    }

    private func pickStacked(_ target: Int) {
        let list = chunks
        guard list.indices.contains(target), list[target].id != currentID else { return }
        if typingEntry { cancelTyping() }
        currentID = list[target].id
    }

    private func trackGlow(_ working: Bool) {
        glowClear?.cancel()
        if working {
            glowRun = GenerateGlowRun(started: .now)
            return
        }
        let targets = glowTargets
        glowTargets = []
        guard glowRun != nil else { return }
        glowRun?.ended = .now
        glowRun?.failed = !targets.isEmpty && targets.allSatisfy { ai[$0] == .failed }
        glowClear = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            glowRun = nil
        }
    }

    private static let cardLead: CGFloat = 16
    private static let cardTrail: CGFloat = 24
    private static let cardSpacing: CGFloat = 8
    private static let cardFoot: CGFloat = 6

    private static let loopBlocks = 5

    private func blocks(_ n: Int) -> Int { n > 1 ? Self.loopBlocks : 1 }


    private func pager(_ list: [Chunk]) -> some View {
        let n = list.count
        let middle = blocks(n) / 2
        return ScrollViewReader { proxy in ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Self.cardSpacing) {
                ForEach(Array(0..<(pagerWidth > 0 ? blocks(n) * n : 0)), id: \.self) { s in
                    SectionCard(scrollable: !reordering, fogged: focusing, footer: cardFooter(list[s % n]),
                                surface: Theme.grey(style.cardGrey)) { page(list[s % n]) }
                        .containerRelativeFrame(.horizontal)
                        .id(s)
                        .accessibilityHidden(s / n != middle)
                }
            }
            .scrollTargetLayout()
            .onAppear { settle(proxy) }
        }
        .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
        .onScrollPhaseChange { _, phase in
            if phase == .idle { recentre() }
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(typingEntry || reordering)
        .scrollPosition(id: Binding(get: { slot }, set: { new in
            guard pagerSettled, let new, n > 0 else { return }
            slot = new
            let id = list[((new % n) + n) % n].id
            if id != currentID { currentID = id }
        }), anchor: .leading)
        .contentMargins(.leading, Self.cardLead, for: .scrollContent)
        .contentMargins(.trailing, Self.cardTrail, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
            pagerWidth = w
            settle(proxy)
        }
        .onChange(of: list.map(\.id)) { _, _ in settle(proxy) }
        }
        .padding(.horizontal, -32)
        .padding(.bottom, Self.cardFoot)
    }

    private func cardFooter(_ chunk: Chunk) -> AnyView? {
        guard editing else { return nil }
        let row: AnyView
        switch chunk.kind {
        case .definitions: row = AnyView(entryButtons(.definitions))
        case .usage: row = AnyView(entryButtons(.usage))
        case .related(_, let kind): row = AnyView(relatedButtons(kind))
        case .relatives: return nil
        case .origin: row = AnyView(relatedButtons(.roots))
        }
        return AnyView(row
            .modifier(quiet(focusing && typingSection != chunk.id))
            .transition(swap))
    }

    private func relatedButtons(_ kind: Relation) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            if !typingEntry {
                HStack(spacing: 8) {
                    if kind != .roots { addPill(kind) }
                    if room(for: kind) > 0 { aiPill(kind) }
                }
                .transition(soft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func homeSlot(_ index: Int, in list: [Chunk]) -> Int {
        blocks(list.count) / 2 * list.count + index
    }

    private func settle(_ proxy: ScrollViewProxy) {
        pagerSettled = false
        let list = chunks
        guard !list.isEmpty else { return }
        let target = homeSlot(position(in: list), in: list)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            slot = target
            proxy.scrollTo(target, anchor: .leading)
        }
        Task { @MainActor in
            await DisplayFrames.wait(4)
            withTransaction(still) {
                slot = target
                proxy.scrollTo(target, anchor: .leading)
            }
            pagerSettled = true
        }
    }

    private func recentre() {
        let list = chunks
        guard pagerSettled, list.count > 1, let s = slot else { return }
        let index = s % list.count
        let home = homeSlot(index, in: list)
        guard s != home else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            landedInto = list[index].id
            slot = home
        }
    }

    private func position(in list: [Chunk]) -> Int {
        list.firstIndex { $0.id == currentID } ?? 0
    }

    private func go(_ delta: Int) {
        let list = chunks
        let n = list.count
        guard n > 1 else { return }
        let index = position(in: list)
        let from = slot ?? homeSlot(index, in: list)
        var to = from + delta
        if blocks(n) == 1 { to = ((index + delta) % n + n) % n }
        to = min(max(0, to), blocks(n) * n - 1)
        guard to != from else { return }
        move(to: to, in: list)
    }

    private func move(to target: Int, in list: [Chunk]) {
        if typingEntry { cancelTyping() }
        let id = list[target % list.count].id
        if reduceMotion {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { slot = target; currentID = id }
        } else {
            withAnimation(Self.move) { slot = target; currentID = id }
        }
    }

    private var savedByText: [String: Word] { saved(in: word.language) }

    private func saved(in language: Language) -> [String: Word] {
        Dictionary(saved.filter { $0.language == language }.map { ($0.text.lowercased(), $0) },
                   uniquingKeysWith: { a, _ in a })
    }

    private func language(of kind: Relation?) -> Language { kind == .roots ? .english : word.language }

    private func hint(for kind: Relation?) -> String? {
        translated && kind == .synonyms ? word.translations.senses.first?.definition : nil
    }

    private func relatives(_ kind: Relation) -> [String] {
        let opposite = kind == .antonyms, back = opposite ? namedByCache.antonyms : namedByCache.synonyms
        let own = (opposite ? details?.antonyms : details?.synonyms) ?? []
        return RelatedList.shown(merge(own, back), of: word.text, pinned: details?.userAdded ?? [], linked: back,
                                 limit: opposite ? RelatedList.opposites : shownRelations, strict: opposite)
    }

    private var namedBy: (synonyms: [String], antonyms: [String]) {
        let me = word.text.lowercased()
        var syn: [String] = [], ant: [String] = []
        for other in saved where other.language == word.language && other.text.lowercased() != me {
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
        d.keep(words, asOpposites: kind == .antonyms)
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
        guard folded.contains(w), saved.contains(where: { $0.text.lowercased() == w.lowercased() }) else { return }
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
        Task {
            do {
                let entry = try await Wiktionary.resolve(text, in: language(of: kind))
                let foreign = translated ? ForeignEntry(entry, word: text, language: word.language, article: nil, english: nil,
                                                        hint: hint(for: kind)) : nil
                commit(text, as: entry.headword, kind: kind, senses: entry.senses, details: foreign?.details ?? entry.details,
                       translation: foreign?.lead)
            } catch {
                withAnimation(Self.change) {
                    _ = adding.remove(text)
                    _ = folded.remove(text)
                }
                failCount += 1
                toaster.show(.failed("Couldn't add", text))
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
                        details new: WordDetails?, translation: Sense? = nil) {
        let existing = Word.find(target, language: language(of: kind), in: context)
        let added = existing ?? Word(text: target, senses: senses)
        if existing == nil, let new { added.details = new }
        if existing == nil, let translation { added.curated = Curated(translating: translation) }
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
            toaster.show(.failed("Couldn't add", pill))
            return
        }
        settle(target)
    }

    private func loadTranslation() async {
        let old = word.curated, known = word.senses, kept = word.details
        let current = old?.translated == true
        guard !current || kept?.senseTags == nil else { return }
        if old?.translated == nil {
            word.curated = word.translations
            try? context.save()
        }
        details = kept
        detailsLoading = kept == nil
        defer { detailsLoading = false }
        let english = word.translations.senses.first?.definition
        guard let found = try? await Wiktionary.resolve(word.text, in: word.language), !editing,
              let entry = ForeignEntry(found, word: word.text, language: word.language, article: known.first?.article,
                                       english: english),
              let data = try? JSONEncoder().encode(entry.senses) else { return }
        withAnimation(Self.change) {
            if !current {
                word.sensesData = data
                word.curated = Curated(translating: entry.lead).keeping(old, besides: known)
            }
            word.details = entry.details?.keepingOwn(of: kept) ?? kept
            details = word.details
            pageTags = details?.senseTags
        }
        try? context.save()
    }

    private func loadDetails() async {
        if translated { return await loadTranslation() }
        if let saved = word.details, saved.senseTags != nil {
            if details == nil {
                details = saved
                pageTags = saved.senseTags
            }
            return
        }
        details = word.details
        detailsLoading = true
        defer { detailsLoading = false }
        guard let fetched = try? await Wiktionary.details(for: word.text, in: word.language) else {
            withAnimation(Self.change) { detailsLoading = false }
            return
        }
        withAnimation(Self.change) {
            details = fetched
            detailsLoading = false
        }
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
    @Environment(\.pageObscured) private var obscurity
    private var obscured: Bool { obscurity?.isOn ?? false }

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
                    LinearGradient(stops: EasedFade.fadeIn, startPoint: .leading, endPoint: .trailing)
                        .frame(width: 36)
                    Color.black.frame(width: fill)
                }
                .offset(x: atEnd ? 0 : -36)
                .frame(width: width, alignment: .leading)
            }
            .mask {
                HStack(spacing: 0) {
                    Color.black.frame(width: fill)
                    LinearGradient(stops: EasedFade.fadeOut, startPoint: .leading, endPoint: .trailing)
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
                        LinearGradient(stops: EasedFade.fadeOut, startPoint: .leading, endPoint: .trailing)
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

private struct StreamIn: ViewModifier {
    let renderer: WordHighlight?

    func body(content: Content) -> some View {
        if let renderer {
            content.textRenderer(renderer).transition(.identity)
        } else {
            content.transition(.identity)
        }
    }
}

nonisolated struct WordHighlight: TextRenderer {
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
        EdgeInsets(top: 6, leading: 0, bottom: Self.rise + 6, trailing: 0)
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
        var groups: [(first: Int, glyphs: [Text.Layout.RunSlice])] = []
        var lastWord = -1
        index = 0
        for line in layout {
            for run in line {
                for glyph in run {
                    let word = words.isEmpty ? 0 : words[min(index, words.count - 1)]
                    if word == lastWord, !groups.isEmpty {
                        groups[groups.count - 1].glyphs.append(glyph)
                    } else {
                        groups.append((index, [glyph]))
                        lastWord = word
                    }
                    index += 1
                }
            }
        }
        for group in groups {
            let p = progress(group.first)
            guard p > 0 else { continue }
            var c = ctx
            if p < 1 {
                c.opacity = p
                c.translateBy(x: 0, y: (1 - p) * Self.rise)
                c.addFilter(.blur(radius: (1 - p) * 5))
                c.drawLayer { layer in
                    for glyph in group.glyphs { layer.draw(glyph) }
                }
            } else {
                for glyph in group.glyphs { c.draw(glyph) }
            }
        }
    }

    private func progress(_ i: Int) -> Double {
        let word = words.isEmpty ? 0 : words[min(i, words.count - 1)]
        let t = min(max((elapsed - Double(word) * Self.step) / Self.duration, 0), 1)
        return 1 - pow(1 - t, 3)
    }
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

final class RowFrames {
    var all: [UUID: CGRect] = [:]
}

private struct ZoomFrom: ViewModifier {
    let id: String
    let space: Namespace.ID
    let fill: Color?
    @Environment(\.pileCopy) private var copy

    init(id: String, in space: Namespace.ID, fill: Color? = nil) {
        self.id = id
        self.space = space
        self.fill = fill
    }

    func body(content: Content) -> some View {
        if copy {
            content
        } else if let fill {
            content.matchedTransitionSource(id: id, in: space) { $0.background(fill).clipShape(WordTile.shape) }
        } else {
            content.matchedTransitionSource(id: id, in: space)
        }
    }
}

private struct Quieted: ViewModifier {
    let on: Bool
    @Environment(\.fogPace) private var pace
    func body(content: Content) -> some View {
        content
            .fogged(on, pace)
            .allowsHitTesting(!on)
            .animation(pace.animation(on), value: on)
    }
}

private struct InlineGenerate: View {
    let note: String
    let state: WordDetailView.AIState
    var failure = Failure(.silent, origin: false)
    var verb = "Generate"
    var object = " an example"
    var working = "Generating examples…"
    var font = Theme.detailDefinitionFont
    var onAdd: (() -> Void)?
    var onDictionary: (() -> Void)?
    var onSettings: () -> Void = {}
    let onGenerate: () -> Void

    struct Failure {
        enum Way: String { case generate, settings }
        let lead: String
        var action: (title: String, way: Way)?
        var tail = ""

        init(lead: String) { self.lead = lead }

        init(_ problem: AIFailure, origin: Bool) {
            let again = ("Try again", Way.generate)
            switch problem {
            case .offline, .dropped: (lead, action) = ("You’re offline", again)
            case .busy: (lead, action, tail) = ("The AI is busy", again, " in a moment")
            case .noAI: (lead, action) = ("This needs an AI key", ("Add a key", .settings))
            case .badKey: (lead, action) = ("Your AI key didn’t work", ("Check it", .settings))
            case .silent: (lead, action) = ("The AI didn’t answer", again)
            case .nothing: lead = origin ? "Couldn’t find its origin" : "No good matches found"
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var workingAt = Date.distantPast

    private static let scheme = "vocab-inline"

    var body: some View {
        let working = state == .working
        TimelineView(.animation(paused: !working || reduceMotion)) { ctx in
            sentence(working: working, now: ctx.date)
                .font(font)
                .tracking(Theme.definitionTracking)
                .tint(.inkAction)
                .fixedSize(horizontal: false, vertical: true)
                .textRenderer(InlineActions())
                .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == Self.scheme else { return .systemAction }
            switch url.host() {
            case "generate": onGenerate()
            case "settings": onSettings()
            case "dictionary": onDictionary?()
            case "add": onAdd?()
            default: break
            }
            return .handled
        })
        .accessibilityActions {
            if !working {
                if state != .failed || failure.action?.way == .generate { Button("\(verb) with AI", action: onGenerate) }
                if state == .failed, let act = failure.action, act.way == .settings { Button(act.title, action: onSettings) }
                if state == .failed, let onDictionary { Button("Use the dictionary’s", action: onDictionary) }
            }
            if !working, let onAdd { Button("Add your own", action: onAdd) }
        }
        .onChange(of: working, initial: true) { _, now in
            if now { workingAt = .now }
        }
    }

    private func sentence(working: Bool, now: Date) -> Text {
        if working {
            let label = Text(verbatim: self.working)
            if reduceMotion { return label.foregroundStyle(.inkAction) }
            return label.foregroundStyle(AIPacing.shimmer(since: now.timeIntervalSince(workingAt)))
        }
        let addTail = onAdd == nil ? [] : [plain(" or "), action("add", "add"), plain(" your own")]
        guard state == .failed else {
            return join([plain("\(note). "), action(verb, "generate"), plain(object)] + addTail)
        }
        var parts = [plain("\(failure.lead).")]
        if let act = failure.action { parts += [plain(" "), action(act.title, act.way.rawValue), plain(failure.tail)] }
        let or = failure.action == nil ? " " : " or "
        if onDictionary != nil {
            parts += [plain(or), action(failure.action == nil ? "Use" : "use", "dictionary"), plain(" the dictionary’s")]
        } else if onAdd != nil, failure.tail.isEmpty {
            parts += [plain(or), action(failure.action == nil ? "Add" : "add", "add"), plain(" your own")]
        }
        return join(parts.count > 1 ? parts + [plain(".")] : parts)
    }

    private func plain(_ s: String) -> Text { Text(verbatim: s).foregroundStyle(.ink4) }

    private func action(_ s: String, _ host: String) -> Text {
        var run = AttributedString(s)
        run.link = URL(string: "\(Self.scheme)://\(host)")
        return Text(run).customAttribute(DashedRun())
    }

    private func join(_ parts: [Text]) -> Text {
        parts.dropFirst().reduce(parts.first ?? Text(verbatim: "")) { Text("\($0)\($1)") }
    }
}

struct DashedRun: TextAttribute {}

struct InlineActions: TextRenderer {
    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        for line in layout {
            for run in line {
                ctx.draw(run)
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
    var sparkle = false
    var pulsing = false
    var tint: Color? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint ?? .ink)
                    .symbolEffect(.pulse, isActive: pulsing)
            } else if sparkle {
                AISparkle(size: 15, pulsing: pulsing)
            }
            Text(title)
        }
        .font(.system(size: 17, weight: .semibold))
        .foregroundStyle(.ink)
        .padding(.leading, systemImage == nil && !sparkle ? 18 : 16)
        .padding(.trailing, 18)
        .frame(height: 44)
        .background(Theme.cardControl, in: Capsule())
        .contentShape(Capsule())
    }
}

@Observable final class MeaningDrag {
    var value: CGFloat = 0
}

@Observable private final class ScrollEdges {
    var above: CGFloat = 0
    var below: CGFloat = 0
}

private struct SectionCard<Content: View>: View {
    var scrollable = true
    var shift: StackShift? = nil
    var fogged = false
    var footer: AnyView? = nil
    var opening: PageOpening? = nil
    var surface = Theme.card
    @ViewBuilder let content: Content
    @State private var edges = ScrollEdges()
    @State private var height: CGFloat = 0
    @State private var footerHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @Environment(\.fogPace) private var pace
    private static var footerGap: CGFloat { 14 }
    private var footerSpace: CGFloat { footer == nil ? 0 : footerHeight + Self.footerGap }
    private static var inset: CGFloat { 16 }
    private var stackInset: CGFloat { shift == nil ? Self.inset : 32 }
    private static var top: CGFloat { 22 }
    private static var bottom: CGFloat { 16 }

    private struct Edges: Equatable { var above: CGFloat; var below: CGFloat }

    private var fill: CGFloat { max(0, height - Self.top - Self.bottom - footerSpace) }
    private var limit: CGFloat { max(0, (contentHeight - fill).rounded()) }

    var body: some View {
        core
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .modifier(LiveFade(shift: shift, edges: edges, limit: limit,
                               footer: footer == nil ? 0 : footerSpace + Self.bottom))
            .overlay(alignment: .bottom) {
                if let footer {
                    footer
                        .padding(.horizontal, stackInset)
                        .padding(.bottom, Self.bottom)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footerHeight = $0 }
                        .modifier(OpeningFoot(opening: opening))
                }
            }
            .background {
                Theme.cardShape.fill(surface)
                    .fogged(fogged, pace)
                    .animation(pace.animation(fogged), value: fogged)
                    .modifier(OpeningLanded(opening: opening))
            }
    }

    @ViewBuilder private var core: some View {
        if let shift {
            Color.clear
                .overlay(alignment: .top) {
                    content
                        .padding(.horizontal, stackInset)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                        .frame(maxWidth: .infinity, minHeight: fill, alignment: .topLeading)
                        .padding(.top, Self.top)
                        .modifier(ShiftOffset(shift: shift))
                }
                .preference(key: CardScrollLimit.self, value: limit)
        } else {
            ScrollView(.vertical) {
                content
                    .padding(.horizontal, Self.inset)
                    .frame(maxWidth: .infinity, minHeight: fill, alignment: .topLeading)
                    .animation(.strongEaseOut(0.25), value: fill)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .environment(\.isScrollEnabled, scrollable)
            .contentMargins(.top, Self.top, for: .scrollContent)
            .contentMargins(.bottom, Self.bottom + footerSpace, for: .scrollContent)
            .onScrollGeometryChange(for: Edges.self) { g in
                let above = g.visibleRect.minY + g.contentInsets.top
                let below = g.contentSize.height + g.contentInsets.bottom - g.visibleRect.maxY
                return Edges(above: (max(0, above) * 2).rounded() / 2, below: (max(0, below) * 2).rounded() / 2)
            } action: { _, e in
                edges.above = e.above
                edges.below = e.below
            }
        }
    }
}

private struct ShiftOffset: ViewModifier {
    let shift: StackShift

    func body(content: Content) -> some View {
        content.offset(y: shift.value)
    }
}

private struct LiveFade: ViewModifier {
    let shift: StackShift?
    let edges: ScrollEdges
    let limit: CGFloat
    let footer: CGFloat

    func body(content: Content) -> some View {
        let s = shift?.value
        content.modifier(CardFade(above: s.map { max(0, -$0) } ?? edges.above,
                                  below: s.map { max(0, limit + $0) } ?? edges.below,
                                  footer: footer))
    }
}

struct CardFade: ViewModifier, Animatable {
    var above: CGFloat
    var below: CGFloat
    var footer: CGFloat
    var top: CGFloat = 0
    var height: CGFloat? = nil
    private static var topFade: CGFloat { 36 }
    private static var bottomFade: CGFloat { 64 }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(above, below) }
        set { above = newValue.first; below = newValue.second }
    }

    func body(content: Content) -> some View {
        content.mask(alignment: .top) {
            VStack(spacing: 0) {
                LinearGradient(stops: Self.stops(min(1, above / 24), fromTop: true), startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.topFade)
                Rectangle()
                LinearGradient(stops: Self.stops(min(1, below / 24), fromTop: false), startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.bottomFade)
                if footer > 0 {
                    Color.clear.frame(height: footer)
                }
            }
            .frame(height: height)
            .offset(y: top)
        }
    }

    private static func stops(_ strength: CGFloat, fromTop: Bool) -> [Gradient.Stop] {
        (0...8).map { i in
            let t = Double(i) / 8
            let edge = fromTop ? 1 - t : t
            let s = 1 - edge
            let e = s * s * (3 - 2 * s)
            return .init(color: .black.opacity(1 - Double(strength) * 0.96 * (1 - e)), location: t)
        }
    }
}

private struct MeaningPages: View {
    let count: Int
    let current: Int
    let drag: MeaningDrag?
    let exit: CGFloat
    let item: (Int) -> AnyView

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let travel: CGFloat = 40
    private static let blur: CGFloat = 6

    var body: some View {
        let drag = self.drag?.value ?? 0
        let away = max(Self.travel, exit + 24)
        let progress = min(1, abs(drag) / 200)
        ZStack(alignment: .topLeading) {
            ForEach(0..<count, id: \.self) { k in
                let on = k == current
                item(k)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .blur(radius: reduceMotion ? 0 : (on ? Self.blur * progress : Self.blur))
                    .opacity(on ? 1 - 0.6 * Double(progress) : 0)
                    .offset(x: reduceMotion ? 0 : (on ? drag : (k < current ? -away : away)))
                    .allowsHitTesting(on)
                    .accessibilityHidden(!on)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

struct SectionDots: View {
    let titles: [String]
    let current: Int
    var quiet = Color.ink5
    var onPick: (Int) -> Void

    private static let height: CGFloat = 22
    private static let dot: CGFloat = 7
    private static let bar: CGFloat = 22
    private static let reach: CGFloat = 7
    private static let motion: Animation = .snappy(duration: 0.32, extraBounce: 0.12)

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                let isCurrent = i == current
                Button { onPick(i) } label: {
                    Capsule()
                        .fill(isCurrent ? Color.ink : quiet)
                        .frame(width: isCurrent ? Self.bar : Self.dot, height: Self.dot)
                        .padding(.horizontal, Self.reach)
                        .frame(height: Self.height)
                        .contentShape(TallerTouch())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(titles[i])
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .animation(Self.motion, value: current)
    }
}

nonisolated private struct TallerTouch: Shape {
    func path(in rect: CGRect) -> Path {
        let height = max(rect.height, 44)
        return Path(CGRect(x: rect.minX, y: rect.midY - height / 2, width: rect.width, height: height))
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

@MainActor
final class DisplayFrames: NSObject {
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
