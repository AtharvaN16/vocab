import CoreHaptics
import SwiftUI
import SwiftData

struct DeckView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Word.createdAt, order: .reverse) private var allWords: [Word]
    @Query(filter: #Predicate<WordCollection> { $0.isFavorites }) private var favorites: [WordCollection]

    /// All words or one collection, opened from the menu; nil is the home deck.
    @State private var scope: DeckScope?
    @State private var index = 0
    @State private var offset: CGSize = .zero
    @State private var showSearch = false
    /// A word picked in Search, open in the pushback sheet over it.
    @State private var searchPick: SearchPick?
    /// The question in the Ask panel under the parked Search sheet.
    @State private var searchQuestion: String?
    /// Search is swiped up, parked at the top over its Ask panel.
    @State private var searchParked = false
    /// A question the word sheet sends back to Search.
    @State private var searchAsk: String?
    /// A word from Search's card: the Ask panel opens on suggested questions about it.
    @State private var searchSubject: String?
    @State private var collectWord: Word?
    /// The scope whose words are open in the edit sheet (the header's pencil).
    @State private var editScope: DeckScope?
    @State private var showCollections = false
    /// The Collections page is open in the menu (debug hook).
    @State private var menuOnCollections = false
    /// Ask AI is open: the card is parked at the top and the panel sits under it.
    @State private var askOpen = false
    /// A spaced-repetition session over the open scope; nil on the normal deck.
    @State private var study: StudySession?
    /// The study card on top is turned over to its answer.
    @State private var flipped = false
    @State private var detailWord: Word?
    /// The word page is closing: its zoom back onto the card hasn't landed yet (until the
    /// cover's `onDismiss`). The deck stays covered till then, so the card's tilt and light,
    /// and its idle motion, start after the landing rather than under the shrinking page.
    @State private var detailLanding = false
    /// The top card's frame on screen, measured, for the page closing onto it (`PageGhost`).
    /// A reference, so measuring as the card moves doesn't redraw the deck.
    @State private var cardFrame = CardFrame()
    /// Ask AI was tapped on the open page: once the page has closed into its card, the card
    /// lifts off Ask for this word and question.
    @State private var detailAsk: (word: Word, question: String?)?
    /// Ask opened from a page: the word it's about (a page opened off the card's page can
    /// be another word's) and the question it opens with. Nil from a swipe up.
    @State private var askWord: Word?
    @State private var askQuestion: String?
    /// The page closing into its card for Ask: a snapshot of it that shrinks onto the card while
    /// the card lifts (see `closePageIntoCard`).
    @State private var pageGhost: PageGhost?
    @Namespace private var cardZoom
    @State private var safeTop: CGFloat = 0
    @State private var cardArea: CGRect = .zero
    /// Bumped when a pull on the Ask panel closes it, for the haptic.
    @State private var askPullCloses = 0
    /// Cards flicked away that are still flying off screen. They are drawn over the
    /// deck and ignore touches, so the next card is live the moment the finger lifts.
    @State private var flying: [FlyingCard] = []
    /// Which neighbour lies under the top card (see `trackUnderSide`).
    @State private var underSide: SwipeDirection?
    /// How far the card under the finger had come into focus when the last throw began.
    @State private var riseFrom: CGFloat = 1
    /// Fast swiping: this drag began within `quickWindow` of the last throw, or
    /// while a card was still flying. Its motion drops blur and fades (see `flip`).
    @State private var quick = false
    @State private var quickUntil: CFTimeInterval = 0
    /// Whether the last throw's rise was the simple one.
    @State private var riseSimple = false
    /// Held back after a delete so the deleted card's copy has mostly gone before the
    /// next card comes into focus: never two cards at different heights at once.
    @State private var riseDelay: Double = 0
    /// The word the hidden Ask panel was last built for (see `panelWord`).
    @State private var panelHold: Word?
    /// A long press lifted the card to show the delete button under it.
    @State private var deleteOpen = false
    /// The delete button is drawn under the card. It stays until the card has come
    /// back to rest, so it is covered rather than popping out mid return.
    @State private var deleteShown = false
    /// A deleted card's copy, dissolving where it was lifted (see `.vanish`).
    @State private var vanishing: VanishingCard?
    /// A deleted card bursting into dust from the Delete button (see `DustBurstView`).
    @State private var dust: DustBurst?
    /// Deleted words, already gone from the deck but not yet deleted from the store.
    /// The SwiftData delete and save cost 50–350 ms on the main thread, which froze the
    /// dust's first frames, so they wait until the dust has finished (`commitDeletes`).
    @State private var deleting: Set<PersistentIdentifier> = []
    @Environment(\.scenePhase) private var scenePhase
    /// A burst delete between the hold completing and its dust reaching the screen.
    @State private var pendingDelete: PendingDelete?
    /// The deleted word's card, hidden once its dust is drawing it instead.
    @State private var dustHidden: PersistentIdentifier?
    /// Bumped each time a word is favorited, to launch the heart (see `HeartBurst`).
    @State private var hearts = 0
    /// One heart per favorite, each with its own timeline, so a second favorite never
    /// yanks a heart that is still in flight back to the row.
    @State private var bursts: [UUID] = []
    /// The word just favorited: its card's corner heart waits until the burst has landed.
    @State private var heartHeld: PersistentIdentifier?
    /// The word whose card heart is arriving right now (just favorited), for a moment.
    @State private var heartArriving: PersistentIdentifier?
    /// The word just unfavorited, so its row keeps saying Unfavorite while the card goes home.
    @State private var unfavorited: PersistentIdentifier?
    /// The search button's fill, chosen in the menu.
    @AppStorage("accent") private var accentRaw = Accent.ink.rawValue
    /// Favorite was tapped and the card is holding for the heart's pop; the rows are done.
    @State private var rowsDone = false
    /// A completed delete: the rows stay fully revealed (not tied to the card, which has
    /// gone) and `rowsGone` fades them out with the card's copy, on its curve.
    @State private var rowsLeaving = false
    @State private var rowsGone = false
    /// Centre of the Favorite button's heart icon in the action row. The burst starts here.
    @State private var heartIconMidX: CGFloat = 0
    @State private var rowWidth: CGFloat = 0
    /// The pull down has passed the collect threshold (see `SwipeCard.armHaptic`).
    @State private var collectArmed = false
    /// A committed pull down: the bookmark holds where it was at release and fades
    /// out, instead of retreating with the card the way a cancelled pull does.
    @State private var collectHold: CollectHold?
    @State private var collectGone = false
    @State private var toaster = Toaster()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let rowSpace = "actionRow"
    /// How long the lifted card waits after a favorite: until the heart's pop peaks, so
    /// you see the cause before the card covers it. It then descends as the heart rises.
    private let heartHold = 0.25

    /// How much of the card stays visible below the status bar while Ask AI is open.
    private let askPeek: CGFloat = 44
    /// Space between the parked card and the top of the Ask sheet.
    private let askGap: CGFloat = 12
    private let deleteHeight: CGFloat = 56
    /// Between the Favorite and Delete buttons.
    private let rowGap: CGFloat = 12
    /// Between the lifted card and the buttons: a little more than between the buttons,
    /// so the pair reads as one row apart from the card.
    private let liftGap: CGFloat = 16
    /// How far a long press lifts the card: the Favorite | Delete row and its gap.
    private var deleteLift: CGFloat { deleteHeight + liftGap }

    private var words: [Word] {
        let words = study?.queue ?? scope?.words(from: allWords) ?? allWords
        return deleting.isEmpty ? words : words.filter { !deleting.contains($0.persistentModelID) }
    }

    var body: some View {
        let words = self.words
        let i = min(index, max(words.count - 1, 0))
        ZStack(alignment: .top) {
            deck(words: words, i: i)
                // The keyboard is for the Ask panel; the card must not resize under it.
                .ignoresSafeArea(.keyboard)
            if !words.isEmpty {
                let still = offset == .zero && flying.isEmpty && dust == nil
                askPanel(word: panelWord(words: words, i: i))
                    .task(id: PanelSync(word: words[i].persistentModelID, still: still)) {
                        await syncPanelWhenIdle(words[i], still: still)
                    }
            }
        }
        // Under the word page (a fullScreenCover, which sends no onDisappear), while its zoom
        // back is still landing, and under the page shrinking onto the card, the deck's idle
        // motion and the card's tilt and light rest.
        .pageObscured(detailWord != nil || detailLanding || pageGhost != nil)
        .onChange(of: detailWord?.persistentModelID) { old, new in
            if old != nil, new == nil { detailLanding = true }
        }
        .background(Theme.page.ignoresSafeArea())
        // Across the whole page: the dust flies well past the card's edges.
        .overlay { dustLayer }
        // Over the deck and Ask: the page shrinking onto its card.
        .overlay { ghostLayer }
        // Search uses the same medium sheet as Save to, and swipes up like a deck card
        // into the same Ask panel. The picked word's sheet is applied after it, so it
        // stacks over Search (parked or not) and pushes it back.
        .bottomSheet(isPresented: $showSearch, size: .medium, parked: $searchParked) {
            SearchView(onClose: closeSearch, pick: $searchPick, question: $searchQuestion,
                       parked: $searchParked, askRequest: $searchAsk)
        } under: { park in
            AskPanel(word: nil, subject: searchSubject, opening: searchQuestion, revealed: park.revealed,
                     onPull: park.pull, onPullEnd: park.release, onClose: park.close,
                     onPick: { searchPick = $0 })
                .equatable()
        }
        // A word the AI suggested opens in the word sheet, with its reason.
        .bottomSheet(item: aiPick, size: .medium) { pick in
            WordSheet(pick: pick) { searchAsk = $0 }
        }
        // A word typed in Search forms over everything as the card it would become.
        .pageOverlay(item: searchPick?.note == nil ? searchPick : nil) { pick in
            // Ask AI parks Search over a panel of questions about the word; nothing is asked yet.
            SearchWordStage(pick: pick, onAsk: { word in
                                searchQuestion = nil
                                searchSubject = word
                                searchAsk = ""
                            }, onDone: { searchPick = nil },
                            // Drops in once the card has cleared the top edge, so the two never cross.
                            onSaved: { toaster.show("Word saved", after: 0.2) })
        }
        // A closed Search starts fresh next time.
        .onChange(of: showSearch) { _, shown in
            if !shown { searchQuestion = nil; searchSubject = nil; searchParked = false }
        }
        // A question typed in Search is about anything, not the last word.
        .onChange(of: searchQuestion) { _, q in
            if q != nil { searchSubject = nil }
        }
        .bottomSheet(item: $collectWord, size: .tall) { AddToCollectionView(word: $0) }
        .bottomSheet(item: $editScope, size: .large) { scope in
            WordsEditor(scope: scope) { deleted in
                if let held = panelHold, deleted.contains(held.persistentModelID) { panelHold = nil }
            }
        }
        .bottomSheet(isPresented: $showCollections, size: .tall) {
            MenuView(selected: $scope, startOnCollections: menuOnCollections)
        }
        .onChange(of: showCollections) { _, shown in if !shown { menuOnCollections = false } }
        // Ask AI on the page closes it into its card and lifts the card off Ask (see
        // `closePageIntoCard`). The zoom is kept for every other close; if the page can't be
        // captured, Ask waits for the zoom to land (`onDismiss`).
        .fullScreenCover(item: $detailWord, onDismiss: {
            detailLanding = false
            guard let ask = detailAsk else { return }
            detailAsk = nil
            openAsk(about: ask.word, asking: ask.question)
        }) { word in
            WordDetailView(word: word, onAsk: { w, q in closePageIntoCard(about: w, asking: q) },
                           onClose: { closePageIntoCard(about: word, asking: nil, ask: false) })
                .navigationTransition(.zoom(sourceID: word.text, in: cardZoom))
        }
        .onChange(of: scope) { index = 0 }
        // Ask asked from a page is about that page's word; another card asks about its own.
        .onChange(of: index) {
            askWord = nil
            // A heart that arrived on the card just left doesn't arrive again on coming back.
            heartArriving = nil
        }
        .task {
            WordCollection.ensureDefaults(in: context)
            await debugHooks()
        }
        .task { await backfillDetails(); await backfillPronunciations() }
        // A delete still waiting on its dust is written before the app can be suspended.
        .onChange(of: scenePhase) { _, phase in if phase != .active { commitDeletes(now: true) } }
        // Outermost, so hoisted overlays (forming cards, confirmations) sit above the
        // sheets and fog the whole page, sheets included.
        .pageOverlayHost()
        // Above the fog: a confirmation is never behind what it confirms.
        .toastHost(toaster)
    }

    private func deck(words: [Word], i: Int) -> some View {
        VStack(spacing: 18) {
            topChrome
                .opacity(1 - askProgress)
                .backdropFaded(liftProgress)
                .allowsHitTesting(!askOpen && !deleteOpen)

            GeometryReader { geo in
                ZStack {
                    gestureHints(in: geo.size)
                    // While the card is lifted, a tap anywhere around it puts it back.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: closeDelete)
                        .allowsHitTesting(deleteOpen)
                        .accessibilityHidden(true)
                    if let study, study.queue.isEmpty {
                        studyDoneCard(study)
                            .frame(height: cardHeight(geo.size))
                            .transition(.rise(from: 0, reduce: reduceMotion))
                    } else if words.isEmpty {
                        emptyCard.frame(height: cardHeight(geo.size))
                            // Rises like the card after a delete would, waiting out the dust
                            // the same way (`riseDelay`), and leaves at once like a deck card.
                            .transition(.asymmetric(insertion: .rise(from: 0, delay: riseDelay, reduce: reduceMotion),
                                                    removal: .identity))
                    } else {
                        let width = geo.size.width
                        behindCard(words: words, i: i, width: width)
                            .frame(height: cardHeight(geo.size))
                        if deleteShown {
                            deleteButton(words[i])
                                .frame(height: cardHeight(geo.size), alignment: .bottom)
                                // Leaving, they fade over the next card instead of under it.
                                .zIndex(rowsLeaving ? 1 : 0)
                        }
                        SwipeCard(offset: $offset, allowed: allowed(words: words, i: i),
                                  flyOff: [], handOff: [.left, .right],
                                  park: [.up: askParkDistance],
                                  armHaptic: [.down],
                                  onArmChange: { collectArmed = $0 },
                                  parked: askOpen || deleteOpen,
                                  onUnpark: unpark,
                                  onTap: { tapCard(words[i]) },
                                  onLongPress: longPress,
                                  onHandOff: { dir, v in flip(dir, velocity: v, words: words, i: i, width: width) }) { dir in
                            handle(dir, words: words, i: i)
                        } content: {
                            face(words[i], flipped: flipped)
                            .matchedTransitionSource(id: words[i].text, in: cardZoom) {
                                // A study card turns over: a fixed backing here would stay put behind it.
                                $0.background(study == nil ? Theme.card : .clear).clipShape(Theme.cardShape)
                            }
                            // Measured before the tilt, so it's the card's flat frame.
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [box = cardFrame] in
                                box.rect = $0
                            }
                            // The deck's card leans with the phone, backing and all, as one card:
                            // not in a study session (the card turns over), and set aside while
                            // it is parked under Ask or lifted for delete (it eases flat, so the
                            // dust's snapshot is of a flat card).
                            .modifier(CardTilt(on: study == nil && !askOpen && !deleteOpen))
                        }
                        .accessibilityHint(askOpen ? "Closes Ask AI" : deleteOpen ? "Hides delete"
                                           : study != nil ? "Turns the card over" : "Shows all definitions")
                        .accessibilityAction(named: "Delete") { if study == nil { openDelete() } }
                        .frame(height: cardHeight(geo.size))
                        // Under its own dust, which draws it from here on.
                        .opacity(dustHidden == words[i].persistentModelID ? 0 : 1)
                        // After a throw the new top card arrives already risen to where the
                        // card under the finger was, and finishes coming into focus on the
                        // throw's own spring. The old top card is replaced by its thrown copy.
                        .id(words[i].text)
                        // Outside `.id`, or SwiftUI ignores it when the id changes.
                        .transition(.asymmetric(insertion: .rise(from: riseFrom, simple: riseSimple, delay: riseDelay,
                                                                 reduce: reduceMotion), removal: .identity))
                        ForEach(flying) { card in
                            face(card.word, flipped: card.flipped)
                                // Carries the pose the top card had, so the throw doesn't snap flat.
                                .modifier(CardTilt(on: study == nil))
                                .frame(height: cardHeight(geo.size))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                                .offset(x: card.to)
                                // Starts moving in the release frame: inserted and animated in one update.
                                .transition(.asymmetric(insertion: .thrown(from: card.from - card.to, fades: !card.simple), removal: .identity))
                        }
                        vanishingCard(height: cardHeight(geo.size))
                        // Starts on the Favorite button's heart and flies over everything.
                        ZStack {
                            ForEach(bursts, id: \.self) { _ in
                                HeartBurst(iconX: heartIconMidX - rowWidth / 2, travel: cardArea.maxY + 120, lead: heartHold)
                                    // Its keyframes are the whole entrance and exit.
                                    .transition(.identity)
                            }
                        }
                            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: hearts)
                            .frame(height: deleteHeight)
                            .frame(height: cardHeight(geo.size), alignment: .bottom)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { cardArea = $0 }
            .onChange(of: offset) { old, new in
                // Latched once per drag, so the look never switches mid-gesture.
                if old == .zero && new != .zero {
                    quick = CACurrentMediaTime() < quickUntil || !flying.isEmpty
                }
                trackUnderSide(new)
                if new == .zero && !deleteOpen && !rowsLeaving { deleteShown = false }
            }

            bottomChrome(count: words.count, i: i)
                .opacity(1 - askProgress)
                .backdropFaded(liftProgress)
                .allowsHitTesting(!askOpen && !deleteOpen)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { safeTop = $0 }
    }

    // MARK: Pieces

    /// Shorter than the available space; the gaps above and below reveal the pull hints.
    private func cardHeight(_ size: CGSize) -> CGFloat {
        min(size.height, size.width * 1.4)
    }

    /// How far the card slides up so only its bottom `askPeek` points show under the status bar.
    private var askParkDistance: CGFloat {
        let cardBottom = cardArea.minY + (cardArea.height + cardHeight(cardArea.size)) / 2
        return max(0, cardBottom - safeTop - askPeek)
    }

    /// 0 with the card at rest, 1 when parked. Everything in the Ask choreography
    /// derives from this, so dragging, releasing and interrupting stay in sync.
    private var askProgress: Double {
        if deleteShown { return 0 }
        guard askParkDistance > 0 else { return askOpen ? 1 : 0 }
        return Double(min(1, max(0, -offset.height / askParkDistance)))
    }

    /// 0 at rest, 1 with the card lifted by a long press. The menu, counter and add button
    /// recede behind it with the sheets' backdrop (`backdropFaded`), so the card and its
    /// Favorite | Delete row are the focus; they're all that's behind it on the page.
    /// Derived from the lift, so it tracks the card however it moves. After a delete the
    /// card's offset is reset at once, so it follows the rows' fade (`rowsGone`) instead,
    /// on the delete's curve.
    private var liftProgress: Double {
        if rowsLeaving { return rowsGone ? 0 : 1 }
        if deleteShown { return Double(min(1, max(0, -offset.height / deleteLift))) }
        return 0
    }

    /// Hangs off the card's bottom edge: it is laid out at its open position and
    /// pushed down by however far the card still has to travel, so the card carries it.
    private func askPanel(word: Word) -> some View {
        let p = askProgress
        return AskPanel(word: word, opening: askQuestion, revealed: askOpen, onPull: pullAsk, onPullEnd: releaseAsk, onClose: closeAsk,
                         // Kept on while Ask is open, so dropping the ghost doesn't re-render Ask.
                         warm: pageGhost != nil || askOpen)
            .equatable()
            .sensoryFeedback(.impact(weight: .light), trigger: askPullCloses)
            .padding(.top, askPeek + askGap)
            .offset(y: askParkDistance + offset.height)
            // Fades in slightly behind the card so it reads as revealed, not pasted on.
            .opacity(min(1, max(0, (p - 0.1) / 0.6)))
            .allowsHitTesting(askOpen)
            .accessibilityHidden(!askOpen)
    }

    // MARK: Delete

    struct VanishingCard: Identifiable {
        let id = UUID()
        let title: String
        let definition: String?
        let y: CGFloat
    }

    /// The burst, across the page. Its frame is read in global points to place the card.
    /// Mounted (idle) as soon as the card lifts, so the burst's first frame is ready
    /// the moment the hold completes.
    @ViewBuilder
    private var dustLayer: some View {
        if !reduceMotion, deleteShown || dust != nil {
            DustBurstView(burst: dust, onStarted: dustStarted, onFinished: { [id = dust?.id] in
                if dust?.id == id { dust = nil }
                commitDeletes()
            })
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The lifted card in global points: centred in the card area, raised by `lift`.
    private func liftedCardRect(lift: CGFloat) -> CGRect {
        let h = cardHeight(cardArea.size)
        return CGRect(x: cardArea.minX, y: cardArea.midY - h / 2 + lift, width: cardArea.width, height: h)
    }

    /// Captures the lifted card once it has settled, so the delete itself does no heavy work.
    private func prepareDust() {
        guard !reduceMotion, study == nil else { return }
        DustEngine.shared.warmUp()
        let ws = words
        let i = min(index, max(ws.count - 1, 0))
        guard ws.indices.contains(i) else { return }
        let id = ws[i].persistentModelID
        Task {
            // The lift's spring (0.3 s) has finished; the hold takes 1 s, so this is in time.
            try? await Task.sleep(for: .seconds(0.35))
            // The previous burst's grains may still drift over this card: wait for them, or
            // they'd be baked into its snapshot. (A lift plus a full hold outlasts a burst,
            // so the snapshot is still ready in time, and no burst is ever cut short.)
            while dust != nil, deleteOpen { try? await Task.sleep(for: .milliseconds(50)) }
            guard deleteOpen, !rowsDone else { return }
            DustEngine.shared.capture(word: id, rect: liftedCardRect(lift: offset.height),
                                      cornerRadius: 28)  // Theme.cardShape's radius
        }
    }

    /// Favorite and Delete side by side in one row under the card's bottom edge,
    /// uncovered together as the card lifts. The row's focus (opacity, blur, scale)
    /// is derived from the card's offset, so it stays in step whether the card is
    /// springing, being dragged back, or interrupted.
    private func deleteButton(_ word: Word) -> some View {
        let favorite = word.collections.contains { $0.isFavorites }
        let id = word.persistentModelID
        // The row says what a tap will do: Favorite or Unfavorite. Right after a tap it
        // holds until the card covers it: "Favorited" while the heart blooms out of it,
        // and Unfavorite stays put rather than flicking back to Favorite as the card drops.
        let (title, symbol) = heartHeld == id ? ("Favorited", "heart.fill")
            : favorite || unfavorited == id ? ("Unfavorite", "heart.slash")
            : ("Favorite", "heart")
        return HStack(spacing: rowGap) {
            actionRow(title, systemImage: symbol,
                      // Delete's tint treatment in grey, tinted with the ink itself (.gray barely
                      // shifts a light page). It stays tinted once favorited: the filled heart says it.
                      ink: .ink, fill: Color.ink.opacity(0.16)) { toggleFavorite(word) }
                .accessibilityLabel(favorite ? "Remove \(word.text) from Favorites" : "Add \(word.text) to Favorites")
            HoldToDelete(height: deleteHeight) { delete(word) }
                .modifier(rowReveal(row: 0))
                .accessibilityLabel("Delete \(word.text)")
        }
        // The burst is laid out across this full row, so the heart is measured from its centre.
        .coordinateSpace(.named(Self.rowSpace))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
        // Leaves with the deleted card's copy: same fade, blur and slight sink.
        .opacity(rowsGone ? 0 : 1)
        // Reduce Motion: the fade only.
        .blur(radius: rowsGone && !reduceMotion ? 8 : 0)
        .scaleEffect(rowsGone && !reduceMotion ? 0.94 : 1)
        .allowsHitTesting(deleteOpen && !rowsDone)
        .accessibilityHidden(!deleteOpen)
    }

    private func actionRow(_ title: String, systemImage: String, ink: Color, fill: Color,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .contentTransition(.symbolEffect(.replace))
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.rowSpace)).midX } action: { x in
                        heartIconMidX = x
                    }
                Text(title)
            }
                .font(.body.weight(.semibold))
                .foregroundStyle(ink)
                .frame(maxWidth: .infinity)
                .frame(height: deleteHeight)
                .background(fill, in: Theme.cardActionShape)
                .contentShape(Theme.cardActionShape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .modifier(rowReveal(row: 0))
    }

    /// `row` counts up from the card's bottom edge, the order the lift uncovers them.
    private func rowReveal(row: Int) -> RowReveal {
        if rowsLeaving { return RowReveal(p: 1, reduce: reduceMotion) }
        let start = CGFloat(row) * (deleteHeight + liftGap)
        return RowReveal(p: min(1, max(0, (-offset.height - start) / (deleteHeight + liftGap))), reduce: reduceMotion)
    }

    /// Fills the heart, then puts the card back; the change shows as it slides over.
    private func toggleFavorite(_ word: Word) {
        WordCollection.ensureDefaults(in: context)
        guard let fav = favorites.first ?? (try? context.fetch(FetchDescriptor<WordCollection>(
            predicate: #Predicate { $0.isFavorites })))?.first else { return }
        let adding = !word.collections.contains { $0.isFavorites }
        // Its own transaction: the tint flips on a short curve, together with the pop.
        withAnimation(.strongEaseOut(0.2)) {
            if adding {
                word.collections.append(fav)
                hearts += 1
                let id = UUID()
                bursts.append(id)
                let wordID = word.persistentModelID
                heartHeld = wordID
                Task {
                    try? await Task.sleep(for: .seconds(HeartBurst.length(lead: heartHold)))
                    // The floating heart has gone: the card's own heart settles in, gently.
                    if heartHeld == wordID {
                        heartArriving = wordID
                        withAnimation(.smooth(duration: 0.5)) { heartHeld = nil }
                        // Long enough for the arrival to play; after that the heart just is.
                        Task {
                            try? await Task.sleep(for: .seconds(1))
                            if heartArriving == wordID { heartArriving = nil }
                        }
                    }
                    try? await Task.sleep(for: .seconds(0.1))
                    bursts.removeAll { $0 == id }
                }
            } else {
                if heartHeld == word.persistentModelID { heartHeld = nil }
                unfavorited = word.persistentModelID
                word.collections.removeAll { $0.isFavorites }
            }
        }
        try? context.save()
        // Unfavoriting has nothing to watch: the card goes home at once.
        guard adding else { closeDelete(); return }
        rowsDone = true
        Task {
            try? await Task.sleep(for: .seconds(heartHold))
            rowsDone = false
            closeDelete(gentle: true) // no-op if a tap on the card already sent it home
        }
    }

    @ViewBuilder
    private func vanishingCard(height: CGFloat) -> some View {
        if let v = vanishing {
            CardFace(title: v.title, definition: v.definition, restingLight: true)
                .frame(height: height)
                .offset(y: v.y)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .id(v.id)
                .transition(.asymmetric(insertion: reduceMotion ? .vanishFading : .vanish, removal: .identity))
        }
    }

    private func tapCard(_ word: Word) {
        if askOpen { closeAsk() } else if deleteOpen { closeDelete() }
        else if study != nil {
            // Critically damped: an overshoot past edge-on reads as the card rocking.
            withAnimation(.spring(duration: 0.3, bounce: 0)) { flipped.toggle() }
        }
        else { openDetail(word) }
    }

    private func unpark() {
        if deleteOpen { deleteOpen = false; return }
        askOpen = false
        dismissKeyboard()
    }

    private func openDelete() {
        guard !askOpen, !deleteOpen else { return }
        underSide = nil
        unfavorited = nil
        deleteShown = true
        deleteOpen = true
        withAnimation(.spring(duration: 0.3, bounce: 0)) { offset = CGSize(width: 0, height: -deleteLift) }
        prepareDust()
    }

    /// A plain dismiss is as quick as the lift. After a favorite (`gentle`) the card
    /// settles home unhurried, like Ask's return, so the heart's moment can breathe.
    private func closeDelete() { closeDelete(gentle: false) }

    private func closeDelete(gentle: Bool) {
        guard deleteOpen else { return }
        deleteOpen = false
        withAnimation(.spring(duration: gentle ? 0.45 : 0.3, bounce: 0)) { offset = .zero }
    }

    /// The card bursts into dust from the Delete button where it was lifted (or, with
    /// Reduce Motion or no snapshot, dissolves in place) while the next one comes into
    /// focus under it, at rest. The button goes with the card.
    /// `keep` (debug demo only) plays the delete without removing the word.
    private func delete(_ word: Word, keep: Bool = false) {
        let start = CACurrentMediaTime()
        let rect = liftedCardRect(lift: offset.height)
        // The Delete button's centre, in the lifted card's points: the right half of the
        // row under the card's resting bottom edge.
        let center = CGPoint(x: (rect.width - rowGap) / 2 + rowGap + (rect.width - rowGap) / 4,
                             y: rect.height - deleteHeight / 2 - offset.height)
        let burst = reduceMotion ? nil
            : DustEngine.shared.burst(word: word.persistentModelID, rect: rect, center: center, start: start)
        guard let burst else { fadeDelete(word, keep: keep); return }
        // The moment the hold completes, only the dust starts: it is drawn off the main
        // thread, over the still-lifted card, and handed to the layer directly so no deck
        // update stands in front of it. Everything else follows in `dustStarted`.
        pendingDelete = PendingDelete(word: word, keep: keep, burst: burst, start: start)
        if !DustLayerView.play(burst) {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { dust = burst }
        }
        Task {
            // If the dust never reaches the screen, the delete still goes through.
            try? await Task.sleep(for: .seconds(0.3))
            dustStarted()
            try? await Task.sleep(for: .seconds(burst.duration + 0.2))
            if dust?.id == burst.id { dust = nil }
            commitDeletes()
        }
    }

    struct PendingDelete {
        let word: Word
        let keep: Bool
        let burst: DustBurst
        /// When the hold completed.
        let start: CFTimeInterval
    }

    /// The burst's first frame is on screen. The card under it hides and the row leaves
    /// with it (cheap, this frame); the deck moves on to the next card a frame later
    /// (re-laying out the deck costs 50–350 ms, which the dust no longer waits on).
    private func dustStarted() {
        guard let p = pendingDelete else { return }
        pendingDelete = nil
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            deleteOpen = false
            dust = p.burst  // already playing; this keeps the layer mounted until it ends
            dustHidden = p.word.persistentModelID
            rowsLeaving = true
        }
        withAnimation(.strongEaseOut(0.22)) { rowsGone = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            withTransaction(still) {
                offset = .zero
                riseFrom = 0
                // The delete's own look, whatever the last swipe was.
                riseSimple = false
                // The next card waits until the word has mostly broken up, so its text
                // never sits under the one still coming apart: 0.2 s from the hold.
                riseDelay = max(0.02, 0.2 - (CACurrentMediaTime() - p.start))
            }
            withAnimation(.strongEaseOut(0.22), completionCriteria: .logicallyComplete) {
                // Leaves the deck now; leaves the store once the dust has settled.
                if !p.keep { deleting.insert(p.word.persistentModelID) }
            } completion: {
                withTransaction(still) {
                    deleteShown = false
                    rowsLeaving = false
                    rowsGone = false
                    riseDelay = 0
                    dustHidden = nil
                }
                commitDeletes()  // no-op while dust is still flying
            }
        }
    }

    /// Reduce Motion, or no snapshot: the card dissolves in place while the next one
    /// comes into focus under it.
    private func fadeDelete(_ word: Word, keep: Bool) {
        let copy = VanishingCard(title: word.text, definition: word.primaryDefinition, y: offset.height)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            deleteOpen = false
            rowsLeaving = true
            offset = .zero
            riseFrom = 0
            riseSimple = false
            riseDelay = 0.06
        }
        withAnimation(.strongEaseOut(0.22), completionCriteria: .logicallyComplete) {
            vanishing = copy
            rowsGone = true
            if !keep { deleting.insert(word.persistentModelID) }
        } completion: {
            if vanishing?.id == copy.id { vanishing = nil }
            withTransaction(still) {
                deleteShown = false
                rowsLeaving = false
                rowsGone = false
                riseDelay = 0
            }
            commitDeletes()
        }
    }

    /// Deletes the words hidden by `delete` from the store, once no dust is flying
    /// (or `now`, when the app is leaving the foreground).
    private func commitDeletes(now: Bool = false) {
        guard !deleting.isEmpty, now || dust == nil else { return }
        let ids = deleting
        if let held = panelHold, ids.contains(held.persistentModelID) { panelHold = nil }
        for word in allWords where ids.contains(word.persistentModelID) { context.delete(word) }
        try? context.save()
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { deleting = [] }
    }

    /// The zoom lifts the card off the deck, so nothing may be lying under it.
    private func openDetail(_ word: Word) {
        underSide = nil
        detailWord = word
    }

    /// Search's pick when it came from the AI (it has a reason to show).
    private var aiPick: Binding<SearchPick?> {
        Binding(get: { searchPick?.note != nil ? searchPick : nil },
                set: { searchPick = $0 })
    }

    private func openSearch() {
        showSearch = true
    }

    private func closeSearch() {
        dismissKeyboard()
        showSearch = false
    }

    /// Lifts the card off Ask, as a swipe up does, for `word` with `question` already asked.
    private func openAsk(about word: Word, asking question: String?) {
        guard !askOpen, !deleteOpen else { return }
        underSide = nil
        askWord = word
        askQuestion = question
        askOpen = true
        withAnimation(.spring(duration: 0.45, bounce: 0)) { offset = CGSize(width: 0, height: -askParkDistance) }
    }

    /// Ask AI on the open page. The system zoom back to the card takes 0.87 s to finish (measured
    /// on an iPhone 11 Pro), and the lift could only start after it: 1.3 s in all, a queue. So
    /// the page closes itself, as one object: the cover goes at once, and in its place the page's
    /// surface shrinks onto the card (`PageGhost`). The page's text fades off it early, while it's
    /// still big, so it never meets the card's own text; the surface lands as the card (the same
    /// grain) and gives way to it. The card lifts off Ask as it lands, carrying the surface with it.
    /// `ask: false` is the page's ✕: the same close, and the card stays on the deck. (The system
    /// zoom crossfaded the page and the card at two layouts, two words and two definitions over
    /// each other, and cut the page off from the bottom as it shrank.) The drag down to close
    /// stays the system zoom: it follows the finger and can be taken back.
    private func closePageIntoCard(about word: Word, asking question: String?, ask: Bool = true) {
        guard let window = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              let snapshot = window.snapshotView(afterScreenUpdates: false) else {
            if ask { detailAsk = (word, question) }
            detailWord = nil
            return
        }
        // Cut at the page's word: the status bar and the page's top bar (8 pt + 36 pt) go, so
        // the page's word heads for where the card's is.
        // Onto the card as it actually stands (measured): the worked-out rect sat a few points
        // off it, and the surface visibly settled as it handed over to the resting card.
        let target = cardFrame.rect.isEmpty ? liftedCardRect(lift: 0) : cardFrame.rect
        let ghost = PageGhost(view: snapshot, word: word, screen: window.bounds.size,
                              cropTop: window.safeAreaInsets.top + 44, card: target)
        pageGhost = ghost
        #if DEBUG
        HitchMonitor.shared.trace(1.0)
        #endif
        // Ask is built for this word and question now, while the page still covers everything,
        // not on the frame the card starts to lift (rebuilding it there dropped two frames).
        if ask {
            let shown = words
            if shown.indices.contains(index), shown[index] == word {
                askWord = nil
                panelHold = word
            } else {
                askWord = word
            }
            askQuestion = question
        }
        // The cover goes at once. A no-animation transaction alone doesn't stop the system zoom
        // back to the card (iOS 26: recorded, the zoom still ran and the shrink played after
        // it, two words and two definitions over each other), so its controller is dismissed
        // directly, unanimated, and the binding follows.
        window.rootViewController?.presentedViewController?.dismiss(animated: false)
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { detailWord = nil }
        Task { @MainActor in
            // Three frames with the snapshot standing exactly where the page was, while the deck
            // comes back under it and Ask is built and warmed (`warm`); the shrink then runs with
            // nothing else on the main thread.
            try? await Task.sleep(for: .milliseconds(50))
            guard pageGhost?.id == ghost.id else { return }
            if reduceMotion {
                withAnimation(.strongEaseOut(0.2)) { pageGhost?.textGone = true; pageGhost?.gone = true }
            } else {
                withAnimation(.spring(duration: 0.4, bounce: 0)) { pageGhost?.landed = true }
                // The two faces don't share a layout (the card's word and definition are set
                // differently), so neither is stretched into the other: the page's text fades
                // straight off while the card's own face comes into focus on the shrinking
                // surface, blurred to sharp, at its own layout scaled with the surface. Two dense
                // layouts in a surface changing both width and height, so they take turns: the
                // page's goes at once (gone by 0.1 s), and the card's starts as it's nearly gone,
                // landing with the surface (0.4 s). Overlapped (0.05 s), the two words and two
                // definitions stood over each other for three frames (recorded on the phone).
                withAnimation(.easeOut(duration: 0.12)) { pageGhost?.textGone = true }
                withAnimation(.strongEaseOut(0.3).delay(0.1)) { pageGhost?.faceIn = true }
                // Landed, it is the card itself; this hands over to the real one unseen. For Ask
                // the card is already lifting, so it goes at 0.36 s. Staying on the deck (✕), it
                // waits until the spring has fully settled (its last points take a while), or
                // the hand-over shows as a small jump onto the resting card.
                withAnimation(.strongEaseOut(0.12).delay(ask ? 0.36 : 0.6)) { pageGhost?.gone = true }
            }
            // The lift starts as the surface lands (about 90%), so the two read as one move. Ask's
            // reveal goes with it, so its opening questions step in with the lift as on a swipe;
            // its one heavy frame falls where the lift starts from rest and the shrink is slowest.
            guard ask else {
                // Gone once it has handed over to the card (0.6 + 0.12 s).
                try? await Task.sleep(for: .seconds(reduceMotion ? 0.25 : 0.8))
                if pageGhost?.id == ghost.id { pageGhost = nil }
                // A cover dismissed through UIKit may not report back (`onDismiss`).
                detailLanding = false
                return
            }
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.12 : 0.28))
            openAsk(about: word, asking: question)
            // Gone once the lift has settled, so dropping it (and Ask's `warm`) moves nothing.
            try? await Task.sleep(for: .seconds(0.55))
            if pageGhost?.id == ghost.id { pageGhost = nil }
            detailLanding = false
        }
    }

    /// The page closing onto its card, riding the card's offset.
    @ViewBuilder
    private var ghostLayer: some View {
        if let g = pageGhost {
            PageGhostView(ghost: g, p: g.landed ? 1 : 0)
                .offset(y: offset.height)
                // Fades as one picture. SwiftUI fades each layer on its own, so mid-fade its
                // opaque surfaces half-covered the real card's text while its own text was half
                // gone: the card's text dimmed for two frames as it handed over (recorded on the
                // iPhone 11 Pro, -demo detailclose).
                .compositingGroup()
                .opacity(g.gone ? 0 : 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func closeAsk() {
        dismissKeyboard()
        askOpen = false
        withAnimation(.spring(duration: 0.45, bounce: 0)) { offset = .zero }
    }

    /// Dragging the Ask panel down carries the card with it 1:1; pulling up past
    /// the parked spot meets friction rather than a wall.
    private func pullAsk(_ dy: CGFloat) {
        let base = -askParkDistance
        let y = dy >= 0 ? min(0, base + dy) : base - rubberBand(-dy, limit: 60)
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { offset = CGSize(width: 0, height: y) }
    }

    /// Same commit rule as the parked card: far enough or a downward flick, unless
    /// the finger was heading back up on release. The spring inherits the finger's speed.
    private func releaseAsk(_ dy: CGFloat, _ vy: CGFloat) {
        let home = vy > 700 || (dy > 110 && vy > -300)
        let target: CGFloat = home ? 0 : -askParkDistance
        if home {
            askPullCloses += 1
            dismissKeyboard()
            askOpen = false
        }
        let remaining = target - offset.height
        let v = abs(remaining) > 1 ? Double(vy / remaining) : 0
        withAnimation(.interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: v)) {
            offset = CGSize(width: 0, height: target)
        }
    }

    private func rubberBand(_ x: CGFloat, limit: CGFloat) -> CGFloat {
        (1 - 1 / (x * 0.55 / limit + 1)) * limit
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    struct CollectHold {
        let pull: CGFloat
        let armed: Bool
    }

    private let bookmarkSize: CGFloat = 60

    /// The bookmark revealed as the card is pulled down. It sits on its own at the
    /// top of the deck area, apart from the card, and rises a little and grows into
    /// focus as you pull. Position, size and focus are derived from the drag offset,
    /// so they never drift from the gesture, and so does its colour (`CollectMotif`).
    /// Once the pull is armed (the haptic) a plus is punched out of it and it pops slightly
    /// larger on a spring: full size alone isn't "ready".
    /// Reduce Motion drops the rise and growth and keeps the fade and the colour.
    private func gestureHints(in size: CGSize) -> some View {
        let pull = collectHold?.pull ?? offset.height
        let armed = collectHold?.armed ?? collectArmed
        let p = min(1, max(0, pull / collectPull(size)))
        return CollectMotif(progress: p, armed: armed, size: bookmarkSize)
            .animation(.spring(duration: 0.3, bounce: 0.3)) {
                $0.scaleEffect(armed && !reduceMotion ? 1.1 : 1)
            }
            .scaleEffect(reduceMotion ? 1 : 0.5 + 0.5 * p)
            .blur(radius: 4 * (1 - p) + (collectGone ? 2 : 0))
            .opacity(collectGone ? 0 : p)
            .offset(y: reduceMotion ? 0 : 18 * (1 - p))
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// How far the card has moved when the finger reaches SwipeCard's 110 pt commit
    /// distance: a downward pull rubber-bands against 60% of the card's height.
    private func collectPull(_ size: CGSize) -> CGFloat {
        let limit = cardHeight(size) * 0.6
        guard limit > 0 else { return 50 }
        return (1 - 1 / (110 * 0.55 / limit + 1)) * limit
    }

    /// The bookmark stays where the release left it and fades out on a short curve,
    /// then goes back to following the pull once it is invisible.
    private func holdBookmark() {
        collectHold = CollectHold(pull: offset.height, armed: collectArmed)
        withAnimation(.strongEaseOut(0.18), completionCriteria: .logicallyComplete) {
            collectGone = true
        } completion: {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                collectHold = nil
                collectGone = false
            }
        }
    }

    // MARK: Moving between cards
    //
    // Both directions are mirror images. The top card follows the finger, solid,
    // and is thrown the way it was swiped; on release it fades out much faster
    // than it travels, so it never ghosts over the card beneath. The card you are
    // moving to lies underneath and comes into focus (blur, opacity, scale) as it
    // clears. Both start in the release frame: the throw travels on a spring
    // carrying the finger's speed; its fade and the rise run on short curves.

    struct FlyingCard: Identifiable {
        let id = UUID()
        let word: Word
        /// Where the finger let go of it, and where it lands just off screen.
        let from: CGFloat
        let to: CGFloat
        /// Thrown while swiping fast: flies off without fading.
        var simple = false
        /// A study card leaves showing the side it was on.
        var flipped = false
    }

    /// A drag starting this soon after a throw counts as fast swiping.
    private let quickWindow: CFTimeInterval = 0.4

    /// How far a thrown card travels to sit just off the edge of the screen.
    private func travel(_ width: CGFloat) -> CGFloat { width + 32 }

    /// The card you are swiping toward, under the top one. After a cancelled swipe
    /// it fades out as the top card covers it (`underCard` is invisible at rest, so
    /// it costs nothing there); while a thrown card is still leaving, only a live
    /// drag shows it.
    @ViewBuilder
    private func behindCard(words: [Word], i: Int, width: CGFloat) -> some View {
        let dx = offset.width
        if let side = underSide, dx != 0 || flying.isEmpty {
            let neighbor = side == .left ? i + 1 : i - 1
            if words.indices.contains(neighbor) {
                face(words[neighbor], flipped: false)
                    // Already in the pose the top card has, so taking its place changes nothing.
                    .modifier(CardTilt(on: study == nil))
                    .underCard(abs(dx) / width, simple: quick)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    // At release the new top card takes its place in the same frame.
                    .transition(.identity)
            }
        }
    }

    /// The word the Ask panel shows. Rebuilding it is the heaviest thing on this
    /// screen (36–79 ms on an iPhone 11 Pro), so while it is hidden it keeps the
    /// word it was built for and catches up once the deck has been still for a
    /// moment (`syncPanelWhenIdle`). Opening Ask always shows the current word.
    private func panelWord(words: [Word], i: Int) -> Word {
        if askOpen || (offset.height != 0 && !deleteShown) { return askWord ?? words[i] }
        // A word still turning to dust keeps the panel until it has settled, so the panel
        // isn't rebuilt (≈10 ms) in the frames the burst starts on.
        return panelHold.flatMap { held in
            words.first { $0 == held } ?? (deleting.contains(held.persistentModelID) ? held : nil)
        } ?? words[i]
    }

    /// What the panel sync waits on: the card on top, and whether the deck is still.
    private struct PanelSync: Hashable {
        let word: PersistentIdentifier
        let still: Bool
    }

    /// Rebuilds the hidden Ask panel for the current card after 0.6 s without a
    /// drag or a card in flight, so the cost never lands while you are swiping.
    /// Restarted (by its task id) whenever the deck starts or stops moving, so it waits
    /// for stillness instead of polling: with Ask open the card stays parked off zero,
    /// and a poll would wake every 0.6 s for as long as Ask was up.
    private func syncPanelWhenIdle(_ word: Word, still: Bool) async {
        guard still, panelHold != word else { return }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        panelHold = word
    }

    /// Remembers which neighbour lies under the top card: the side of the last
    /// horizontal drag. A vertical move clears it, so nothing shows under the card
    /// while it slides up for Ask or down for collections.
    private func trackUnderSide(_ offset: CGSize) {
        if offset.width != 0 {
            underSide = offset.width < 0 ? .left : .right
        } else if offset.height != 0 {
            underSide = nil
        }
    }

    /// Takes over a committed horizontal swipe at the finger's position and speed.
    /// The thrown card becomes an overlay that ignores touches, and the card under
    /// it is the deck at once, so you can keep flicking without waiting.
    private func flip(_ dir: SwipeDirection, velocity: CGFloat, words: [Word], i: Int, width: CGFloat) {
        #if DEBUG
        HitchMonitor.shared.mark()
        #endif
        let next = dir == .left ? i + 1 : i - 1
        let card = FlyingCard(word: words[i], from: offset.width,
                              to: dir == .left ? -travel(width) : travel(width), simple: quick, flipped: flipped)
        quickUntil = CACurrentMediaTime() + quickWindow
        // The throw's travel; its fade and the rise carry their own short curves.
        let spring = Animation.interpolatingSpring(duration: 0.3, bounce: 0,
                                                   initialVelocity: relative(velocity, from: card.from, to: card.to))
        // Not animated: nothing on screen should travel back toward rest.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            // Nothing lies under the new top card at rest (a card left mounted there, unseen,
            // kept following the sensor and remounted on the next throw's busiest frame).
            underSide = nil
            riseFrom = abs(card.from) / width
            riseSimple = card.simple
            flipped = false
        }
        withAnimation(spring, completionCriteria: .logicallyComplete) {
            if panelHold == nil { panelHold = words[i] }
            index = next
            // Flicking straight back: drop the copy of this word still on its way out.
            flying.removeAll { $0.word == words[next] }
            flying.append(card)
        } completion: {
            flying.removeAll { $0.id == card.id }
        }
    }

    /// SwiftUI spring velocity is relative to the distance still to travel.
    private func relative(_ velocity: CGFloat, from current: CGFloat, to target: CGFloat) -> Double {
        let remaining = target - current
        guard abs(remaining) > 1 else { return 0 }
        return Double(velocity / remaining)
    }

    private var emptyCard: some View {
        SwipeCard(offset: $offset, allowed: [], flyOff: []) { _ in
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                Text("No words yet").font(.system(size: 40, weight: .bold))
                Text("Tap search to find a word worth keeping.")
                    .font(.title3).foregroundStyle(.ink3)
                Spacer()
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.card, in: Theme.cardShape)
        }
    }

    /// The menu (collections, settings) on the left. Inside All words or a collection
    /// the menu becomes a back chevron home, and the scope's name is the title.
    private var topBar: some View {
        ZStack {
            if let scope {
                Text(scope.title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 52)
                    .transition(.blurReplace)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack {
                // Unframed, with a 44 pt touch target; the glyph lines up with the card's edge.
                Button {
                    if scope == nil { showCollections = true } else { scope = nil }
                } label: {
                    Image(systemName: scope == nil ? "line.3.horizontal" : "chevron.left")
                        .font(.system(size: 22, weight: .semibold))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(scope == nil ? "Menu" : "Back")
                Spacer()
                // Inside All words or a collection: edit its words. Mirrors the back chevron.
                if let scope {
                    Button { editScope = scope } label: {
                        EditIcon()
                            .stroke(style: TrashIcon.style(2))
                            .frame(width: 21, height: 21)
                            .frame(width: 44, height: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Edit words")
                    .transition(.blurReplace)
                }
            }
        }
        .animation(.smooth(duration: 0.3), value: scope)
    }

    /// "3/20". Verbatim pieces: interpolated `Text` literals go through a localization
    /// lookup each time, ~17 ms of the delete's re-layout on the iPhone 11 Pro.
    private func counterText(i: Int, count: Int) -> Text {
        Text("\(Text(verbatim: String(i + 1)).foregroundStyle(.ink))\(Text(verbatim: "/\(count)").foregroundStyle(.ink3))")
    }

    private func bottomBar(count: Int, i: Int) -> some View {
        HStack(alignment: .center) {
            if count > 0 {
                counterText(i: i, count: count)
                    .font(.system(size: 34, weight: .bold).monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.3), value: i)
                    .accessibilityLabel("Card \(i + 1) of \(count)")
            }
            Spacer()
            if let scope {
                // Inside All words or a collection the main action is studying it.
                Button { startStudy(scope) } label: {
                    // Same accent as the Search button it replaces.
                    let accent = Accent(rawValue: accentRaw) ?? .ink
                    Text("Study")
                        .font(Theme.pillFont)
                        .foregroundStyle(accent.glyph)
                        .padding(.horizontal, 28)
                        .frame(height: 64)
                        .background(accent.fill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .disabled(count == 0)
                .opacity(count == 0 ? 0.4 : 1)
                .transition(.blurReplace)
            } else {
                // Adding a word starts in Search.
                SearchKey(accent: Accent(rawValue: accentRaw) ?? .ink) { openSearch() }
                    // Laid out at the bar's 64 pt, so the card keeps its height; the
                    // 72 pt key reaches 4 pt past it above and below.
                    .frame(width: SearchKey.size, height: 64)
                    .transition(.blurReplace)
            }
        }
        .animation(.smooth(duration: 0.3), value: scope)
        .padding(.bottom, 8)
    }

    // MARK: Study

    /// Long-press delete is a deck action; a study session has none.
    private var longPress: (() -> Void)? {
        study == nil ? { openDelete() } : nil
    }

    @ViewBuilder
    private var topChrome: some View {
        if let study {
            studyTopBar(study).transition(.blurReplace)
        } else {
            topBar.transition(.blurReplace)
        }
    }

    @ViewBuilder
    private func bottomChrome(count: Int, i: Int) -> some View {
        if let study {
            Group {
                if study.queue.isEmpty { studyEndBar } else { gradeBar }
            }
            .transition(.blurReplace)
        } else {
            bottomBar(count: count, i: i).transition(.blurReplace)
        }
    }

    /// The deck's card, or in a study session the word-first card that turns over.
    @ViewBuilder
    private func face(_ word: Word, flipped: Bool) -> some View {
        if study != nil {
            StudyCard(word: word, flipped: flipped)
        } else {
            CardFace(word: word, heartHeld: heartHeld == word.persistentModelID,
                     heartArriving: heartArriving == word.persistentModelID)
        }
    }

    /// ✕ where the menu was, sized to stand with the counter; the progress pill centred;
    /// the deck's big counter on the right: where you are among the cards still to grade.
    private func studyTopBar(_ s: StudySession) -> some View {
        let count = s.queue.count
        let i = min(index, max(count - 1, 0))
        return ZStack {
            studyProgress(s)
            HStack {
                Button(action: endStudy) {
                    Image(systemName: "xmark")
                        .font(.system(size: 28, weight: .bold))
                        .frame(width: 44, height: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("End study")
                Spacer()
                if count > 0 {
                    counterText(i: i, count: count)
                        .font(.system(size: 34, weight: .bold).monospacedDigit())
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.3), value: i)
                        .animation(.snappy(duration: 0.3), value: count)
                        .accessibilityLabel("Card \(i + 1) of \(count) left")
                }
            }
        }
    }

    /// A short, thick pill that fills as cards are graded. The fill scales from the
    /// leading edge (a transform, not a width), clipped to the track's capsule.
    /// The accent gradient scales with it, so the full accent always sits at the tip.
    private func studyProgress(_ s: StudySession) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.ink.opacity(0.1))
            Rectangle().fill((Accent(rawValue: accentRaw) ?? .ink).gradient)
                .scaleEffect(x: s.progress, anchor: .leading)
        }
        .frame(width: 56, height: 6)
        .clipShape(Capsule())
        .animation(.snappy(duration: 0.3), value: s.progress)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((s.progress * 100).rounded())) percent")
    }

    /// The three grades, colour-coded like a traffic light: they map to FSRS's
    /// Again, Hard and Good.
    private var gradeBar: some View {
        HStack(spacing: 12) {
            gradeButton("Forgot", .again, tint: .systemRed)
            gradeButton("Almost", .hard, tint: .systemOrange)
            gradeButton("Knew it", .good, tint: .systemGreen)
        }
        .padding(.bottom, 8)
        // The light tap a swipe gives when it commits; a grade throws the card the same way.
        // The last grade gets the done card's success instead.
        .sensoryFeedback(.impact(weight: .light), trigger: study?.reviewed) { _, _ in
            study?.queue.isEmpty == false
        }
    }

    /// The tinted fill is opaque: the 14% tint flattened over the page, so it looks the same
    /// but nothing (a card passing behind) shows through.
    private func gradeButton(_ title: String, _ g: Grade, tint: UIColor) -> some View {
        Button { grade(g) } label: {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(uiColor: tint))
                .frame(maxWidth: .infinity)
                .frame(height: 64)
                .background(Theme.solidTint(tint, opacity: 0.14), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
    }

    private var studyEndBar: some View {
        Button(action: endStudy) {
            Text("Done")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 64)
                .background(Theme.control, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .padding(.bottom, 8)
    }

    /// After a session with reviews, the card rises like any other, then its lines arrive
    /// one after another with a success haptic. "Nothing due" is no achievement: it just rises.
    private func studyDoneCard(_ s: StudySession) -> some View {
        let earned = s.reviewed > 0
        return VStack(alignment: .leading, spacing: 12) {
            Text(s.reviewed == 0 ? "Nothing due" : "Done for now")
                .font(.system(size: 40, weight: .bold))
                .modifier(ArrivesOnAppear(delay: 0.08, enabled: earned))
            Text(s.reviewed == 0
                 ? (s.scope == .all ? "Every word is scheduled for later."
                    : "Every word in \(s.scope.title) is scheduled for later.")
                 : "\(s.reviewed) reviews. Words come back when you're about to forget them.")
                .font(.title3).foregroundStyle(.ink3)
                .modifier(ArrivesOnAppear(delay: 0.14, enabled: earned))
            Spacer()
            Button { startStudy(s.scope, all: true) } label: {
                Text("Study everything anyway")
                    .font(.headline).frame(maxWidth: .infinity).frame(height: 56)
                    .background(Theme.control, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))
            .disabled(s.scope.words(from: allWords).isEmpty)
            .modifier(ArrivesOnAppear(delay: 0.2, enabled: earned))
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.card, in: Theme.cardShape)
        .modifier(SucceedsOnAppear(enabled: earned))
    }

    private func startStudy(_ scope: DeckScope) { startStudy(scope, all: false) }

    /// Starts with the words due now (or every word, `all`), most overdue first.
    private func startStudy(_ scope: DeckScope, all: Bool) {
        let queue = StudySession.queue(from: scope.words(from: allWords), all: all)
        let back = study?.returnIndex ?? index
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            riseFrom = 0
            riseSimple = false
            underSide = nil
            flipped = false
        }
        withAnimation(.snappy(duration: 0.3)) {
            study = StudySession(scope: scope, queue: queue, total: queue.count, returnIndex: back)
            index = 0
        }
    }

    /// Grades already given are saved as they happen, so ending keeps them.
    private func endStudy() {
        guard let s = study else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            riseFrom = 0
            riseSimple = false
            underSide = nil
            flipped = false
        }
        withAnimation(.snappy(duration: 0.3)) {
            study = nil
            index = s.returnIndex
        }
    }

    /// Schedules the card on screen and throws it off to the left, the way a swipe
    /// forward would, while the next ungraded card rises into its place. Again puts
    /// the word back on the end of the session.
    private func grade(_ g: Grade) {
        guard var s = study, !s.queue.isEmpty, !askOpen else { return }
        let i = min(index, s.queue.count - 1)
        let word = s.queue[i]
        FSRS.review(word, grade: g)
        try? context.save()
        s.queue.remove(at: i)
        if g == .again { s.queue.append(word) }
        s.reviewed += 1
        let card = FlyingCard(word: word, from: 0, to: -travel(cardArea.width), flipped: flipped)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            riseFrom = 0
            riseSimple = false
            underSide = nil
            flipped = false
        }
        withAnimation(.spring(duration: 0.3, bounce: 0), completionCriteria: .logicallyComplete) {
            study = s
            // The next card slides into this slot; past the end, wrap to the first skipped one.
            index = i < s.queue.count ? i : 0
            flying.append(card)
        } completion: {
            flying.removeAll { $0.id == card.id }
        }
    }

    // MARK: Behaviour

    private func allowed(words: [Word], i: Int) -> Set<SwipeDirection> {
        var set: Set<SwipeDirection> = [.up, .down]
        if i < words.count - 1 { set.insert(.left) }
        if i > 0 { set.insert(.right) }
        return set
    }

    private func handle(_ dir: SwipeDirection, words: [Word], i: Int) {
        switch dir {
        case .left, .right: break // handed off to flip(_:velocity:words:i:width:)
        case .up:
            // A swipe up asks about the card itself, with Ask's opening questions.
            askWord = nil
            askQuestion = nil
            askOpen = true
        case .down:
            holdBookmark()
            collectWord = words[i]
        }
    }

    /// Words saved before their details were fetched at save time get them here, once, in the
    /// background. The details' sense labels decide which definitions a card and its page lead
    /// with, so a word that's on screen is skipped: its definition would change under the reader.
    private func backfillDetails() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-noBackfill") { return }
        #endif
        try? await Task.sleep(for: .seconds(2))
        for id in allWords.filter({ $0.details?.senseTags == nil }).map(\.persistentModelID) {
            guard !Task.isCancelled else { return }
            guard let word = allWords.first(where: { $0.persistentModelID == id }),
                  word.details?.senseTags == nil, !onScreen(word),
                  let fetched = try? await Wiktionary.details(for: word.text) else { continue }
            // Checked again: the deck may have moved, or the page opened, while it was fetched.
            guard word.details?.senseTags == nil, !onScreen(word) else { continue }
            word.details = fetched
            try? context.save()
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    /// Words saved before per-accent IPA existed get just that, merged into their existing details
    /// so nothing else on the page shifts. A failed fetch leaves the word unmarked for next launch.
    private func backfillPronunciations() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-noBackfill") { return }
        #endif
        let ids = allWords.filter { $0.details != nil && $0.details?.pronunciationsChecked != true }
            .map(\.persistentModelID)
        for id in ids {
            guard !Task.isCancelled else { return }
            // A word whose page is open is skipped (checked again after the fetch): the page
            // holds its own copy of the details, and its next edit would write the IPA back out.
            guard let word = allWords.first(where: { $0.persistentModelID == id }), !onScreen(word),
                  let fetched = try? await Wiktionary.details(for: word.text),
                  !onScreen(word), var details = word.details else { continue }
            details.ipaUS = fetched.ipaUS
            details.ipaUK = fetched.ipaUK
            details.pronunciationsChecked = true
            word.details = details
            try? context.save()
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    /// The word is showing: the top card or one beside it, its page, or the Ask panel's word.
    private func onScreen(_ word: Word) -> Bool {
        if detailWord === word || panelHold === word { return true }
        let words = self.words
        guard !words.isEmpty else { return false }
        let i = min(index, words.count - 1)
        return words[max(0, i - 1)...min(words.count - 1, i + 1)].contains { $0 === word }
    }

    private func debugHooks() async {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-hitchLog") { HitchMonitor.shared.start() }
        if args.contains("-layerDump") { LayerCensus.start() }
        if args.contains("-seedDemo") { await DemoSeed.run(context) }
        // `-restoreWords a,b,c`: looks each word up again and saves any that are missing.
        if let i = args.firstIndex(of: "-restoreWords"), let list = args[safe: i + 1] {
            await DemoSeed.restore(list.split(separator: ",").map(String.init), context)
        }
        if args.contains("-seedStress") { StressSeed.run(context) }
        // Drops every saved word's fetched details, so pages load them from the network again.
        if args.contains("-forgetDetails") {
            for w in (try? context.fetch(FetchDescriptor<Word>())) ?? [] { w.details = nil }
            try? context.save()
        }
        if let i = args.firstIndex(of: "-demo"), let screen = args[safe: i + 1] {
            try? await Task.sleep(for: .milliseconds(600))
            switch screen {
            case "search": openSearch()
            case "searchpick":
                // Opens Search, then picks `-demoWord <text>` (default "sanguine"), three times,
                // to film its forming card.
                let named = args.firstIndex(of: "-demoWord").flatMap { args[safe: $0 + 1] } ?? "sanguine"
                openSearch()
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(1.5))
                    // A real tap on a word puts the keyboard away first.
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    try? await Task.sleep(for: .seconds(0.5))
                    searchPick = SearchPick(text: named)
                    try? await Task.sleep(for: .seconds(4))
                    searchPick = nil
                }
            case "ask":
                askOpen = true
                withAnimation(.spring(duration: 0.45, bounce: 0)) { offset = CGSize(width: 0, height: -askParkDistance) }
            case "study":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
                if let c = all.first(where: { !$0.words.isEmpty }) { startStudy(.collection(c), all: true) }
            case "menu": showCollections = true
            case "collections": menuOnCollections = true; showCollections = true
            case "collect": collectWord = words.first
            case "askdetail":
                // Opens the first word's page, then taps its Ask AI.
                detailWord = words.first
                try? await Task.sleep(for: .seconds(2))
                if let w = words.first { closePageIntoCard(about: w, asking: nil) }
            case "detailclose":
                // Opens the first word's page and closes it with ✕, three times.
                for _ in 0..<3 {
                    detailWord = words.first
                    try? await Task.sleep(for: .seconds(2.5))
                    if let w = words.first { closePageIntoCard(about: w, asking: nil, ask: false) }
                    try? await Task.sleep(for: .seconds(2.5))
                }
            case "detail":
                // `-demoWord <text>` picks which word's page opens.
                let named = args.firstIndex(of: "-demoWord").flatMap { args[safe: $0 + 1] }
                detailWord = words.first { $0.text == named } ?? words.first
            case "dust":
                // Lifts the card and plays the delete three times, keeping the word.
                for _ in 0..<3 {
                    openDelete()
                    try? await Task.sleep(for: .seconds(1.3))
                    if let w = words.first { delete(w, keep: true) }
                    try? await Task.sleep(for: .seconds(2.2))
                }
            default: break
            }
        }
        #endif
    }
}

#if DEBUG
enum DemoSeed {
    static func restore(_ words: [String], _ context: ModelContext) async {
        let existing = Set((try? context.fetch(FetchDescriptor<Word>()))?.map(\.text) ?? [])
        for (n, text) in words.enumerated() where !existing.contains(text) {
            guard let senses = try? await Wiktionary.lookup(text) else { print("RESTORE failed \(text)"); continue }
            context.insert(Word(text: text, senses: senses, createdAt: .now.addingTimeInterval(Double(-n))))
            print("RESTORE added \(text)")
        }
        try? context.save()
    }

    static func run(_ context: ModelContext) async {
        // Adds only what is missing, so it can be run again on a deck that already has words.
        let existing = Set((try? context.fetch(FetchDescriptor<Word>()))?.map(\.text) ?? [])
        let literary = (try? context.fetch(FetchDescriptor<WordCollection>()))?.first { $0.name == "Literary" }
            ?? { let c = WordCollection(name: "Literary"); context.insert(c); return c }()
        let words = ["lambent", "tacit", "belie", "susurrus", "crepuscular", "ineffable",
                     "sonorous", "ephemeral", "perspicacious", "halcyon", "limpid", "evanescent",
                     "pellucid", "obdurate", "sanguine", "laconic"]
        for (n, text) in words.enumerated() where !existing.contains(text) {
            guard let senses = try? await Wiktionary.lookup(text) else { continue }
            let w = Word(text: text, senses: senses, createdAt: .now.addingTimeInterval(Double(-n)))
            context.insert(w)
            w.collections.append(literary)
        }
        try? context.save()
    }
}

/// A worst-case word for the detail page: a long single word, three long definitions with
/// long examples, more similar and opposite words than fit, a long usage note, and links to
/// every other saved word. Run again to reset it.
enum StressSeed {
    static let text = "incomprehensibilities"

    static func run(_ context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Word>())) ?? []
        let word = all.first { $0.text == text } ?? {
            let w = Word(text: text, senses: [])
            context.insert(w)
            return w
        }()
        word.createdAt = .now
        word.sensesData = (try? JSONEncoder().encode(senses)) ?? Data()
        var details = WordDetails()
        details.synonyms = ["unintelligibilities", "impenetrabilities", "inscrutabilities", "obscurities",
                            "unfathomabilities", "abstrusenesses"]
        details.antonyms = ["comprehensibilities", "intelligibilities", "lucidities", "clarities",
                            "transparencies", "plainnesses"]
        details.usage = """
            Chiefly formal or literary, and almost always plural, where it names the particular things that resist understanding rather than the quality itself. Writers reach for it when listing the puzzles of a text, a law or a bureaucracy, often with a weary or ironic tone that the sheer length of the word helps to carry.
            """
        details.senseTags = []
        word.details = details
        word.linksOut = all.filter { $0.text != text }
        try? context.save()
    }

    private static let senses = [
        Sense(partOfSpeech: "Noun",
              definition: "Things, statements or ideas that cannot be understood however carefully they are read or explained, especially when they pile up one after another in a long document.",
              examples: ["The contract's incomprehensibilities, clause after clause of cross-references and exceptions to exceptions, kept three lawyers busy for a week and still left the tenants none the wiser."]),
        Sense(partOfSpeech: "Noun",
              definition: "Aspects of a person's behaviour or choices that others cannot account for or make sense of, even after knowing them for many years.",
              examples: ["Her grandmother's incomprehensibilities, the locked drawer, the unanswered letters, the sudden trips to the coast, became the family's favourite subject at every gathering."]),
        Sense(partOfSpeech: "Noun",
              definition: "In philosophy and theology, the qualities of something so vast or so far beyond human experience that the mind cannot grasp them at all, rather than merely with difficulty.",
              examples: ["The lecture moved from the incomprehensibilities of infinity to those of time, and by the end most of the room had quietly given up taking notes."]),
    ]
}
#endif

/// One of the study-done card's lines: `Arrive`s each time the card is shown (the state
/// lives with the card, so a new session starts it hidden again). Disabled, it's just there.
private struct ArrivesOnAppear: ViewModifier {
    let delay: Double
    let enabled: Bool
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(Arrive(on: on || !enabled, delay: delay, reduceMotion: reduceMotion))
            .onAppear { on = true }
    }
}

/// A success haptic each time the view is shown, when `enabled`.
private struct SucceedsOnAppear: ViewModifier {
    let enabled: Bool
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.success, trigger: shown) { _, now in now && enabled }
            .onAppear { shown = true }
    }
}

/// Comes into focus as the lifting card uncovers it: soft, faint and slightly small to sharp.
private struct RowReveal: ViewModifier {
    let p: CGFloat
    /// Reduce Motion: it only fades in.
    var reduce = false
    func body(content: Content) -> some View {
        content
            .opacity(p)
            .blur(radius: reduce ? 0 : 4 * (1 - p))
            .scaleEffect(reduce ? 1 : 0.96 + 0.04 * p)
    }
}

/// The like burst: a soft heart blooms out of the Favorite button's icon, then floats up
/// past the descending card and off the top of the screen, fading and softening as it
/// goes. Keyframes, because the bloom and the float are different motions. Each favorite
/// gets its own heart (see `bursts`). Reduce Motion keeps the bloom and fade, without the float.
private struct HeartBurst: View {
    /// The Favorite button's heart icon, measured from the action row's centre. Applied
    /// outside the keyframes so the heart stays on the icon if the label reflows.
    let iconX: CGFloat
    /// How far up it travels: enough to clear the top of the screen.
    let travel: CGFloat
    /// When the card starts down; the flight leaves a beat after so the two cross.
    let lead: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Starts at the row icon's size (17 pt body glyph in a 60 pt heart): it grows out
    /// of the icon rather than appearing over it.
    private static let iconScale: CGFloat = 0.3
    private static let flight = 1.15
    static func length(lead: Double) -> Double { lead + 0.05 + flight }

    /// Plays once, as soon as it is on screen.
    @State private var go = false

    struct Values {
        var scale: CGFloat = HeartBurst.iconScale
        var x: CGFloat = 0
        var y: CGFloat = 0
        var opacity: Double = 0
        var blur: CGFloat = 0
    }

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: 60, weight: .semibold))
            .foregroundStyle(.ink2)
            .keyframeAnimator(initialValue: Values(), trigger: go) { heart, v in
                heart
                    .scaleEffect(v.scale)
                    .blur(radius: v.blur)
                    .opacity(v.opacity)
                    .offset(x: v.x, y: v.y)
            } keyframes: { _ in
                // Timeline (s): 0 the heart blooms out of the icon (fades and sharpens in,
                // no flash) · `lead` card starts down · lead+0.05 the heart floats up past it,
                // easing in and out, fading over the last half · ~1.5 gone.
                let fly = !reduceMotion
                let liftOff = lead + 0.05
                let flight = Self.flight
                // Ease-out entrances: a critically damped spring starts fast, where a
                // cubic keyframe from rest would start slow and hide the first frames.
                let appear = Spring(duration: 0.22, bounce: 0)
                KeyframeTrack(\.scale) {
                    LinearKeyframe(Self.iconScale, duration: 0.001)
                    // Sized to the step, so the bloom settles exactly at lift-off.
                    SpringKeyframe(1.0, duration: liftOff, spring: .init(duration: liftOff, bounce: 0.15))
                    CubicKeyframe(fly ? 0.85 : 1.0, duration: flight)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: 0.001)
                    SpringKeyframe(1, duration: 0.22, spring: appear)
                    LinearKeyframe(1, duration: liftOff + flight * 0.45 - 0.22)
                    CubicKeyframe(0, duration: flight * 0.55)
                }
                KeyframeTrack(\.blur) {
                    LinearKeyframe(4, duration: 0.001)
                    SpringKeyframe(0, duration: 0.22, spring: appear)
                    LinearKeyframe(0, duration: liftOff + flight * 0.45 - 0.22)
                    CubicKeyframe(3, duration: flight * 0.55)
                }
                KeyframeTrack(\.x) {
                    LinearKeyframe(0, duration: liftOff)
                    // A slight drift toward centre as it rises: an arc, not a lift on rails.
                    CubicKeyframe(fly ? -iconX * 0.6 : 0, duration: flight)
                }
                KeyframeTrack(\.y) {
                    LinearKeyframe(0, duration: liftOff)
                    // Floats: eases off the mark and keeps a steady, moderate speed out.
                    CubicKeyframe(fly ? -travel : 0, duration: flight,
                                  startVelocity: 0, endVelocity: fly ? -travel * 1.1 : 0)
                }
            }
            .offset(x: iconX)
            .onAppear { go = true }
    }
}

/// Delete needs a hold: a solid red fills in from the left, linearly over the hold,
/// with the rumble and ticks of `FillHaptics` building under it, and a firm thud when
/// it completes. Letting go early drains it quickly (slow where you are deciding, fast
/// where the app answers). A tap just flickers the fill, which hints at the hold.
private struct HoldToDelete: View {
    let height: CGFloat
    let onDelete: () -> Void

    @State private var progress: CGFloat = 0
    @State private var pressing = false
    @State private var done = 0
    /// The hold went through: the fill stays full and leaves with the row, rather than
    /// draining back the way a let-go does (which read as "cancelled").
    @State private var completed = false
    private static let hold = 1.0

    var body: some View {
        label(ink: Theme.deleteInk)
            .background(Theme.deleteFill, in: Theme.cardActionShape)
            .overlay {
                label(ink: .white)
                    .background(Color.red, in: Theme.cardActionShape)
                    .mask(alignment: .leading) {
                        Rectangle().scaleEffect(x: progress, anchor: .leading)
                    }
            }
            .contentShape(Theme.cardActionShape)
            .scaleEffect(pressing ? 0.97 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: pressing)
            .sensoryFeedback(.impact(weight: .heavy), trigger: done)
            .onLongPressGesture(minimumDuration: Self.hold, maximumDistance: 12) {
                FillHaptics.shared.stop()
                completed = true
                var full = Transaction()
                full.disablesAnimations = true
                withTransaction(full) { progress = 1 }
                done += 1
                onDelete()
            } onPressingChanged: { isDown in
                pressing = isDown
                if isDown {
                    completed = false
                    withAnimation(.linear(duration: Self.hold)) { progress = 1 }
                    FillHaptics.shared.start(duration: Self.hold)
                } else {
                    if !completed { withAnimation(.strongEaseOut(0.2)) { progress = 0 } }
                    FillHaptics.shared.stop()
                }
            }
            .onDisappear { FillHaptics.shared.stop() }
            .accessibilityElement(children: .ignore)
            .accessibilityHint("Hold to delete")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Delete") { onDelete() }
    }

    private func label(ink: Color) -> some View {
        Label("Hold", systemImage: "trash")
            .font(.body.weight(.semibold))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .frame(height: height)
    }
}

// Built from SwiftUI's own effects so SwiftUI interpolates them itself: a custom
// Animatable modifier would run our code on the main thread every frame.
private extension AnyTransition {
    /// A card thrown off the deck, placed at its landing spot just off screen.
    /// It starts at the release point (`from`, relative to that spot) and travels
    /// on the throw's spring, but fades out on its own short curve so it never
    /// lies half-transparent over the card coming up.
    /// When swiping fast (`fades: false`) it only travels, the cheapest motion there is.
    static func thrown(from offset: CGFloat, fades: Bool = true) -> AnyTransition {
        let travel = AnyTransition.modifier(active: _OffsetEffect(offset: CGSize(width: offset, height: 0)),
                                            identity: _OffsetEffect(offset: .zero))
        guard fades else { return travel }
        return travel
            .combined(with: AnyTransition.modifier(active: _OpacityEffect(opacity: 1),
                                                   identity: _OpacityEffect(opacity: 0))
                .animation(.strongEaseOut(0.15)))
    }

    /// A deleted card going: it softens, fades and sinks slightly into the deck.
    /// Inserted already visible; its identity is the gone state, so inserting it
    /// with an animation plays the exit.
    /// Reduce Motion's `vanish`: the fade alone, no shrink or blur.
    static var vanishFading: AnyTransition {
        .modifier(active: _OpacityEffect(opacity: 1), identity: _OpacityEffect(opacity: 0))
    }

    static var vanish: AnyTransition {
        let s = CGSize(width: 0.94, height: 0.94)
        return AnyTransition.modifier(active: _ScaleEffect(scale: CGSize(width: 1, height: 1)),
                                      identity: _ScaleEffect(scale: s))
            .combined(with: .modifier(active: _OpacityEffect(opacity: 1), identity: _OpacityEffect(opacity: 0)))
            .combined(with: .modifier(active: _BlurEffect(radius: 0, opaque: false),
                                      identity: _BlurEffect(radius: 8, opaque: false)))
    }

    /// The new top card finishing its rise into focus (see `underCard`), from where
    /// it was under the finger. Quick, so fast swiping never meets a soft card.
    /// When swiping fast (`simple`) there is no blur: only the scale and veil.
    /// `delay` (deletes only) holds the whole rise back, veil included.
    /// `reduce` (Reduce Motion) keeps only the veil: no growth, no blur.
    static func rise(from revealed: CGFloat, simple: Bool = false, delay: Double = 0,
                     reduce: Bool = false) -> AnyTransition {
        let p = min(1, max(0, revealed))
        let s = 0.94 + 0.06 * p
        let grow = AnyTransition.modifier(active: _ScaleEffect(scale: CGSize(width: s, height: s)),
                                          identity: _ScaleEffect(scale: CGSize(width: 1, height: 1)))
        // The veil lifts across the outgoing card's exit: no curve of its own, so it
        // rides the throw's spring (the transaction's) and reaches zero exactly as
        // that card reaches the screen edge, in both the full and the fast throw.
        var veil = AnyTransition.modifier(active: Veil(amount: Veil.amount(revealed: p)), identity: Veil(amount: 0))
        let rise = Animation.strongEaseOut(0.18).delay(delay)
        // A delete has no throw to ride, so the veil takes the rise's delayed curve.
        if delay > 0 { veil = veil.animation(rise) }
        if reduce { return veil }
        // Each part carries its own curve; nothing wraps the combination, so none overrides another.
        if simple { return grow.animation(rise).combined(with: veil) }
        let focus = AnyTransition.modifier(active: _BlurEffect(radius: 4 * (1 - p), opaque: false),
                                           identity: _BlurEffect(radius: 0, opaque: false))
        return grow.animation(rise)
            .combined(with: focus.animation(rise))
            .combined(with: veil)
    }
}

/// The feel of a hold filling under your finger: a soft rumble that swells, with ticks
/// riding on it that come harder as it fills, so the hold can be felt as well as seen.
/// It skips its first 80 ms, where a touch that is really the start of a scroll gets
/// cancelled, so brushing past while scrolling stays silent. Does nothing on hardware
/// without haptics.
@MainActor
final class FillHaptics {
    static let shared = FillHaptics()
    private let engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?
    private var pending: Task<Void, Never>?
    private static let lead = 0.08

    private init() {
        engine = CHHapticEngine.capabilitiesForHardware().supportsHaptics ? try? CHHapticEngine() : nil
        engine?.isAutoShutdownEnabled = true
    }

    /// Starts the engine off the main thread, so the first fill doesn't wait on it. Called
    /// as each press begins (the engine shuts down when idle).
    func prewarm() {
        engine?.start(completionHandler: nil)
    }

    func start(duration: Double) {
        stop()
        guard engine != nil else { return }
        // Warm before the 80 ms lead runs out, rather than starting it synchronously then.
        prewarm()
        pending = Task {
            try? await Task.sleep(for: .seconds(Self.lead))
            guard !Task.isCancelled else { return }
            play(duration - Self.lead)
        }
    }

    func stop() {
        pending?.cancel()
        pending = nil
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
    }

    private func play(_ d: Double) {
        guard let engine, d > 0 else { return }
        var events = [CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.25),
        ], relativeTime: 0, duration: d)]
        // Ticks every 120 ms, climbing in strength and crispness.
        let ticks = Int(d / 0.12)
        for i in 0..<ticks {
            let f = Float(i) / Float(max(ticks - 1, 1))
            events.append(CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55 + 0.35 * f),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35 + 0.4 * f),
            ], relativeTime: Double(i) * 0.12))
        }
        // The rumble swells from clearly there to full.
        let swell = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
            .init(relativeTime: 0, value: 0.45),
            .init(relativeTime: d, value: 1),
        ], relativeTime: 0)
        do {
            try engine.start()
            let p = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: events, parameterCurves: [swell]))
            try p.start(atTime: CHHapticTimeImmediate)
            player = p
        } catch {
            player = nil
        }
    }
}

/// The word page as it closes onto its card for Ask.
/// The deck's top card frame, kept outside the view's state.
private final class CardFrame { var rect: CGRect = .zero }

private struct PageGhost: Identifiable {
    let id = UUID()
    let view: UIView
    let word: Word
    let screen: CGSize
    /// Where the page is cut once it's on the card, in its own points.
    let cropTop: CGFloat
    /// The card at rest, in global points.
    let card: CGRect
    var landed = false
    var textGone = false
    /// The card's own face has come into focus on the surface.
    var faceIn = false
    var gone = false
}

/// Shows a UIKit snapshot view (cheap: the render server's copy, nothing redrawn).
private struct SnapshotHost: UIViewRepresentable {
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

/// The page's surface, from the full screen (p = 0) to the card at rest (p = 1): its frame
/// and corners move between the two. The page's snapshot rides in it, scaled to its width and
/// cut at `cropTop`, fading out; the card's face rides in it at the card's own layout, scaled
/// to the surface's width, coming in from a blur. The grain is the card's, so it lands seamless.
private struct PageGhostView: View, Animatable {
    let ghost: PageGhost
    var p: CGFloat

    var animatableData: CGFloat {
        get { p }
        set { p = newValue }
    }

    /// The screen's corners at the start (near the display's own), the card's at the end.
    private static let startRadius: CGFloat = 40
    private static let endRadius: CGFloat = 28

    var body: some View {
        let screen = ghost.screen, card = ghost.card
        let x = card.minX * p
        let y = card.minY * p
        let w = screen.width + (card.width - screen.width) * p
        let h = screen.height + (card.height - screen.height) * p
        let scale = w / max(screen.width, 1)
        let radius = Self.startRadius + (Self.endRadius - Self.startRadius) * p
        ZStack(alignment: .topLeading) {
            // The paper and the card's resting light, across the whole surface at every size, so
            // it has no edge inside it. The light comes in with the shrink: the page has none, the
            // card does. (The face used to bring them, laid out at the card's proportions: shorter
            // than the surface until it landed, its blurred lower edge rose through it as a wash.)
            // Sized to the surface: the snapshot below keeps the screen's layout size (it is only
            // scaled), so the stack is screen-sized, and a light left to fill it spread wider than
            // the card's and handed over a shade too bright (recorded on the phone).
            Group {
                CardSurface()
                CardLightPool(live: false)
                    .opacity(p)
            }
            .frame(width: w, height: h)
            SnapshotHost(view: ghost.view)
                .frame(width: screen.width, height: screen.height)
                .scaleEffect(scale, anchor: .topLeading)
                .offset(y: -ghost.cropTop * p * scale)
                .opacity(ghost.textGone ? 0 : 1)
            // Only the face's ink: only it comes in from the blur.
            CardFace(word: ghost.word, surface: false)
                .frame(width: card.width, height: card.height)
                .scaleEffect(w / max(card.width, 1), anchor: .topLeading)
                .blur(radius: ghost.faceIn ? 0 : 10)
                // Not quite 0, so it is laid out and drawn in the still frames before the shrink
                // (at 0 SwiftUI skips it, and its first draw cost the shrink's first two frames).
                .opacity(ghost.faceIn ? 1 : 0.001)
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .offset(x: x, y: y)
    }
}
