import SwiftUI
import SwiftData

/// The page a deck card opens into: the word, fixed under ✕ and Edit, and under it one
/// scroll of sections (definitions, usage, similar words), each in the
/// card's own big type and led by its name in a darker grey. The next section always peeks up
/// through the fade at the bottom. A labelled button (chevron down) jumps to it, with a back
/// button (chevron up) beside it; after the last section, next goes back to the first. A
/// short sideways swipe jumps too, through a pan that only starts on a horizontal move. A
/// drag down from the top of the scroll closes the page through the zoom transition.
/// Presented with a zoom from the card, so the first section leads with CardFace's word and
/// definition.
///
/// Synonyms and antonyms are big pills. Words saved in Vocab are filled and open their own
/// page on a tap; the rest are dim outlines that only name the word. In edit mode each pill
/// gets a remove × (it leaves the list, never Vocab), and Add writes in a word of your own.
struct WordDetailView: View {
    let word: Word
    /// Ask AI, from the bar or a tapped word's card: hands the deck the word and the question
    /// to open with (nil: Ask's opening questions). The deck closes the page into its card,
    /// then lifts the card off Ask, as a swipe up does.
    var onAsk: (Word, String?) -> Void = { _, _ in }
    /// ✕: the deck closes the page into its card itself (as for Ask) rather than the system
    /// zoom, which crossfaded the page and the card at two layouts. Nil (a page opened from
    /// another page's pill): ✕ dismisses, zooming back to the pill.
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var details: WordDetails?
    @Query private var saved: [Word]
    @State private var openWord: Word?
    /// Related words whose hold finished: their cards are being made, or were just made.
    @State private var adding: Set<String> = []
    /// Of those, the ones whose pill has finished its tick and fold, so the saved pill can take
    /// over without a seam (see `settle`).
    @State private var folded: Set<String> = []
    /// Haptics: success when a held word is added, an error buzz when saving it fails.
    @State private var savedCount = 0
    @State private var failCount = 0
    /// Which senses lead; set once details (with their labels) are in.
    @State private var ranked: SenseRanker.Result?
    /// The sense labels the page ranks its definitions by: the ones it opened with. Labels
    /// fetched while it's open can drop obsolete senses and reorder the rest, so they only
    /// take over when they'd show the same definitions (see `loadDetails`).
    @State private var pageTags: [SenseTag]?
    /// The word's details are still being fetched: the relation lists show placeholder pills.
    @State private var detailsLoading = false
    /// The section at the top of the scroll, by id, so sections that arrive later never move it.
    /// Scrolling updates it; the next and back buttons set it, which scrolls.
    @State private var currentID = Chunk.meaningID
    /// The section whose motifs are in colour: the current one, switching at the same moment
    /// as the selection haptic, mid-scroll. The copy of the first section after the last
    /// (`Chunk.loopID`) is a section like any other; landing from it on the real one doesn't
    /// play the entrance again (`landedFromCopy`).
    @State private var motifSection = Chunk.meaningID
    /// Just landed on the first section from its copy after the last (`landLoop`): its motif
    /// shows already in colour, as the copy's was.
    @State private var landedFromCopy = false
    /// The scroll's height, which sets how tall a short section stands (see `pageStack`).
    @State private var viewport: CGFloat = 0
    /// The scroll's top on screen: how far edit mode's top fade reaches up to the edge.
    @State private var scrollTop: CGFloat = 0
    /// The header's width, which decides whether the word fits on one line.
    @State private var headerWidth: CGFloat = 0
    /// The relation list whose Add pill is being typed into, and what's typed.
    @State private var entering: Relation?
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool
    /// Edit mode: synonym and antonym pills can be removed and added to, and definitions and
    /// usage examples removed, added (definitions) and reordered.
    @State private var editing = false
    /// What the definitions and usage editors show before the first change is saved: the
    /// page as it stood when Edit was tapped, with ids that stay put while editing.
    @State private var snapshot: Curated?
    /// A row's handle is held, so the page's scroll stands still under the finger.
    @State private var reordering = false
    /// The list whose Add button is a field right now (definitions or usage), and what's typed.
    @State private var writingInto: AITarget?
    @State private var entryDraft = ""
    /// The definition or example being rewritten in place, and its text so far.
    @State private var rewriting: UUID?
    @State private var rewriteDraft = ""
    /// A field for a new or rewritten entry is open: its tick ends it, so the bar's Done and
    /// the page's navigation step aside.
    private var typingEntry: Bool { writingInto != nil || rewriting != nil || entering != nil }
    /// Each list's Write with AI: idle unless it is working or has just failed.
    @State private var ai: [AITarget: AIState] = [:]
    /// Lists whose last Generate failed with nothing different left to try: Origin after its
    /// retry from the dictionary history, or with no history to retry from.
    @State private var aiSpent: Set<AITarget> = []
    /// Words Write with AI suggested for each relation list, waiting for Done to be added.
    /// They show marked with a sparkle and can be removed before then.
    @State private var suggested: [Relation: [String]] = [:]
    /// Sentences Write with AI just added, streaming in as Ask AI's answers do: seconds into
    /// each one's stream (see `WordHighlight.elapsed`). Gone once a row has fully come in.
    @State private var written: [UUID: Double] = [:]
    /// Which word each character of those sentences belongs to, so its words stream in turn.
    @State private var writtenWords: [UUID: [Int]] = [:]
    /// New rows whose pencil and trash haven't come in yet: they follow the sentence's words.
    @State private var toolsWaiting: Set<UUID> = []
    // MARK: Origin and undo
    /// The example group whose "+ Add" is a field right now (with `writingInto == .usage`):
    /// its definition's id, or nil for examples added on their own.
    @State private var entryGroup: UUID?
    /// The origin's text, as an edit row: its id for `rewriting`.
    private static let originRowID = UUID()
    @AppStorage("engine") private var engineRaw = Engine.automatic.rawValue
    /// The accent chosen in the menu, which fills the Done button.
    @AppStorage("accent") private var accentRaw = Accent.ink.rawValue
    private var accent: Accent { Accent(rawValue: accentRaw) ?? .ink }
    @AppStorage("groqKey") private var groqKey = ""
    @AppStorage("groqModel") private var groqModel = GroqExplainer.defaultModel

    enum AIState: Equatable { case idle, working, failed }
    enum AITarget: Hashable { case definitions, usage, synonyms, antonyms, origin }
    /// Bumped on each removal in edit mode, for its tap.
    @State private var removeCount = 0
    /// Saved words whose own lists name this word (see `namedBy`), worked out when the page
    /// opens and when the deck changes, not on every redraw.
    @State private var namedByCache: (synonyms: [String], antonyms: [String]) = ([], [])
    /// "Word added", once a held word is saved.
    @State private var toaster = Toaster()

    /// The page's motion, in three values: `move` for anything that travels (the scroll
    /// between sections, the bars' labels, a held word folding in), `change` for the page
    /// rearranging itself (Edit and Done, rows and pills coming and going), and 0.2s ease-out
    /// (`Quieted`, the bottom bar) for plain fades.
    private static let move = Animation.spring(duration: 0.3, bounce: 0)
    private static let change = Animation.strongEaseOut(0.25)
    @Namespace private var pillZoom
    /// How things come and go on this page: blurred in and out, or only faded with Reduce
    /// Motion (`blurReplace` also scales).
    private var soft: AnyTransition { reduceMotion ? .opacity : AnyTransition(.blurReplace) }
    /// Edit and Done swap what the page shows (edit rows for reading text, edit pills for
    /// reading pills, the bar's title). The outgoing version leaves at once: a 0.12 s fade, out
    /// of the layout straight away. The incoming one comes into focus from a 2 pt blur on the
    /// page's own `change`, with no scale. So the two versions never show together, and only
    /// the new one moves.
    private var swap: AnyTransition {
        .asymmetric(insertion: reduceMotion ? .opacity : AnyTransition(SoftFocus()), removal: swapOut)
    }
    private var swapOut: AnyTransition { .opacity.animation(.strongEaseOut(0.12)) }
    /// Edit mode's `swapFade`: Done (and, with Reduce Motion, Edit too) dips the page out and
    /// back instead of moving anything (see `toggleEditing`).
    @State private var swapFade = false
    /// Done's handover is under way (see `toggleEditing`); taps on the bar wait for it.
    @State private var swapping = false
    /// Done's handover: a still of the edit page that covers the change, then fades.
    @State private var editStill: UIView?
    @State private var editStillGone = false
    // MARK: Stage, pronunciation
    /// An unsaved related word that was tapped: its card forms over the page (`SearchWordStage`),
    /// and the list it was tapped in, so Add links it the way a hold does.
    @State private var stagePick: SearchPick?
    @State private var stageKind: Relation?
    /// Ask AI was tapped on that card: the question to ask once it has blurred out.
    @State private var stageAsk: String?
    /// The word has just been played: its respelling shows under it, for 5 s after the voice.
    @State private var sayShown = false
    /// The voice is speaking the word: the speaker's waves and the respelling's shimmer run.
    @State private var playing = false
    /// The word is being spoken: everything but the word, its speaker and its respelling dims.
    @State private var spotlit = false
    /// Each play's number, so a play cut off by the next can't end the new one's lighting.
    @State private var sayRun = 0
    /// Next was tapped on the last section: the page is travelling down into the copy of the
    /// first section, and jumps to the real one once it lands.
    @State private var looping = false
    /// The scroll is at rest, so a jump from the copy to the first section can't be seen.
    @State private var scrollIdle = true
    /// How far everything but the entry being typed fades back.
    static let dim: Double = 0.25

    /// The section holding what's being typed, which stays lit while the rest fades.
    private var typingSection: String? {
        if entering != nil { return "similar" }
        if let w = writingInto { return w == .usage ? "usage" : Chunk.meaningID }
        if let id = rewriting {
            if id == Self.originRowID { return "origin" }
            return editList.senses.contains { $0.id == id } ? Chunk.meaningID : "usage"
        }
        return nil
    }

    /// Fades a part of the page back while something else is being typed.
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
        // A tick as each section reaches the top while reading; editing, the scroll stays quiet.
        // The jump from the copy of the first section to the real one is the same place: no tick.
        .sensoryFeedback(.selection, trigger: currentID) { old, _ in !editing && old != Chunk.loopID }
        .sensoryFeedback(.impact(weight: .light), trigger: removeCount)
        .onChange(of: saved.map(\.persistentModelID), initial: true) {
            namedByCache = namedBy
            // Held words now saved hand over to their saved pill.
            for w in Array(adding) { settle(w) }
        }
        // Resting on the copy of the first section after a scroll by hand: on to the real one.
        .onChange(of: currentID) { _, id in
            if id == Chunk.loopID { landLoop() }
            // The motifs follow the section, with the haptic (see `motifSection`).
            if id != Chunk.meaningID { landedFromCopy = false }
            motifSection = id
        }
        .sensoryFeedback(.success, trigger: savedCount)
        .sensoryFeedback(.error, trigger: failCount)
        // A saved word's page grows out of the pill you tapped, as this page does from its card.
        .fullScreenCover(item: $openWord) { w in
            // Ask from a page opened off this one goes to the deck the same way.
            WordDetailView(word: w, onAsk: onAsk)
                .navigationTransition(.zoom(sourceID: w.text, in: pillZoom))
        }
        // A tapped word that isn't in Vocab forms over the page as the card it would become.
        // Add links it as a hold does; Ask AI closes the page to the deck to compare the two.
        .pageOverlay(item: stagePick) { pick in
            let kind = stageKind
            SearchWordStage(pick: pick,
                            // The card blurs out first; the page closes once it's gone, so the
                            // page that shrinks onto the deck card is the page alone.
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
        // Editing, the page stays put: a drag down never closes it (Done first).
        .interactiveDismissDisabled(editing)
        .task { await loadDetails() }
        // A full-screen cover is its own page.
        .pageOverlayHost()
        .toastHost(toaster)
    }

    /// The page itself: the bars, the word and the sections, on the card's surface.
    private func wordPage(_ list: [Chunk], _ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar(list[index])
                // 20 pt from the screen edges, 12 pt outside the page's 32 pt margin, so the
                // round buttons sit a little wider than the text below them.
                .padding(.horizontal, -12)
                .padding(.bottom, editing ? 20 : 28)
                .opacity(spotlit ? Self.spotDim : 1)
                // Over the page: the sections' top fade reaches up under the bar (most of all
                // in edit mode, with the word gone), and must pass behind the buttons, not over.
                .zIndex(1)
            // Spacing sets the hierarchy: the word stands apart, and the page's name sits tight
            // on its content so the two read as one block under it. While editing the word moves
            // up into the bar between ✕ and Done, and the speaker goes, so the lists get the room.
            if !editing {
                // Done hands the page's title back from the bar: "Edit" leaves the bar at once
                // and the word comes down out of it (8 pt) into focus.
                let respell = self.respell
                header(respell)
                    // The respelling, when there is one, takes a line of its own under the word,
                    // then 30 pt to the sections.
                    .padding(.bottom, respell == nil ? 48 : 30)
                    .transition(.asymmetric(insertion: reduceMotion ? .opacity : AnyTransition(SoftFocus(rise: -8)),
                                            removal: swapOut))
            }
            pageStack(list, index)
                .opacity(spotlit ? Self.spotDim : 1)
                .contentShape(Rectangle())
            .gesture(SidewaysSwipe { dx, vx in
                // Typing, a sideways move is part of working in the field, never a jump that
                // would drop what's typed.
                guard !typingEntry else { return }
                if dx < -40 || vx < -400 { go(1) } else if dx > 40 || vx > 400 { go(-1) }
            })
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
        // In edit mode, and while something is being typed (Save and Cancel are in the bar at
        // the top), the page's navigation steps aside. It fades rather than leaving: removing it
        // would change the scroll's height while the keyboard rises, and every section would jump.
        // Reading, the bar has its own strip and the sections fade out above it. In edit mode
        // the strip goes too, and the cards run on to the bottom edge under a light fade.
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
        // The bar stays at the bottom unless you're typing a word into an Add pill. A keyboard
        // left up by the screen this opened from (Search) otherwise lifts it mid-page.
        .ignoresSafeArea(.keyboard, edges: fieldFocused ? [] : .bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Done's handover fades the reading page in. Not blurred: a whole-page blur dropped
        // frames on the iPhone 11 Pro (GPU-bound) during the very fade it was dressing.
        .opacity(swapFade ? 0 : 1)
        .background(CardSurface().ignoresSafeArea())
    }

    // MARK: Ask

    /// Hands Ask to the deck, which closes the page and lifts the card off Ask.
    private func askAI(_ question: String?) {
        if typingEntry { cancelTyping() }
        dismissKeyboard()
        onAsk(word, question)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: Header

    /// Reading: ✕ on the left; on the right Ask AI (a sparkle) then Edit (pencil), dimmed on
    /// pages with nothing to edit.
    /// Editing: only Done, a word pill in the accent (as Save), with "Edit" centred. Changes
    /// save as they're made, so there's nothing for a ✕ to cancel, and closing the whole page
    /// from inside edit mode was too easy; ✕ comes back with Done.
    private func topBar(_ chunk: Chunk) -> some View {
        let canEdit = Self.editable(chunk)
        return HStack {
            // While a new word or sentence is being typed (or one rewritten), the bar becomes
            // Cancel and Save, so the entry itself carries no buttons. The faces swap by a
            // quick crossfade, as Edit and Done do.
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
                // Ask AI and Edit are a pair of 36 pt grey circles, the same as ✕, that leave
                // together for Done (or Cancel and Save), so neither waits on the other's face.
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
                        // Hugeicons' pencil, sized to the ✕ beside it (15 pt bold).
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
        // The bar's faces on the same 0.2 s as the bottom bar's fade.
        .animation(.strongEaseOut(0.2), value: editing)
        .animation(.strongEaseOut(0.2), value: typingEntry)
        // Editing, the page's "Edit" title sits centred, clear of the word pills (Done,
        // Cancel, Save).
        .overlay {
            if editing {
                BarTitle(text: "Edit")
                    .padding(.horizontal, 92)
                    .transition(swap)
            }
        }
        .animation(Self.move, value: chunk.title)
    }

    /// Done, Cancel and Save in the bar: 36 pt text pills, the same height as ✕ and Edit.
    private func barPill(_ title: String, ink: Color, fill: Color) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(fill, in: Capsule())
    }

    /// Saves whatever is being typed: a new similar or opposite word, a new definition or
    /// example, or a rewrite.
    private func saveTyping() {
        if let kind = entering { addCustom(kind) }
        else if let target = writingInto { addEntry(target) }
        else if let id = rewriting { saveRewrite(id) }
    }

    /// Drops whatever is being typed; nothing changes.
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
        // An Undo from before can't restore over what Done or Edit keeps.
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
        // Edit animates in place: the cards grow out of the sections.
        guard editing || reduceMotion else {
            withAnimation(Self.change) { editing.toggle() }
            return
        }
        // Done (and both ways with Reduce Motion): the two layouts are too different to move one
        // into the other. Animated, every section reflowed at once from a card to a screen-tall
        // page, edit rows fading over reading text, and the change's first frame took 46 ms on
        // the iPhone 11 Pro, two dropped frames as it all began. Dipping the page out instead
        // left it blank for ~120 ms while that layout ran: a blink. So a still of the edit page
        // covers the change: the page switches under it at once, and once the heavy layout has
        // been drawn (two display frames, however long they take) the still fades out (0.12 s)
        // as the reading page comes into focus from a blur (0.25 s, 40 ms behind). Nothing
        // slides, nothing is dropped while anything moves, and the page is never blank.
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
            // Four frames: the change itself, then the page's re-measure once the bottom bar's
            // strip comes back.
            await DisplayFrames.wait(4)
            withAnimation(.strongEaseOut(0.12)) { editStillGone = true }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .strongEaseOut(0.25).delay(0.04)) {
                swapFade = false
            }
            // Cleared once the fade has finished: any state change re-renders the whole page
            // (~28 ms), which mid-fade was a dropped frame.
            try? await Task.sleep(for: .seconds(0.34))
            editStill = nil
            swapping = false
        }
    }

    /// The card's word, at the card's size, on every page. It always stays 44 pt: a word too
    /// long for the line wraps instead of shrinking. The speaker follows the last letter, on
    /// the same line (a no-break space keeps it from wrapping alone), centred on the capitals.
    /// The whole word is the button, so the speaker's target is never smaller than the word.
    /// The word with a capital first letter, for the heading only; it's stored as saved.
    private var displayWord: String { word.text.capitalizedFirst }

    /// The word, with its speaker after it, always at the full 38 pt on one line. A word too
    /// long for the line runs under the speaker, pinned at the right edge, and slides like a
    /// ticker to show its end (`TickerWord`). Under it, once the word has played, its
    /// respelling; a word with an IPA keeps that line's room from the start, so nothing below
    /// moves when it arrives. None for a word with no IPA; the voice still plays.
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

    /// The speaker, centred on the word's capitals. While the voice speaks its waves light in
    /// turn, outward, the way the system shows audio playing.
    private var speaker: some View {
        Image(systemName: "speaker.wave.2.fill")
            .font(.system(size: Self.speakerSize, weight: .semibold))
            .foregroundStyle(.ink3)
            .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing,
                          options: .repeating, isActive: playing)
            .offset(y: -Self.speakerLift)
    }

    /// The word's sounds as respelled syllables, in the accent chosen in the menu.
    private var respell: Respelling? {
        let accent = SpeechAccent.current
        guard let ipa = (details ?? word.details)?.ipa(for: accent) else { return nil }
        return Pronunciation.respell(ipa, accent: accent)
    }

    /// Between the word's line and its respelling.
    private static let respellGap: CGFloat = 4

    /// What the rest of the page dims to while the word is spoken.
    private static let spotDim: Double = 0.18
    /// How long the page stays dimmed once the voice has ended, so the word holds the stage.
    private static let spotHold: Duration = .seconds(1.2)
    /// How long the respelling stays once the voice has ended.
    private static let respellHold: Duration = .seconds(5)

    /// Plays the word. As the voice starts, everything but the word, its speaker and its
    /// respelling dims (0.25 s), the respelling is written in under the word (unless it's still
    /// there), and the speaker's waves and the respelling's shimmer run until the voice ends.
    /// The page stays dimmed 1.2 s longer and then comes back (0.6 s); 5 s after the voice the
    /// respelling leaves (it stays with VoiceOver on). A tap meanwhile starts it all again and
    /// cancels both. A word with no respelling just plays: there's no line to light, so the
    /// page doesn't dim.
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
    /// Lifts the speaker so its middle meets the middle of the word's capitals.
    private static let speakerLift: CGFloat = {
        let word = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: .bold).capHeight
        let glyph = UIFont.systemFont(ofSize: speakerSize, weight: .semibold).capHeight
        return (word - glyph) / 2
    }()
    /// Between the word and the speaker: two spaces of the word's type.
    private static let speakerGap: CGFloat = {
        let font = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: .bold)
        return ("\u{00A0}\u{00A0}" as NSString).size(withAttributes: [.font: font]).width
    }()
    /// What the speaker takes after the word: its gap and the glyph.
    private static let speakerRoom: CGFloat = {
        let gap = speakerGap
        let glyph = UIImage(systemName: "speaker.wave.2.fill",
                            withConfiguration: UIImage.SymbolConfiguration(pointSize: speakerSize, weight: .semibold))?
            .size.width ?? speakerSize
        return gap + glyph
    }()

    /// The word's width in the header type.
    private static func width(of text: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: Theme.detailWordSize, weight: .bold)
        return ceil((text as NSString).size(withAttributes: [.font: font, .kern: Theme.wordTracking]).width)
    }

    // MARK: Pages

    /// A list of word pills: synonyms and antonyms link both ways; same-root words (`roots`,
    /// from the Origin) only one way.
    enum Relation { case synonyms, antonyms, roots }

    struct Chunk: Identifiable {
        enum Kind {
            case definitions([String])
            /// Each definition's first example, with its definition's index (for the letter).
            case usage([(index: Int?, text: String)], lettered: Bool)
            case related(similar: [String], opposite: [String])
            /// Where the word comes from, and words that share its root; nil until written.
            case origin(WordOrigin?)
        }
        static let meaningID = "meaning"
        let id: String
        /// Its name on the next button (and over its content, unless it has a `heading`).
        let title: String
        let kind: Kind
        /// The label over its content, when it differs from the button's name.
        var heading: String? = nil
    }

    /// Everything there is to show, in reading order. Every section is always there; an empty
    /// one says so and points to Edit.
    private var chunks: [Chunk] {
        // The user's own list once they've edited the word, otherwise the ranked senses.
        let senses = word.shownSenses(tags: pageTags)
        var out: [Chunk] = []
        // Singular for a single definition, on its label and on the button that leads to it.
        out.append(Chunk(id: Chunk.meaningID, title: senses.count == 1 ? "Definition" : "Definitions",
                         kind: .definitions(senses.map(\.definition))))
        // Usage follows Definitions: each example keeps its definition's letter. Edited
        // examples sit grouped under their definition, in the definitions' order, so the
        // letters always run (a), (b), (c); within a group they keep their own order.
        // Examples added on their own carry no letter and come last.
        let examples: [(index: Int?, text: String)]
        if let c = word.curated {
            examples = c.examplesInSenseOrder.map { ex in (index: c.senses.firstIndex { $0.id == ex.senseID }, text: ex.text) }
        } else {
            examples = senses.enumerated().compactMap { i, s in s.examples.first.map { (index: i, text: $0) } }
        }
        // Always there, even with nothing in it, so you can see Edit can add some.
        out.append(Chunk(id: "usage", title: "Examples", kind: .usage(examples, lettered: senses.count > 1)))
        let byText = savedByText
        // Both ways: saved words that list this one count too, even when this word's own
        // Wiktionary page doesn't list them back. They always show, like words you added.
        let (backSyn, backAnt) = namedByCache
        let synonyms = top(merge(details?.synonyms ?? [], backSyn), saved: byText, always: Set(backSyn.map { $0.lowercased() }))
        let antonyms = top(merge(details?.antonyms ?? [], backAnt), saved: byText, always: Set(backAnt.map { $0.lowercased() }))
        // "Synonyms" over the pills; the next button keeps the plainer "Similar words".
        out.append(Chunk(id: "similar", title: "Similar words", kind: .related(similar: synonyms, opposite: antonyms),
                         heading: "Synonyms"))
        // Always last: written by AI on request, from Wiktionary's etymology.
        out.append(Chunk(id: "origin", title: "Origin", kind: .origin(word.origin)))
        return out
    }

    @ViewBuilder
    private func chunkView(_ chunk: Chunk) -> some View {
        Group {
            switch chunk.kind {
            case .definitions(let defs):
                // Swapped (`swap`), so the page's text and the edit rows never show at once.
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

    /// The Origin: a sentence or two in the page type with its root words in full ink, then
    /// "Same root" and those words as pills, which behave as synonym pills do (but link one
    /// way). Empty, it says so, with Write with AI under it. In edit mode the text is a row
    /// (tap to rewrite, trash to remove) and the pills are removable, with Write with AI
    /// writing the whole origin again.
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
            // Spaced as Definitions' and Examples' empty cards are: the note, then the buttons
            // 50 pt under it (18 + 32), so the card ends 16 pt under them as theirs do.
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

    /// The origin's text with its `*root*` words in full ink, semibold; the rest takes the
    /// caller's ink.
    /// An unmatched `*` (one deleted while rewriting) doesn't turn the rest of the text bold.
    private static func originText(_ text: String) -> Text {
        var out = Text(verbatim: "")
        let parts = text.components(separatedBy: "*")
        // An odd number of asterisks leaves the last part unclosed: it stays plain.
        let unclosed = parts.count % 2 == 0 ? parts.count - 1 : nil
        for (i, part) in parts.enumerated() where !part.isEmpty {
            var piece = Text(verbatim: part)
            if i % 2 == 1, i != unclosed { piece = piece.foregroundStyle(.ink).fontWeight(.semibold) }
            out = Text("\(out)\(piece)")
        }
        return out
    }

    /// An empty section while reading: "No examples yet. Generate an example or add your own".
    /// Generate fills the section in place with AI; add opens edit mode with this section's
    /// field ready (docs/explorations/inline-generate-v4.html, dashed underline).
    private func emptyReadingSection(_ note: String, target: AITarget) -> some View {
        // Sentences are generated; words and the origin are found, not made up.
        let (verb, object, working) = switch target {
        case .definitions: ("Generate", " a definition", "Generating definitions…")
        case .usage: ("Generate", " an example", "Generating examples…")
        case .synonyms: ("Find", " synonyms", "Finding synonyms…")
        case .antonyms: ("Find", " antonyms", "Finding antonyms…")
        case .origin: ("Look up", " its origin", "Looking up its origin…")
        }
        // Edit mode has no field for writing an origin by hand, so the origin offers no add.
        let canAdd = target != .origin
        return InlineGenerate(note: note, state: ai[target] ?? .idle, failure: Self.failure(target),
                              canRetry: !aiSpent.contains(target),
                              verb: verb, object: object, working: working,
                              onAdd: canAdd ? { addOwn(target) } : nil) { writeWithAI(target) }
    }

    /// "add your own" in an empty section: edit mode, with that section's field open and the
    /// keyboard up, as its Add pill would leave it.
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
        // The field arrives with edit mode's cards; focus again once it's on screen.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if entering != nil || writingInto != nil { fieldFocused = true }
        }
    }

    /// One definition as on the card. Several each start with a small "(a)", "(b)", "(c)":
    /// 15 pt regular in the faintest ink, in a column of its own, so wrapped lines line up
    /// with the first word, not under the letter.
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

    /// A small faint "(a)" in its own column, on the first line's baseline, with the text
    /// beside it. The column is as wide as the widest letter's mark, so every entry's text
    /// starts at the same place.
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

    /// What an empty section says outside edit mode: the same words as in edit mode, in the
    /// page type and the faintest ink.
    private func emptySectionNote(_ text: String) -> some View {
        // Never shrinks: at the foot of the last section the page offers it less height than
        // it needs, and the page text's shrink-to-fit set it at 60%. It wraps instead.
        Text(text)
            .font(Theme.detailDefinitionFont)
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.ink5)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The page text type (Theme.detailDefinitionFont), stepping down before it would overflow.
    private func big(_ text: String, ink: AnyShapeStyle = AnyShapeStyle(Color.ink3)) -> some View {
        Text(text)
            .font(Theme.detailDefinitionFont)
            .tracking(Theme.definitionTracking)
            .foregroundStyle(ink)
            .minimumScaleFactor(0.6)
    }

    /// Each example in the page type, in quotes, with the word itself on a grey highlight. With several
    /// definitions each starts with its definition's "(a)", "(b)", in the same small faint mark
    /// and column as on Definitions.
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

    /// `sentence` with every use of `word` marked for `WordHighlight` and set in full ink,
    /// including its common inflections (lambent → lambently, belie → belied, belying).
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

    /// Similar words under the page's own label, then the opposites under a second label set
    /// the same way as the page label (page type, .ink2, 12 pt to its content). Opposites only
    /// show when there are some, or while editing so you can add one.
    /// It carries its own page label, so in edit mode Synonyms and Antonyms each get a card.
    private func related(similar: [String], opposite: [String], heading: String) -> some View {
        VStack(alignment: .leading, spacing: editing ? Self.cardGap : 56) {
            VStack(alignment: .leading, spacing: Self.labelGap) {
                sectionLabel(heading, motif: .synonyms)
                    .modifier(quiet(typingEntry))
                pills(similar, kind: .synonyms)
            }
            .modifier(EditCard(on: editing))
            // Always there, even when empty, so you can see Edit can add some.
            VStack(alignment: .leading, spacing: Self.labelGap) {
                sectionLabel("Antonyms", motif: .antonyms)
                    .modifier(quiet(typingEntry))
                pills(opposite, kind: .antonyms)
            }
            .modifier(EditCard(on: editing))
        }
    }

    /// Word pills, the size of the bottom button. A word saved in Vocab is a filled pill that
    /// opens its page; any other word is a duller grey pill led by a plus button, held to add it. In
    /// edit mode every pill gets a remove ×, and a relation list ends with an Add pill for
    /// writing in your own word.
    private func pills(_ words: [String], kind: Relation?, emptyNote: Bool = true) -> some View {
        let byText = savedByText
        // An empty flow would still take a slot (and its 16 pt gap) in the column, so an empty
        // list's message would sit further from its label than Usage's does.
        let hasPills = !words.isEmpty
            || (editing && kind.map { !(suggested[$0] ?? []).isEmpty || entering == $0 } == true)
        return VStack(alignment: .leading, spacing: 16) {
            if hasPills {
            FlowLayout(spacing: 10, lineSpacing: 10) {
                ForEach(words, id: \.self) { w in
                    if editing, let kind {
                        // Same-root words link one way, so only synonyms and antonyms have a
                        // word on the other end whose link back Undo restores.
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
                            // A capsule: zoom sources only clip to rounded rectangles.
                            $0.background(Theme.control).clipShape(RoundedRectangle(cornerRadius: BigPill.height / 2))
                        }
                        .accessibilityHint("Opens \(target.text)")
                        .transition(swap)
                    } else {
                        // Not in Vocab: hold to add. It keeps showing while its card is made,
                        // already looking saved, until `settle` hands over to the pill above.
                        HoldToAdd(text: w, added: adding.contains(w)) {
                            add(w, to: kind)
                        } onFolded: {
                            folded.insert(w)
                            settle(w)
                        } onTap: {
                            // A tap forms its card over the page, to read it before adding.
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
            // Same-root words say nothing when there are none: the origin above them stands.
            if editing, let kind, kind != .roots, words.isEmpty, (suggested[kind] ?? []).isEmpty, entering != kind {
                emptyEditNote(kind == .synonyms ? "No synonyms added yet." : "No antonyms added yet.")
            }
            // Add and Write with AI on their own row under the pills, at the foot of the
            // card, 40 pt under the pills (24 here + the column's 16). Same-root words have
            // no Add: Write with AI writes them with the origin.
            // Hidden while something is being typed: Save and Cancel are in the bar.
            if editing, let kind, !typingEntry {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        if kind != .roots { addPill(kind) }
                        aiPill(kind)
                    }
                    aiError(Self.target(for: kind))
                }
                // Under the origin text with no same-root words: 32 pt in all (8 + the origin's
                // 24), as under a definition's last row.
                .padding(.top, kind == .roots && words.isEmpty ? 8 : 24)
                .transition(swap)
            }
            if words.isEmpty && !editing && emptyNote {
                // Still loading, it holds a row of pills' height rather than saying there are none.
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

    /// A pill in edit mode: the word and a remove ×. Only the × removes it, through a 44 × 44 pt
    /// touch area around the glyph; the rest of the pill does nothing, so a stray tap while
    /// editing never takes a word away. The touch area overlaps the pill's padding rather than
    /// widening it, so the pill looks as it did.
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
            // The glyph keeps its 8 pt from the word and 14 pt from the pill's edge.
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

    /// How far the × button's 44 pt touch area reaches past its glyph on each side.
    private static let removeSlack: CGFloat = {
        let glyph = UIImage(systemName: "xmark",
                            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))?
            .size.width ?? 11
        return (44 - glyph) / 2
    }()

    /// An outlined pill that turns into a field: type a word, return adds it to this list.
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
        // One new word at a time: dimmed while its pill is open.
        .disabled(entering == kind)
        .opacity(entering == kind ? 0.4 : 1)
        .transition(soft)
    }

    /// The pill Add opens among the others: a dashed word pill you type into. Return or the
    /// bar's Save adds the word; Cancel drops it.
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
        // Dashed: a word still being written, not one in the list yet.
        .overlay { Capsule().strokeBorder(Color.ink4, style: StrokeStyle(lineWidth: BigPill.stroke, dash: [5, 4])) }
        .transition(soft)
    }

    /// Removes a word from this word's synonyms or antonyms, with a tap. What shows becomes
    /// the list, so a hidden dictionary word never slides into the gap (which looked like the
    /// removal hadn't worked). A word that shows here because its own card names this one is
    /// unlinked on that card too, so it doesn't come back.
    /// A same-root word only leaves this word's origin: the link is one way, so there's nothing
    /// to undo on the other word.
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
        // All of what's left is yours now, so every word in it keeps showing.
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

    // MARK: Moving between pages

    // MARK: Editing definitions and usage

    /// The list being edited: what's saved, or the page as it stood when Edit was tapped.
    private var editList: Curated { word.curated ?? snapshot ?? word.curate(tags: pageTags) }

    /// Applies a change to the word's own list and saves it. The first change turns the
    /// snapshot into the word's list; from then on it is the only source for this word.
    /// Any change drops a pending Undo, whose snapshot would wipe it; `keepUndo` is for the
    /// removal that is about to offer its own (see `removing`).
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

    /// Runs a removal, then offers to undo it: the toast "Removed “‹label›”" with Undo, which
    /// puts back this word's details, definitions and examples, and origin, and `other`'s
    /// details (a synonym or antonym's link back to this word), as they stood before. Any later
    /// change drops the Undo first (`toaster.clearUndo()`), so it can never wipe newer work.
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

    /// Removes the origin's text, and with it its same-root words.
    private func removeOrigin() {
        removing(word.origin?.text ?? "Origin") {
            if rewriting == Self.originRowID { rewriting = nil }
            withAnimation(Self.change) { word.origin = nil }
            try? context.save()
        }
    }

    /// What an empty list says in edit mode, above its Add and Write with AI: the row type in
    /// the faintest ink.
    private func emptyEditNote(_ text: String) -> some View {
        Text(text)
            .font(Self.editFont)
            .foregroundStyle(.ink5)
            .fixedSize(horizontal: false, vertical: true)
            .modifier(quiet(typingEntry))
            .transition(swap)
    }

    /// Edit-mode row type: definitions, examples, the origin, their fields and the empty notes.
    /// Smaller than the page type, so a list and its controls fit.
    private static let editFont = Font.system(size: 18, weight: .medium)

    /// A row's pencil or trash: the bare Hugeicons glyph, 16 pt, in the drag grip's faint ink,
    /// with no circle. Its touch area is far bigger than the glyph (48 × 48 pt), so it's easy
    /// to hit without looking.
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

    /// A row: the sentence across the full width, and under it its pencil (rewrite in place)
    /// and trash (remove), lined up with the text. Rewriting swaps the row for a field on the
    /// raised plate, like the one Add opens. `letter` leads the sentence with its "(a)";
    /// `hangs` keeps that column empty, for a group's later rows. `grip`: the row sits in a
    /// `ReorderList`, after its grip.
    @ViewBuilder
    private func editRow(_ id: UUID, _ text: Text, letter: Int? = nil, hangs: Bool = false, grip: Bool = true,
                         current: String, remove label: String, onRemove: @escaping () -> Void) -> some View {
        if rewriting == id {
            entryField($rewriteDraft, placeholder: "") { saveRewrite(id) }
                // The plate reaches back over the grip to the page margin, as Add's does; with no
                // grip, a little past the text so it doesn't sit on the plate's edge.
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
                // The example's word on its highlight; other rows draw as usual. A sentence
                // Write with AI just added writes itself in, its letter mark with it.
                .textRenderer(WordHighlight(fill: Theme.highlight, elapsed: written[id] ?? WordHighlight.all,
                                             words: writtenWords[id] ?? []))
                .padding(.top, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 0) {
                    rowIcon("Edit", EditIcon()) { startRewrite(id, current) }
                    rowIcon(label, TrashIcon(), action: onRemove)
                }
                // The pencil's left edge on the text's edge; its touch area reaches past it.
                .padding(.leading, -16)
                // While its sentence streams in, a new row's tools wait. They follow its last
                // word in (see `writeIn`) with the words' own move, smaller: 4 pt up, 2 pt of blur.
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

    /// Saves the rewritten text into the definition or example with this id; left empty, the
    /// entry keeps what it had.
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

    /// A multi-line field for a new or rewritten entry. Return or the bar's Save ends it;
    /// the bar's Cancel drops it.
    private func entryField(_ draft: Binding<String>, placeholder: String, onDone: @escaping () -> Void) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(placeholder, text: draft, axis: .vertical)
                .font(Self.editFont)
                .foregroundStyle(.ink)
                .lineLimit(1...6)
                .submitLabel(.done)
                .focused($fieldFocused)
                // A multi-line field puts return into the text; treat it as submit.
                .onChange(of: draft.wrappedValue) { _, t in
                    guard t.contains("\n") else { return }
                    draft.wrappedValue = t.replacingOccurrences(of: "\n", with: "")
                    onDone()
                }
                .onSubmit(onDone)
                // 11 pt above and below a 22 pt line: a 44 pt row.
                .padding(.vertical, 11)
        }
        // Clear of the plate's trailing edge, as the rows' text is.
        .padding(.trailing, 12)
    }

    /// Each definition with a grip and a ×, then Add and Write with AI.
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
            // 32 pt under the last row's pencil and trash (the column's 18 + 14).
            entryControls(.definitions, placeholder: "Your definition")
                .padding(.top, 14)
        }
    }

    /// The examples in groups, one per definition in the definitions' order, each led once by
    /// its definition's letter and ending in a faint "+ Add" that writes a new example for
    /// that definition. Examples added on their own come last, with no letter. Rows reorder
    /// only within their group. One Write with AI at the foot.
    private var usageEditor: some View {
        let c = editList
        let lettered = c.senses.count > 1
        // The last group (examples on their own) only shows when it has some, or when there
        // are no definitions to group under.
        // With no examples at all there are no groups: the foot's normal Add and Write with AI.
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

    /// A group's faint "+ Add" (the pills' size, in the faintest ink), under its last row
    /// where the rows' text starts, or its field while it's open. An empty group shows its
    /// letter beside it.
    @ViewBuilder
    private func groupAdd(_ senseID: UUID?, letter: Int?) -> some View {
        if writingInto == .usage && entryGroup == senseID {
            entryField($entryDraft, placeholder: "Your example") { addEntry(.usage) }
                // Looks like a raised row: its text where the rows' text starts (after the
                // grip's column), on the lifted row's plate.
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

    /// Small Add and Write with AI buttons, sized to the 18 pt row text. Add turns into a
    /// field in its place; return adds what's typed at the end of the list.
    /// Once there are examples, usage has its Adds in its groups (`groupAdd`), so its foot is
    /// Write with AI alone; with none, it has the normal Add.
    @ViewBuilder
    private func entryControls(_ target: AITarget, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if target == .usage && !editList.examples.isEmpty {
                if !typingEntry {
                    aiButton(target, big: false)
                }
            } else if writingInto == target {
                entryField($entryDraft, placeholder: placeholder) { addEntry(target) }
                // Looks like a raised row: its text where the rows' text starts (after the
                // grip's column), on the lifted row's plate, peeking past the margin.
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

    /// The Write with AI that fills a relation list: same-root words come with the origin.
    private static func target(for kind: Relation) -> AITarget {
        switch kind {
        case .synonyms: .synonyms
        case .antonyms: .antonyms
        case .roots: .origin
        }
    }

    /// Write with AI beside a relation list's Add pill, at the pills' size.
    private func aiPill(_ kind: Relation) -> some View {
        aiButton(Self.target(for: kind), big: false)
    }

    /// Outlined like Add, the label alone: "Generate", then "Generating…" while it writes.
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

    /// What a failed Generate says, before "try again".
    private static func failure(_ target: AITarget) -> String {
        switch target {
        case .definitions, .usage: "Couldn’t generate any"
        case .synonyms, .antonyms: "Couldn’t find any"
        case .origin: "Couldn’t find its origin"
        }
    }

    /// Asks the AI for more for one list, and adds what comes back. The lists ask the AI
    /// selected for Ask, and a retry after a failure asks the cloud model, which knows more.
    /// Origin always asks the cloud model; its retry, when there's a dictionary history,
    /// only retells that history (`OriginPrompt.retellInstructions`), which needs no memory
    /// of the word. Without a cloud key everything stays with the selected AI.
    private func writeWithAI(_ target: AITarget) {
        guard ai[target] != .working else { return }
        let retry = ai[target] == .failed
        let selected = Engine.resolve(Engine(rawValue: engineRaw) ?? .automatic, groqKey: groqKey, groqModel: groqModel)
        let cloud = Engine.cloud(groqKey: groqKey, groqModel: groqModel)
        let explainer: any Explainer = (target == .origin || retry) ? (cloud ?? selected) : selected
        let history = details?.etymology?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let retell = target == .origin && retry && !history.isEmpty
        func fail() {
            // Origin has one different try left only when it can still retell the history.
            let spent = target == .origin && (retell || history.isEmpty)
            withAnimation(.strongEaseOut(0.2)) {
                ai[target] = .failed
                if spent { aiSpent.insert(target) }
            }
        }
        // Templates write canned answers, not words or definitions.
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
        // The root comes from Wiktionary's etymology when there is one, never the model's memory.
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
                    // As the row shows it, in its quote marks.
                    writeIn(examples.map { ($0.id, "“\($0.text.capitalizedFirst)”") }) { mutate { c in c.examples += examples } }
                }
            case .synonyms, .antonyms:
                let kind: Relation = target == .antonyms ? .antonyms : .synonyms
                let waiting = suggested[kind] ?? []
                let new = RelatedPrompt.parse(text, word: term,
                                              existing: (kind == .antonyms ? antonyms : synonyms) + waiting)
                if !new.isEmpty {
                    added = true
                    // Editing, suggestions until Done: marked, removable, and not yet in the
                    // list. Reading, there's no Done, so they go straight in.
                    if editing { dealIn(new, to: kind) } else { keep(new, in: kind) }
                }
            case .origin:
                // Written again whole: the text and its same-root words.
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

    /// New sentences from Write with AI stream in as Ask AI's answers do (`StreamingAnswer`),
    /// instead of all appearing at once after the wait. The row opens its space first
    /// (`change`), then its words come in one after another, 20 ms apart, each rising 6 pt out
    /// of a 5 pt blur over 0.5 s (cubic ease-out). The next sentence follows 120 ms after this
    /// one's last word starts. The pencil and trash follow the words: they start halfway
    /// through the last word's entrance, so the row lands as one wave, and rise 4 pt out of a
    /// 2 pt blur over 0.35 s (strong ease-out), a smaller move than the words', as support.
    /// With Reduce Motion the rows just fade in.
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
                // Linear: the renderer turns elapsed time into each word's own eased entrance.
                withAnimation(.linear(duration: total)) {
                    written[row.id] = total
                } completion: {
                    // Fully in: plain text from here, which looks the same.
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

    /// New words from Write with AI arrive one at a time, 70 ms apart, each blurring in as a
    /// pill does (`soft`, on `move`), so the row fills left to right instead of all at once.
    private func dealIn(_ words: [String], to kind: Relation) {
        guard !reduceMotion else {
            withAnimation(Self.change) { suggested[kind, default: []] += words }
            return
        }
        Task { @MainActor in
            for (i, w) in words.enumerated() {
                if i > 0 { try? await Task.sleep(for: .milliseconds(70)) }
                // Done was tapped meanwhile: the rest of the words stay out.
                guard editing else { return }
                withAnimation(Self.move) { suggested[kind, default: []].append(w) }
            }
        }
    }

    /// The back and next buttons. The next button names the page it leads to; on the last
    /// page that's the first, still with the down chevron, as the page carries on down to it.
    private func bottomBar(_ list: [Chunk], _ index: Int) -> some View {
        // The list loops: the last page's next is the first. On the copy of the first section
        // (`Chunk.loopID`) `index` is 0, so the bar is already the first section's.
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
                    // Raised keys, like New collection and Done in the collection sheets.
                    .buttonStyle(RaisedButtonStyle(shape: Circle()))
                    .accessibilityLabel("Back to \(list[index - 1].title)")
                    // With Reduce Motion, only the fade: no scale.
                    .transition(soft)
                }
                Spacer(minLength: 0)
                // Only as wide as its label, at the right edge.
                Button { go(1) } label: {
                    HStack(spacing: 10) {
                        // One width on every section: the pill is sized by every title it can
                        // show (laid out hidden), and only the words crossfade in place.
                        ZStack(alignment: .leading) {
                            ForEach(Array(Set(list.map(\.title))).sorted(), id: \.self) { t in
                                Text(t).hidden()
                            }
                            // Blurred across: two words of different lengths, flush left,
                            // would smear into each other in a plain crossfade.
                            Text(nextTitle)
                                .id(nextTitle)
                                .transition(soft)
                        }
                        .accessibilityHidden(true)
                        Image(systemName: "chevron.down")
                    }
                    // The page's main button keeps its size; only the word pills shrank.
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
        // The label's swap and the back button: a state change on a button tapped often.
        .animation(Self.move, value: index)
    }

    /// A page: its name in the page type leads the content in .ink2, lighter than the word
    /// and darker than the grey content, so it ranks between them.
    private func page(_ chunk: Chunk, copy: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                // Similar words labels its two lists itself (one card each in edit mode).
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
        // While something is typed, every other section fades back whole.
        .modifier(quiet(typingEntry && typingSection != chunk.id))
        // Its motifs are in colour only while it's the current section (`motifSection`). The
        // first section's copy after the last is current as `Chunk.loopID`.
        .environment(\.motifActive, motifSection == (copy ? Chunk.loopID : chunk.id))
        .environment(\.motifSkipEntrance, !copy && chunk.id == Chunk.meaningID && landedFromCopy)
        // The copy is the first section seen again: its motif fades in, never builds in or turns.
        .environment(\.motifStandIn, copy)
        // Reading, a section below the current one steps back, so the eye stays on the one at
        // the top. Not while editing, where every card is there to be worked on.
        .modifier(Recede(on: !editing, rest: Self.topFade))
    }

    /// A section's label in the page type, led by its motif (SectionMotif).
    private func sectionLabel(_ text: String, motif: SectionMotif.Kind?) -> some View {
        // The motif stands a little taller than the label's 26 pt, as it did beside 28 pt (34 pt).
        HStack(spacing: 11) {
            // In edit mode the motif goes a faint grey, so the lists lead.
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

    /// Between a section's label and its content.
    private static let labelGap: CGFloat = 28
    /// The margin between sections: well over the 28 pt between a label and its content and
    /// the 32 pt between definitions, so each section reads as its own block.
    private static let sectionGap: CGFloat = 88
    /// Between edit mode's cards: the cards themselves set the sections apart, so less.
    private static let cardGap: CGFloat = 48
    /// The fade a section passes through at the top, inside the 40 pt gap under the word.
    private static let topFade: CGFloat = 32
    /// The fade at the bottom, above the bottom bar: the next section shows through it.
    private static let bottomFade: CGFloat = 108
    /// The fade at the bottom in edit mode, above the home indicator's strip (the fade runs on
    /// through it): short and light, with no buttons there.
    private static let editBottomFade: CGFloat = 48
    /// The bottom bar: its 56 pt buttons with 12 pt above and 8 pt below.
    private static let barHeight: CGFloat = 76
    private var bottomFadeHeight: CGFloat { editing ? Self.editBottomFade : Self.bottomFade }
    /// How much of the next section a short section leaves showing at the bottom.
    private static let peek: CGFloat = 54

    /// Every section on one page, in one scroll. You can read straight through by scrolling;
    /// the next and back buttons jump a section to the top. Each section stands at least a
    /// screen tall less the peek, so with a short section at the top the next one peeks up
    /// through the bottom fade; a long one runs on under the fade and the next follows after
    /// the section margin. The last stands a full screen, so any section can reach the top.
    /// Sections fade out under the word as they scroll away. A drag down from the top of the
    /// scroll closes the page.
    private func pageStack(_ list: [Chunk], _ index: Int) -> some View {
        // In edit mode each section is only as tall as its card; the last still stands tall
        // enough to reach the top.
        let shortest = editing ? 0 : max(0, viewport - Self.topFade - Self.peek - Self.sectionGap)
        let last = max(0, viewport - Self.topFade - bottomFadeHeight)
        // Reading, a copy of the first section follows the last, so Next on the last carries on
        // down into it (see `go`). It stands tall in the last one's place.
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
                    // Laid out exactly `last` tall, so the copy's top reaches the anchor only at
                    // the very end of the scroll: a scroll by hand can't come to rest partway into
                    // it, and every landing is from the same place the real first section rests.
                    // A taller first section draws on past that height, through the bottom fade,
                    // as the real one does.
                    page(first, copy: true)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: last, maxHeight: last, alignment: .topLeading)
                        .id(Chunk.loopID)
                        // The same section again: VoiceOver reads it once, at the top.
                        .accessibilityHidden(true)
                }
            }
            .scrollTargetLayout()
        }
        // A copy reached by hand jumps to the real first section once the scroll comes to rest.
        .onScrollPhaseChange { _, phase in
            scrollIdle = phase == .idle
            if scrollIdle { landLoop() }
        }
        // The scroll's own frame, which its content never changes.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
            if h.isFinite, abs(h - viewport) > 0.5 { viewport = h }
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(reordering)
        // A lifted row's plate reaches past the page margin; the mask below still cuts the
        // top and bottom, so nothing else shows outside.
        .scrollClipDisabled()
        .scrollPosition(id: Binding(get: { currentID }, set: { if let id = $0 { currentID = id } }),
                        anchor: .top)
        .contentMargins(.top, Self.topFade, for: .scrollContent)
        .contentMargins(.bottom, bottomFadeHeight, for: .scrollContent)
        // Where the scroll starts on screen, for edit mode's top fade.
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { y in
            if y.isFinite, abs(y - scrollTop) > 0.5 { scrollTop = y }
        }
        .mask {
            // In edit mode the fades reach past the scroll to the screen's edges: up through the
            // bar and the status bar, and down through the home indicator's strip, so the cards
            // run on to both edges rather than stopping at a blank band.
            PageFadeMask(editing: editing ? 1 : 0, topFade: Self.topFade, reachUp: max(0, scrollTop),
                         bottomFade: Self.bottomFade, editBottomFade: Self.editBottomFade,
                         reachDown: homeIndicator, readingReachDown: Self.barHeight + homeIndicator)
        }
        // The top fade lives in the gap under the word, above where a section rests.
        .padding(.top, -Self.topFade)
    }

    /// The home indicator's strip at the foot of the screen, which edit mode's cards run into.
    private var homeIndicator: CGFloat { keyWindow?.safeAreaInsets.bottom ?? 0 }

    private var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }

    /// Scrolls `delta` sections. Next on the last section carries on down to the first:
    /// reading, into the copy of it after the last, then a jump to the real one once it lands.
    private func go(_ delta: Int) {
        // Taps while the page travels to the copy are dropped, so it always lands on the first.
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
        // A swipe while something is typed drops it, as Cancel would.
        if typingEntry { cancelTyping() }
        let id = list[next].id
        // Next and back: `move`, so it reads as travelling down the page without dragging on
        // a button tapped many times a visit. With Reduce Motion the page jumps instead.
        if reduceMotion {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { currentID = id }
        } else {
            withAnimation(Self.move) { currentID = id }
        }
    }

    /// Resting on the copy of the first section: on to the real one, with no motion. The two
    /// look the same, so the jump can't be seen. Waits for the scroll to come to rest and for a
    /// Next in flight to land.
    private func landLoop() {
        guard currentID == Chunk.loopID, !looping, scrollIdle, let first = chunks.first else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            landedFromCopy = true
            currentID = first.id
        }
    }

    // MARK: Words

    /// Saved words keyed by lowercased text.
    private var savedByText: [String: Word] {
        Dictionary(saved.map { ($0.text.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Up to four words, saved ones first, never this word itself.
    /// The words you added (typed, or AI suggestions you kept) first, all of them; then up to
    /// four of the dictionary's, saved ones first; never this word itself. Adding words never
    /// pushes ones already showing out of view.
    private func top(_ words: [String], saved: [String: Word], always: Set<String> = []) -> [String] {
        // The list's own order, never re-sorted: a pill doesn't move when its word is saved or
        // starts linking back. Which dictionary words show is fixed by position too: the first
        // four that aren't yours, counted the same whether or not they're saved or linked, so
        // saving one never lets a hidden word in. Yours always show, and so do linked words
        // that come after the list.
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

    /// Saved words whose own synonyms (or antonyms) name this word. Decodes every saved word's
    /// details, so it runs only into `namedByCache`.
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

    /// `list`, then whatever of `more` it doesn't already have (ignoring case).
    private func merge(_ list: [String], _ more: [String]) -> [String] {
        var out = list
        for w in more where !out.contains(where: { $0.lowercased() == w.lowercased() }) { out.append(w) }
        return out
    }

    /// Adds the AI suggestions still standing to their lists, after the words already there,
    /// as words you added. Called on Done.
    private func keepSuggestions() {
        guard suggested.values.contains(where: { !$0.isEmpty }) else { suggested = [:]; return }
        let waiting = suggested
        // In the same motion as Done itself, so the marked pills hand over to plain ones
        // rather than vanishing for a frame first.
        withAnimation(Self.change) { suggested = [:] }
        for (kind, words) in waiting where !words.isEmpty { keep(words, in: kind) }
    }

    /// Adds words to the end of one of this word's lists, as words you added, so they always
    /// show; same-root words go into its origin. Saves straight away.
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

    /// An AI suggestion waiting for Done: a sparkle marks it as the AI's, and tapping it
    /// (or its ×) drops it.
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
            // A faint tint over the outline, so suggestions read as not yet yours.
            .background(Color.ink.opacity(0.05), in: Capsule())
            .overlay { Capsule().strokeBorder(Theme.cardOutline, lineWidth: BigPill.stroke) }
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .accessibilityLabel("\(text), suggested by AI")
        .accessibilityHint("Removes the suggestion")
        .transition(swap)
    }

    /// Adds a typed word to the end of this word's synonyms or antonyms, where its field was,
    /// so it lands in place instead of jumping across the row. As a word you added it always
    /// shows, however many dictionary words come before it.
    private func addCustom(_ kind: Relation) {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        defer { draft = ""; fieldFocused = false; withAnimation(Self.change) { entering = nil } }
        guard !text.isEmpty, text.lowercased() != word.text.lowercased() else { return }
        toaster.clearUndo()
        // Same-root words have no Add; kept for completeness.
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

    // MARK: Adding held words

    /// A held word's pill has folded and its card is in the deck: the saved pill takes over.
    /// The two look the same, so the swap happens with no motion.
    private func settle(_ w: String) {
        guard folded.contains(w), savedByText[w.lowercased()] != nil else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            adding.remove(w)
            folded.remove(w)
        }
    }

    /// Looks a held word up and saves it. Confirmed the moment the hold completes (the tick,
    /// the buzz and the toast); the card is made in the background.
    private func add(_ text: String, to kind: Relation?) {
        guard !adding.contains(text) else { return }
        adding.insert(text)
        savedCount += 1
        toaster.show("Word added")
        Task {
            do {
                // The whole entry at once (definitions with examples, and the page's synonyms
                // and antonyms), so the new card is complete before it's ever opened. An
                // inflection with no meanings of its own ("plural of mystery") resolves to the
                // word it points to, which carries the definitions, examples and relations.
                let entry = try await Wiktionary.resolve(text)
                commit(text, as: entry.headword, kind: kind, senses: entry.senses, details: entry.details)
            } catch {
                withAnimation(Self.change) {
                    _ = adding.remove(text)
                    _ = folded.remove(text)
                }
                failCount += 1
                // The early toast said it was added; this one corrects it.
                toaster.show("Couldn't add “\(text)”")
            }
        }
    }

    /// Links a word just saved from this page (held, or added from its card) to this one. Both
    /// ways for synonyms and antonyms: this word goes into the new one's own list (synonyms if
    /// it was under Synonyms, antonyms under Antonyms), as a word you added, so it always shows
    /// there. Any other list (same-root words) links only from this word.
    private func link(_ added: Word, kind: Relation?) {
        // Linking changes this word's lists, so a pending Undo can no longer restore safely.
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

    /// Saves the held word (as `target`, its base form when it was an inflection) with its
    /// details, and links it to this one both ways. When it was saved as its base form, the
    /// pill's word in this list becomes the base too.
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
                // The renamed pill arrives already added and folded; it waits for its card.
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

    // MARK: Loading

    private func loadDetails() async {
        defer { ranked = SenseRanker.rank(word.senses, tags: pageTags) }
        // Details saved before sense labels existed are fetched again, once.
        if let saved = word.details, saved.senseTags != nil {
            details = saved
            pageTags = saved.senseTags
            return
        }
        details = word.details
        detailsLoading = true
        defer { detailsLoading = false }
        // The pills (or "none yet") fade in over the placeholders and the page eases
        // to its new height, instead of swapping in one frame.
        guard let fetched = try? await Wiktionary.details(for: word.text) else {
            withAnimation(Self.change) { detailsLoading = false }
            return
        }
        withAnimation(Self.change) { details = fetched }
        // Never swaps the definitions being read: the new labels are saved for the card and
        // the next visit, and used now only if they lead with the same definitions.
        if word.shownSenses(tags: fetched.senseTags).map(\.definition)
            == word.shownSenses(tags: pageTags).map(\.definition) {
            pageTags = fetched.senseTags
        }
        word.details = fetched
        try? context.save()
    }
}


/// A word too long for its line, at full size. It rests with its end fading out before the
/// speaker, glides left until its last letter sits just clear of the speaker, rests there,
/// and glides back, on a 14 s loop: 5 s still, 3 s across, 3.4 s still, 2.6 s back. The fades
/// follow it: one grows on the left as the start slides away, and the right one tightens so
/// the last letters stay clear. With Reduce Motion it stays at rest.
private struct TickerWord: View {
    let text: Text
    let wordWidth: CGFloat
    /// The line's width, which the speaker sits at the end of.
    let width: CGFloat
    @State private var atEnd = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageObscured) private var obscured

    /// The clear space kept for the speaker at the right.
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
            // The fades move by translation and scale only: animating their widths re-laid
            // the mask out and redrew it every frame of each glide.
            .mask {
                // Left fade: parked just off the left edge, slid in as the start goes away.
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 36)
                    Color.black.frame(width: fill)
                }
                .offset(x: atEnd ? 0 : -36)
                .frame(width: width, alignment: .leading)
            }
            .mask {
                // Right fade: 80 pt at rest, squeezed to 8 at the end, always stopping short
                // of the speaker. The black ahead of it is wide enough to cover the line even
                // squeezed to a tenth.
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
            // Under fog the loop stops where it is (a glide already under way finishes); it
            // carries on from there once the page is uncovered.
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

    /// Solid mask width: ten lines' worth, so the right fade still covers at a tenth.
    private var fill: CGFloat { max(width, 1) * 10 }
}

/// Wraps chips onto as many lines as they need.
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
                // Centred in the row, so plain words line up with the pills beside them.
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

/// The word in the bar while editing: one line, centred between ✕ and Done. A word too
/// long for the space starts at the leading edge and fades out at the trailing one rather
/// than ending in an ellipsis.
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

/// Marks the example's own word, for `WordHighlight`.
nonisolated struct ExampleWord: TextAttribute {}

/// Draws a rounded grey marker behind every run marked `ExampleWord`, then the text over
/// it. The marker reaches a little past the glyphs, as a highlighter would.
private struct WordHighlight: TextRenderer {
    let fill: Color
    /// Streaming in (a sentence Write with AI just added): seconds since its first word
    /// started. Its words start `step` apart and each takes `duration` to come in, as in Ask
    /// AI's answers (`RevealRenderer`). `all` draws the text whole.
    var elapsed: Double = all
    /// The word each character belongs to (`wordMap`). A glyph past its end counts as the
    /// last word; a letter mark's few glyphs ("(a)", its own text) come in with the first.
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

    /// For each character, the index of the word it's in; spaces go with the word before.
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
        // The highlight comes in with its word.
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
        // Each glyph with its word: rising into place and coming into focus as it fades in.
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

    /// How far the word holding glyph `i` has come in: cubic ease-out, quick to show and
    /// slow to settle, as Ask AI's words are.
    private func progress(_ i: Int) -> Double {
        let word = words.isEmpty ? 0 : words[min(i, words.count - 1)]
        let t = min(max((elapsed - Double(word) * Self.step) / Self.duration, 0), 1)
        return 1 - pow(1 - t, 3)
    }
}

/// A related word that isn't in Vocab: a dull grey pill led by a round grey button with a
/// plus. Holding the pill for a second draws a ring around the button: the plus's strokes
/// shrink to its centre as the ring fills, with `FillHaptics` building under the finger.
/// Letting go early drains the ring and the plus grows back. Once full, the strokes grow out
/// as a tick (`onAdd` fires: buzz and toast), and a moment later the button folds away and the
/// pill fills like a saved one (`onFolded`).
private struct HoldToAdd: View {
    let text: String
    /// Its hold completed and its card is being made (or was just made).
    let added: Bool
    let onAdd: () -> Void
    let onFolded: () -> Void
    /// A quick tap, not a hold: the word's card forms over the page.
    let onTap: () -> Void

    @State private var progress: CGFloat = 0
    @State private var pressing = false
    /// The press has outlasted a tap: the ring and the fill haptics are running.
    @State private var holding = false
    /// Starts `holding` once a press outlasts a tap; cancelled if it ends sooner.
    @State private var holdStart: Task<Void, Never>?
    /// The hold ran its full length; set before the press reports ending, so the ring never drains.
    @State private var completed = false
    @State private var pressStart = Date.distantPast
    /// The tick is showing; the pill fills once it's done.
    @State private var ticking = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let hold = 1.0
    /// A press this short is a tap: no ring, no buzz.
    private static let tapGrace = 0.15
    private static let tickFor = 0.6
    private static let fold = Animation.spring(duration: 0.3, bounce: 0)
    /// The tick is the one moment of delight here: a little give as it lands.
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
        // The button sits as far in from the pill's edge as from its top and bottom.
        .padding(.leading, showButton ? (BigPill.height - Self.button) / 2 : BigPill.padding)
        .padding(.trailing, BigPill.padding)
        .frame(height: BigPill.height)
        // A duller grey than a saved word's until it's added, then it fills like one.
        .background(filled ? Theme.control : Theme.quietControl, in: Capsule())
        .contentShape(Capsule())
        // From the leading edge, where the row anchors it, so the fold and the press agree.
        .scaleEffect(pressing ? 0.97 : 1, anchor: .leading)
        .animation(pressing ? .spring(duration: 0.12, bounce: 0) : .spring(duration: 0.2, bounce: 0), value: pressing)
        // A tap shows the word; only the full hold adds it.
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
                // The ring and the haptics wait out a tap, then fill in the time left.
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
                // Ended at (or a hair before) full: that's the completion, not a let-go.
                if Date.now.timeIntervalSince(pressStart) >= Self.hold - 0.05 {
                    complete()
                } else {
                    // Slow where you decide, quick where the app answers.
                    withAnimation(.strongEaseOut(0.2)) { progress = 0 }
                }
            }
        }
        // Adding failed: back to the plus.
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

    /// Held (or done): the key gives way to the progress ring, so it no longer looks like a button.
    private var morphed: Bool { (holding && !added) || completed }
    /// Ink for the plus, deep green for the tick on its mint key.
    private var glyphInk: Color { completed ? Self.mintTick : Color.ink }

    /// The done key: pale mint, with a deep green tick (about 4.5:1), like the study grade tints.
    private static let mint = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0x1B / 255, green: 0x44 / 255, blue: 0x29 / 255, alpha: 1)
        : UIColor(red: 0xCF / 255, green: 0xF2 / 255, blue: 0xD9 / 255, alpha: 1) })
    private static let mintTick = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0x5E / 255, green: 0xE0 / 255, blue: 0x8A / 255, alpha: 1)
        : UIColor(red: 0x12 / 255, green: 0x81 / 255, blue: 0x3A / 255, alpha: 1) })

    /// The round button: a grey raised key. Held, the key fades into a raised grey ring that
    /// bright orange fills; done, a raised mint key springs up under a deep green tick.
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
            // The tick is drawn a little larger and heavier than the plus, so it reads at a glance.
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
            // Only fades: the plus out, the tick in.
            ZStack {
                MorphGlyph(lines: AddMark.plus.lines).stroke(glyphInk, style: style).opacity(mark == .plus ? 1 : 0)
                MorphGlyph(lines: AddMark.tick.lines).stroke(glyphInk, style: style).opacity(mark == .tick ? 1 : 0)
            }
            .animation(.strongEaseOut(0.2), value: mark)
        } else {
            MorphGlyph(lines: mark.lines)
                .stroke(glyphInk, style: style)
                .animation(mark == .tick ? Self.tickIn : .strongEaseOut(0.2), value: mark)
                // A point at the centre would still draw as a dot with round caps.
                .opacity(mark == .gone ? 0 : 1)
                .animation(.strongEaseOut(0.15), value: mark)
        }
    }
}

extension WordDetailView.Chunk {
    /// The copy of the first section drawn after the last while reading, so Next on the last
    /// section keeps the page moving down (see `WordDetailView.go`).
    static let loopID = "loop"
}

/// A raised ring: a 4 pt grey track lit from the top, with thin edges and the same tight
/// drop shadow as `RaisedFace`, filled clockwise from the top by a bright orange arc.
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
            // The arc starts at 12 o'clock; rotating the shape, not the view, keeps its light on top.
            ring.rotation(.degrees(-90))
                .trim(from: 0, to: progress)
                .stroke(Color(.systemOrange).gradient, style: StrokeStyle(lineWidth: Self.width, lineCap: .round))
            // Outer and inner edges.
            Circle().strokeBorder(dark ? Color.white.opacity(0.07) : Color.black.opacity(0.14), lineWidth: 0.5)
            Circle().inset(by: Self.width)
                .stroke(dark ? Color.white.opacity(0.07) : Color.black.opacity(0.1), lineWidth: 0.5)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(dark ? 0.35 : 0.08), radius: 0.5, y: 1)
        .shadow(color: .black.opacity(dark ? 0.28 : 0.064), radius: 1.5, y: 2)
    }
}

/// A raised key in a solid colour: lit from the top, a darker lip below and a tight drop
/// shadow, like `RaisedFace`.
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

/// The add button's glyph: a plus, nothing (both strokes shrunk to the centre while the ring
/// fills), or a tick.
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

/// Two strokes whose ends slide between shapes, after benji.org's morphing icons: every glyph
/// is the same strokes, and strokes a glyph doesn't need shrink to the centre.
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

/// Two strokes' ends in a unit square (x1, y1, x2, y2 for each), animatable as one vector.
nonisolated struct GlyphLines: VectorArithmetic {
    var v: SIMD8<Double>

    static let plus = GlyphLines(v: [0.5, 0, 0.5, 1, 0, 0.5, 1, 0.5])
    static let centre = GlyphLines(v: SIMD8(repeating: 0.5))
    /// The short leg ends where the long one starts, so the two read as one stroke.
    static let tick = GlyphLines(v: [0.02, 0.55, 0.36, 0.88, 0.36, 0.88, 1, 0.14])

    static var zero: GlyphLines { GlyphLines(v: .zero) }
    static func + (a: GlyphLines, b: GlyphLines) -> GlyphLines { GlyphLines(v: a.v + b.v) }
    static func - (a: GlyphLines, b: GlyphLines) -> GlyphLines { GlyphLines(v: a.v - b.v) }
    mutating func scale(by rhs: Double) { v *= rhs }
    var magnitudeSquared: Double { (v * v).sum() }
}

/// One face of a bar button that swaps with another in place (✕ and Cancel, Edit and Save):
/// the leaving face blurs a little and shrinks a touch as it fades, so a circle turning into
/// a wide pill reads as one change rather than a flash. With Reduce Motion it only fades.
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

/// Fades a part of the page back (to `WordDetailView.dim`) and stops it taking touches.
private struct Quieted: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        content
            .opacity(on ? WordDetailView.dim : 1)
            .allowsHitTesting(!on)
            .animation(.strongEaseOut(0.2), value: on)
    }
}

/// An empty section's note and its two actions as one sentence in the page type:
/// "No examples yet. Generate an example or add your own". The sentence is in the faintest
/// ink; "Generate" and "add" are .inkAction (half a step under the heading) with a fine dashed .ink5 underline, and each is its
/// own tap target. While the AI works it reads "Generating examples…", pulsing; if it fails,
/// "Couldn't generate any. Try again or add your own."
private struct InlineGenerate: View {
    /// "No examples yet", without the full stop.
    let note: String
    let state: WordDetailView.AIState
    /// What a failure says ("Couldn't find its origin"), without the full stop.
    var failure = "Couldn’t generate any"
    /// False when another try would do nothing different: a failure then offers only add.
    var canRetry = true
    /// The action word, what it acts on, and what the sentence says while the AI works.
    var verb = "Generate"
    var object = " an example"
    var working = "Generating examples…"
    /// Nil where there's nothing to add by hand: the sentence then has no "or add your own".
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
            // Link runs take the tint: the actions' ink.
            .tint(.inkAction)
            // Never shrinks, as the note didn't: it wraps instead.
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
        // Another try would do nothing different: only add is left, if there's one.
        if onAdd != nil {
            return join([plain("\(failure). "), action("Add", "add"), plain(" your own.")])
        }
        return plain("\(failure).")
    }

    private func plain(_ s: String) -> Text { Text(verbatim: s).foregroundStyle(.ink5) }

    /// A tappable run: a link this view's openURL handles, marked for the dashed underline.
    private func action(_ s: String, _ host: String) -> Text {
        var run = AttributedString(s)
        run.link = URL(string: "\(Self.scheme)://\(host)")
        return Text(run).customAttribute(DashedRun())
    }

    private func join(_ parts: [Text]) -> Text {
        parts.dropFirst().reduce(parts.first ?? Text(verbatim: "")) { Text("\($0)\($1)") }
    }
}

/// Marks the "generating" run in `InlineGenerate`'s sentence, for its pulse.
private struct PulsingRun: TextAttribute {}

/// Marks an action in `InlineGenerate`'s sentence, for its dashed underline.
private struct DashedRun: TextAttribute {}

/// Draws `InlineGenerate`'s sentence: `PulsingRun` at `opacity` (animated), and a fine dashed
/// .ink5 line under each `DashedRun`, 1.5 pt thick and 4.5 pt below the baseline.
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
    /// The leading glyph; nil for a label alone (Generate).
    let systemImage: String?
    let title: String
    var pulsing = false
    /// Colours just the glyph; the label stays ink.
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
            // A new label blurs in over the old one ("Generate" to "Generating…").
            ZStack(alignment: .leading) {
                Text(title).id(title)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
            }
        }
        // 44 pt and 17 pt, the word pills' size; on the edit card, so a step over it.
        .font(.system(size: 17, weight: .semibold))
        .foregroundStyle(.ink)
        .padding(.leading, systemImage == nil ? 18 : 16)
        .padding(.trailing, 18)
        .frame(height: 44)
        .background(Theme.cardControl, in: Capsule())
        .contentShape(Capsule())
    }
}

/// A word-page section below the current one, dimmed by how far below the top it sits: full
/// strength within 60 pt of where a section rests, easing down to 20% by 300 pt below it. The
/// next section peeking up through the bottom fade sits well past that, so it reads as
/// what's next, not as part of what you're reading; scrolled up by hand it brightens as it
/// nears the top. Sections at or above the top keep full strength (a long current section
/// runs on above it). Opacity only: a live blur over a whole section as it scrolls costs
/// a full offscreen pass every frame.
private struct Recede: ViewModifier {
    let on: Bool
    /// Where a current section's top rests in the scroll (its top content margin).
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

/// Comes into focus from a 2 pt blur as it fades in, without scaling (`blurReplace` scales);
/// `rise` starts it that far down (negative: up) on the way in.
private struct SoftFocus: Transition {
    var rise: CGFloat = 0

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .blur(radius: phase.isIdentity ? 0 : 2)
            .offset(y: phase == .willAppear ? rise : 0)
    }
}

/// The word page's top and bottom fades, as one mask that blends between reading and edit
/// mode (`editing` 0 to 1) instead of switching. A gradient can't animate between different
/// stops, so each fade is sampled from both modes' curves at 21 points and mixed. Reading:
/// a 32 pt top fade, clear at the edge, and the 108 pt bottom fade the next section peeks
/// through (unchanged: its corners at 20% and 60% fall on samples). Editing: after
/// t2s_reader's edge fades, a veil up to the screen's top (18% at the edge) and a light dim
/// through the home indicator's strip (to 40%).
private struct PageFadeMask: View, Animatable {
    var editing: Double
    let topFade: CGFloat
    /// How far edit mode's top fade reaches up past the scroll (to the screen's top).
    let reachUp: CGFloat
    let bottomFade: CGFloat
    let editBottomFade: CGFloat
    /// How far edit mode's bottom fade reaches down past the scroll (the home indicator strip).
    let reachDown: CGFloat
    /// How far the reading fade reaches down past the scroll: through the bottom bar's strip and
    /// the home indicator's, to the screen's foot. One fade runs all the way, so the page doesn't
    /// stop at a line along the top of the bar.
    let readingReachDown: CGFloat

    var animatableData: Double {
        get { editing }
        set { editing = newValue }
    }

    var body: some View {
        let m = editing
        let up = reachUp * m, down = readingReachDown * (1 - m) + reachDown * m
        let readingHeight = bottomFade + readingReachDown
        // Where the reading fade starts to clear: the peek's top edge, 20% into the old 108 pt.
        let solid = Double(0.2 * bottomFade / max(readingHeight, 1))
        VStack(spacing: 0) {
            LinearGradient(stops: Self.stops(m, Self.readingTop, Self.editingTop), startPoint: .top, endPoint: .bottom)
                .frame(height: topFade + up)
            Rectangle()
            LinearGradient(stops: Self.stops(m, { Self.readingBottom($0, solid: solid) }, Self.editingBottom),
                           startPoint: .top, endPoint: .bottom)
                .frame(height: readingHeight * (1 - m) + (editBottomFade + reachDown) * m)
        }
        // Out into the page margins, for the lifted plate.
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

    /// Smoothstep from the edge, raised to `curve`; `peak` is how much is hidden at the edge.
    private static func edge(_ s: Double, peak: Double, curve: Double) -> Double { 1 - pow(s, curve) * peak }
    private static func fromTop(_ t: Double) -> Double { (1 - t) * (1 - t) * (1 + 2 * t) }
    private static func fromBottom(_ t: Double) -> Double { t * t * (3 - 2 * t) }

    /// Clear at the edge (the word sits above), most of the way in by the middle.
    private static func readingTop(_ t: Double) -> Double { edge(fromTop(t), peak: 1, curve: 2) }
    private static func editingTop(_ t: Double) -> Double { edge(fromTop(t), peak: 0.82, curve: 1.6) }
    /// Solid to the peek's top edge (`solid`), then one eased fade, through the bottom bar's
    /// strip, to 5% at the screen's foot: about half by the top of the bar, faint behind its
    /// buttons. Smoothstep, eased further (^0.7) so it thins early; never quite clear, as
    /// t2s_reader's edge fades are.
    private static func readingBottom(_ t: Double, solid: Double) -> Double {
        if t <= solid { return 1 }
        let s = (t - solid) / (1 - solid)
        return 1 - pow(fromBottom(s), 0.7) * 0.95
    }
    private static func editingBottom(_ t: Double) -> Double { edge(fromBottom(t), peak: 0.6, curve: 2) }
}

/// Edit mode's card behind a section (and behind each of Synonyms and Antonyms): soft white
/// in light mode, a step over the page in dark, with 28 pt corners. It reaches 16 pt out into
/// the page margin, so the text, grips and pills stay where they are; 22 pt over the label
/// and 16 pt under the last buttons; never under 200 pt tall. Off, it adds nothing.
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
                // Decoration: on Done it fades at once (0.12 s), before the layout has settled,
                // so the reading page isn't seen through a shrinking card.
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Theme.editCard)
                    .opacity(on ? 1 : 0)
                    .animation(.strongEaseOut(on ? 0.25 : 0.12), value: on)
            }
            .padding(.horizontal, on ? -Self.inset : 0)
            // One object: when the card moves (a card above it grows or shrinks), its label,
            // rows and fill move with it as a unit, rather than each finding its own way there.
            .geometryGroup()
    }
}

/// The detail page's word pills (similar and opposite words, and their Add and Write
/// with AI): 17 pt semibold in a 44 pt capsule, in step with the page's 20 pt text.
/// Three blank pills where a relation list's words will be, at the pills' own height.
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
    /// The words themselves (similar, opposite and same-root pills, saved or not, and the one
    /// being typed): 15 pt.
    static let wordFont = Font.system(size: 15, weight: .semibold)
    static let padding: CGFloat = 18
    /// Leading padding when a glyph (plus, sparkle) leads the label.
    static let iconLead: CGFloat = 14
    static let icon: CGFloat = 12
    static let stroke: CGFloat = 1.5
}

/// A sideways swipe that only starts on a horizontal move. Vertical drags never begin it,
/// so the zoom transition's drag down to close keeps working.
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

/// Waits for the screen's next frames, so motion can start only once a heavy layout has been
/// drawn (a timed sleep would start it mid-stall and skip its first part).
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

/// Shows a UIKit snapshot view (the render server's copy: cheap, nothing redrawn).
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
