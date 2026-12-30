import CoreHaptics
import SwiftUI
import SwiftData

struct DeckView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Word.createdAt, order: .reverse) private var allWords: [Word]
    @Query(filter: #Predicate<WordCollection> { $0.isFavorites }) private var favorites: [WordCollection]

    @State private var scope: DeckScope?
    @State private var firstStart = FirstStart.load()
    @State private var lessonsFrom: DeckScope?
    @State private var guideShelved = false
    @State private var lessonHearts: Set<String> = []
    @State private var lessonsDone: Set<DeckGesture> = []
    @State private var lessonReturns = 0
    @State private var index = 0
    @State private var freshCard: (word: Word, from: Word?)?
    @State private var drag = CardDrag()
    @State private var search = SearchPresence()
    @State private var searchClosesInstantly = false
    @State private var detailSource: String?
    @State private var searchPick: SearchPick?
    @State private var searchQuestion: String?
    @State private var searchParked = false
    @State private var searchAsk: String?
    @State private var searchSubject: String?
    @State private var showCollections = false
    @State private var stack = StackZoom()
    @State private var titleHolding = false
    @State private var titleHolds = 0
    @State private var askOpen = false
    @State private var study: StudySession?
    @State private var studyLift: StudyLift?
    @State private var studyLiftRemoval: Task<Void, Never>?
    @State private var marks = DeckMarks()
    @State private var wordFanRemoval: Task<Void, Never>?
    @State private var wordTouch = WordFanTouch()
    @State private var pinchHold = PinchHold.none
    @State private var listPress: ListPress?
    @State private var listHold: Task<Void, Never>?
    @State private var shuffleBag = ShuffleBag()
    @State private var swap = CardSwap()
    @State private var swapProbe = SwapProbe()
    @AppStorage("studyLastQuiz") private var studyLastQuiz = false
    @State private var quizFeed = QuizFeed()
    @State private var quizPicked: String?
    @State private var quizPickedAt = 0.0
    @State private var deckExit = DeckExit()
    @State private var quizLoading: QuizLoading?
    @State private var quizPending: (scope: DeckScope, queue: [Word])?
    @State private var quizLoadingStart = Date.distantPast
    @State private var doneArmed = false
    @State private var quizLoadingTask: Task<Void, Never>?
    @State private var flipped = false
    @State private var detailWord: Word?
    @State private var detailLanding = false
    @State private var cardFrame = CardFrame()
    @State private var detailAsk: (word: Word, question: String?)?
    @State private var askWord: Word?
    @State private var askQuestion: String?
    @State private var pageGhost: PageGhost?
    @State private var opening = PageOpening()
    @State private var pageAsks = false
    @Namespace private var cardZoom
    @State private var safeTop: CGFloat = 0
    @State private var topBarFrame: CGRect = .zero
    @State private var keySlotX: CGFloat = 0
    @State private var studyKeyX: CGFloat = 0
    @State private var cardArea: CGRect = .zero
    @State private var askPullCloses = 0
    @State private var askFlightTask: Task<Void, Never>?
    @State private var askLandTick = 0
    @State private var cardProbe = OffsetProbe()
    @State private var askPullBase: CGFloat?
    @State private var askHintGone = false
    @State private var askHintBox = CardFrame()
    @State private var askFlight = false
    @State private var askFlying = false
    @State private var askFlightFade = false
    @State private var askDrift = SparkDrift()
    @State private var askSpark = SparkTrace()
    @State private var askFrom = SparkPose()
    @State private var askCrossed = false
    @State private var searchCardOut = false
    @State private var askCrossTaps = 0
    @State private var turnState = DeckTurnState()
    @State private var quizFrom: CGRect = .zero
    @State private var arrival = CardArrival.turn(from: 1, peeks: false)
    @State private var pile = PileSettle()
    @State private var riseDelay: Double = 0
    @State private var deleteOpen = false
    @State private var deleteShown = false
    @State private var vanishing: VanishingCard?
    @State private var dust: DustBurst?
    @State private var deleting: Set<PersistentIdentifier> = []
    @State private var covered: CoveredCard?
    @Environment(\.scenePhase) private var scenePhase
    @State private var pendingDelete: PendingDelete?
    @State private var dustHidden: PersistentIdentifier?
    @State private var stackHeld = false
    @State private var hearts = 0
    @State private var bursts: [UUID] = []
    @State private var heartHeld: PersistentIdentifier?
    @State private var heartArriving: PersistentIdentifier?
    @State private var unfavorited: PersistentIdentifier?
    @State private var rowsDone = false
    @State private var rowsLeaving = false
    @State private var rowsGone = false
    @State private var collect = CollectState()
    @State private var collectDrop = CollectDrop()
    @State private var liftTracker = LiftTracker()
    private var toaster: Toaster { .shared }
    private var undo: DeckUndo { wordTouch.undo }
    @State private var scopedWords = ScopedWords()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let rowSpace = "actionRow"
    private let heartHold = 0.25

    private let askPeek: CGFloat = 44
    private let deleteHeight: CGFloat = 56
    private let rowGap: CGFloat = 12
    private let liftGap: CGFloat = 16
    private var deleteLift: CGFloat { deleteHeight + liftGap }

    private var offset: CGSize {
        get { drag.offset }
        nonmutating set { drag.offset = newValue }
    }

    private var flying: [FlyingCard] {
        get { turnState.flying }
        nonmutating set { turnState.flying = newValue }
    }

    private var underSide: SwipeDirection? {
        get { turnState.underSide }
        nonmutating set { turnState.underSide = newValue }
    }

    private var panelHold: Word? {
        get { turnState.panelHold }
        nonmutating set { turnState.panelHold = newValue }
    }

    private var collectWord: Word? {
        get { collect.word }
        nonmutating set { collect.word = newValue }
    }

    private var collectHeld: Double? {
        get { collect.held }
        nonmutating set { collect.held = newValue }
    }

    private var collectHold: CollectHold? {
        get { collect.hold }
        nonmutating set { collect.hold = newValue }
    }

    private var collectGone: Bool {
        get { collect.gone }
        nonmutating set { collect.gone = newValue }
    }

    private var collectArmed: Bool {
        get { collect.armed }
        nonmutating set { collect.armed = newValue }
    }

    private var listKeyFrame: CGRect { marks.listKey }

    private var keyTarget: CGRect { IslandGeometry.current.closeFrame }

    private var words: [Word] {
        study.map { staying($0.queue) } ?? deckWords
    }

    private var deckWords: [Word] {
        staying(scopedWords.words(in: scope ?? .all, from: allWords, reuse: drag.movingNow || study != nil))
    }

    private func staying(_ words: [Word]) -> [Word] {
        deleting.isEmpty ? words : words.filter { !deleting.contains($0.persistentModelID) }
    }

    var body: some View {
        page
            .modifier(ArrivalHost(open: arrive))
            .pageOverlayHost()
    }

    @ViewBuilder private var page: some View {
        let words = self.words
        let i = min(index, max(words.count - 1, 0))
        AskStage(motion: AskMotion(progress: { askProgress }, lift: { askParkDistance + offset.height }), open: askOpen,
                 opening: .pull(commit: askCommit, crossed: askCrossed),
                 card: AskCard(span: cardArea.minX...max(cardArea.minX, cardArea.maxX),
                               restBottom: askRestBottom, parkDistance: askParkDistance, peek: askPeek),
                 source: { words.isEmpty ? nil : askSource(panelWord(words: words, i: i)) }, landed: askLandTick) {
            deck(words: words, i: i)
                .background { QuizSurface(on: study?.mode == .quiz, from: quizFrom) }
                .modifier(DeckCovered(opening: opening))
                .ignoresSafeArea(.keyboard)
        }
        .modifier(ObservedModifier {
            PanelSyncTask(key: words.isEmpty ? nil : PanelSync(word: words[i].persistentModelID, still: deckStill)) {
                guard !words.isEmpty else { return }
                await syncPanelWhenIdle(words[i], still: deckStill)
            }
        })
        .sensoryFeedback(.impact(weight: .light), trigger: askPullCloses)
        .sensoryFeedback(.impact(weight: .light), trigger: askCrossTaps)
        .modifier(ObservedChange(value: { AskLine(progress: askProgress, commit: askCommit, distance: askParkDistance) }) { _, line in
            crossAsk(line)
        })
        .onChange(of: askOpen) { _, open in askOpenChanged(open) }
        .modifier(DeckObscured(opening: opening,
                               also: (detailWord != nil && detailSource != nil) || detailLanding || pageGhost != nil))
        .onChange(of: detailWord?.persistentModelID) { old, new in
            if old != nil, new == nil, detailSource != nil { detailLanding = true }
        }
        .background { Theme.page.overlay { DeckTint(opening: opening) }.ignoresSafeArea() }
        .overlay(alignment: .topLeading) { LaunchWarmup() }
        .overlay(alignment: .topLeading) { askFlightLayer }
        .overlay(alignment: .topLeading) { ObservedLeaf { lessonFingers(words: words, i: i) } }
        .overlay { dustLayer }
        .overlay { pageLayers(words: words, i: i) }
        .islandSearch(presence: search, parked: $searchParked, home: homeLanguage, closesInstantly: searchClosesInstantly,
                      deckCard: words.isEmpty ? .zero : deckRestFrame, deckCardHidden: $searchCardOut) {
            SearchView(onClose: closeSearch, pick: $searchPick, question: $searchQuestion,
                       parked: $searchParked, askRequest: $searchAsk, openSaved: openSavedFromSearch,
                       zoom: cardZoom)
        } ask: { park in
            AskSource(word: nil, subject: searchSubject, opening: searchQuestion, onPull: park.pull,
                      onPullEnd: park.release, onClose: park.close, onPick: { searchPick = $0 })
        } parkedCard: {
            if !words.isEmpty {
                face(words[i], flipped: flipped)
                    .modifier(AskCardShade())
            }
        }
        .bottomSheet(item: aiPick, size: .medium) { pick in
            WordSheet(pick: pick) { searchAsk = $0 }
        }
        .pageOverlay(item: searchPick?.note == nil ? searchPick : nil) { pick in
            SearchWordStage(pick: pick, onAsk: { pick in
                                searchQuestion = nil
                                searchSubject = WordKey.token(pick.title, pick.language)
                                searchAsk = ""
                            }, onDone: { searchPick = nil },
                            onOpen: { openSavedFromSearch($0.token) })
        }
        .modifier(ObservedChange(value: { search.shown }) { _, shown in
            if !shown { searchQuestion = nil; searchSubject = nil; searchParked = false }
        })
        .onChange(of: searchQuestion) { _, q in
            if q != nil { searchSubject = nil }
        }
        .bottomSheet(item: Binding(get: { [collect] in collect.word }, set: { [collect] in collect.word = $0 }), size: .tall,
                     follow: collect.follow) {
            AddToCollectionView(word: $0, locked: LessonCards.contains($0)).environment(collectDrop).environment(collect.follow)
        }
        .overlay { liftLayer }
        .bottomSheet(isPresented: $showCollections, size: .tall) {
            menuSheet
        }
        .modifier(StudyLiftHost(lift: studyLift, zoom: stack, feed: quizFeed, close: closeStudyLift,
                                pick: pickStudy,
                                dropFailed: dropFailedQuizWords,
                                problem: { if study?.mode == .quiz { toaster.show(.failed($0)) } }))
        .modifier(wordFanHost)
        .modifier(QuizLoadingHost(loading: quizLoading, ready: quizLoadingReady, failures: quizFeed.failed.count,
                                  cancel: cancelQuizLoading, finish: finishQuizLoading, failed: failQuizLoadingIfEmpty))
        .fullScreenCover(item: $detailWord, onDismiss: {
            detailLanding = false
            detailSource = nil
            guard let ask = detailAsk else { return }
            detailAsk = nil
            openAsk(about: ask.word, asking: ask.question)
        }) { word in
            if let source = detailSource {
                WordDetailView(word: word, onAsk: { w, q in askFromDetail(about: w, asking: q) },
                               onClose: { closeDetail(word) })
                    .navigationTransition(.zoom(sourceID: source, in: cardZoom))
            } else {
                WordDetailView(word: word, onAsk: { w, q in askFromDetail(about: w, asking: q) },
                               onClose: { closeDetail(word) }, opening: opening, onPulledShut: { pageLanded() })
                    .presentationBackground(.clear)
            }
        }
        .onChange(of: scope, scopeChanged)
        .onChange(of: DeckPlace(total: allWords.count, shown: study == nil && words.indices.contains(i) ? words[i] : nil), keepPlace)
        .onChange(of: emptiedLanguage) { _, emptied in if emptied { leaveEmptiedLanguage() } }
        .modifier(ObservedChange(value: { collectWord == nil }) { _, gone in
            if !gone { toaster.clearUndo(); endUndo() }
            if gone, collectHeld != nil { withAnimation(.drawerClose) { collectHeld = nil } }
        })
        .onChange(of: index) {
            askWord = nil
            heartArriving = nil
            if let currentWord { shuffleBag.saw(currentWord) }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-lessons") { startLessons() }
            #endif
            WordCollection.ensureDefaults(in: context)
            await debugHooks()
        }
        .modifier(FirstStartHost(due: firstStart.lessonsWait && !allWords.isEmpty, zoom: stack,
                                 wait: startLessonsWhenQuiet, landed: { guideShelved = scope?.isLessons == true }))
        .task { await backfillDetails(); await backfillPronunciations() }
        .task { await MeaningSorter.sweep(context) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { commitDeletes(now: true) } else { Task { await MeaningSorter.sweep(context) } }
        }
    }

    private func arrive(_ pick: SearchPick) {
        dismissKeyboard()
        if detailWord != nil { pageLanded() }
        if askOpen { closeAsk() }
        showCollections = false
        searchPick = pick
    }

    private func deck(words: [Word], i: Int) -> some View {
        VStack(spacing: 18) {
            topChrome(count: words.count, i: i)
                .modifier(ObservedModifier { ChromeFade(away: chromeAway, lift: liftProgress) })
                .modifier(StackFadeHost(zoom: stack))
                .allowsHitTesting(!askOpen && !deleteOpen)

            GeometryReader { geo in
                ZStack {
                    ObservedLeaf { gestureHints(in: geo.size) }
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: closeDelete)
                        .allowsHitTesting(deleteOpen)
                        .accessibilityHidden(true)
                    if let study, study.mode == .quiz {
                        quizStage(study, words: words, i: i, height: cardHeight(geo.size))
                            .transition(quizSwap(0.04, from: CGSize(width: 0, height: max(0, deckRestFrame.minY - cardArea.minY))))
                    } else if let study, study.queue.isEmpty {
                        studyDoneCard(study)
                            .frame(height: cardHeight(geo.size))
                            .transition(.rise(reduce: reduceMotion))
                    } else if words.isEmpty {
                        emptyCard.frame(height: cardHeight(geo.size))
                            .transition(.asymmetric(insertion: .rise(delay: riseDelay, reduce: reduceMotion),
                                                    removal: .identity))
                    } else {
                        Group {
                            let width = geo.size.width
                            let hidden = stackHidden
                            let reveal: Animation = riseDelay > 0 ? .strongEaseOut(0.18).delay(riseDelay) : .strongEaseOut(0.25)
                            ObservedLeaf {
                                DeckStack(turn: pileTurn(words: words, i: i, width: width), swapping: swap.moving,
                                          width: width, lift: offset.height,
                                          hidden: hidden, reveal: reveal)
                            }
                                .frame(height: cardHeight(geo.size))
                                .modifier(PileAway(tracker: liftTracker))
                                .modifier(DeckPileRides(opening: opening))
                            ObservedLeaf { behindCard(words: words, i: i, width: width) }
                                .frame(height: cardHeight(geo.size))
                            coveredCard(height: cardHeight(geo.size))
                            deleteRow(words[i], height: cardHeight(geo.size))
                                .zIndex(rowsLeaving ? 1 : 0)
                            topCard(words: words, i: i, size: geo.size, width: width)
                            ObservedLeaf { ForEach(flying) { card in
                                face(card.word, flipped: card.flipped)
                                    .background { if piled { CardCast() } }
                                    .modifier(CardTilt(on: study == nil))
                                    .frame(height: cardHeight(geo.size))
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                                    .offset(x: reduceMotion ? card.from : card.to)
                                    .transition(.asymmetric(insertion: reduceMotion ? .fadeInPlace
                                                                : .thrown(from: card.from - card.to),
                                                            removal: .identity))
                            } }
                            vanishingCard(height: cardHeight(geo.size))
                            let travel = cardArea.maxY + 120
                            ZStack {
                                ObservedLeaf {
                                    let iconX = bursts.isEmpty ? 0 : marks.heartIconMidX - marks.rowWidth / 2
                                    ForEach(bursts, id: \.self) { _ in
                                        HeartBurst(iconX: iconX, travel: travel, lead: heartHold)
                                            .transition(.identity)
                                    }
                                }
                            }
                                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: hearts)
                                .frame(height: deleteHeight)
                                .frame(height: cardHeight(geo.size), alignment: .bottom)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                        .transition(deckSwap(0.05, other: OpacityTransition()))
                    }
                }
            }
            .modifier(PinchedCard(stack: stack, words: wordTouch.zoom))
            .environment(\.cardTitleHint, max(0, cardArea.width - 64))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { cardArea = $0 }
            .modifier(ObservedChange(value: { offset }) { _, new in
                if new.width != 0 { pile.clear() }
                if new != .zero { landWords() }
                if new != .zero, covered != nil { dropCovered() }
                if new != .zero, swap.landed(at: swapProbe.turn) {
                    var still = Transaction()
                    still.disablesAnimations = true
                    withTransaction(still) { swap.settle() }
                }
                trackUnderSide(new)
                if new == .zero && !deleteOpen && !rowsLeaving { deleteShown = false }
                if new == .zero && !askOpen { askHintGone = false }
            })

            bottomChrome(count: words.count, i: i)
                .modifier(DeckChromeLeaves(opening: opening, until: 0.45))
                .modifier(ObservedModifier { ChromeFade(away: chromeAway, lift: 0) })
                .modifier(StackFadeHost(zoom: stack))
                .allowsHitTesting(!askOpen && !deleteOpen)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .modifier(StackDeckGate(zoom: stack))
        .background {
            Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                .onTapGesture { tapQuiz() }
                .allowsHitTesting(study?.mode == .quiz && quizPicked != nil)
                .accessibilityHidden(true)
        }
        .modifier(ObservedModifier { pinchGate(words) })
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { safeTop = $0 }
    }

    private func topCard(words: [Word], i: Int, size: CGSize, width: CGFloat) -> some View {
        SwipeCard(drag: drag, allowed: allowed(words: words, i: i),
                  handOff: [.left, .right],
                  park: [.up: askParkDistance],
                  armHaptic: [.down],
                  quietPark: [.up],
                  parkHeld: { askCrossed },
                  onArmChange: { armChanged($0, word: words[i]) },
                  parked: askOpen || deleteOpen,
                  onUnpark: unpark,
                  onTap: { tapCard(words[i]) },
                  onLongPress: longPress,
                  onHandOff: { dir, v in flip(dir, velocity: v, words: words, i: i, width: width) },
                  probe: cardProbe,
                  suspended: pinchTest,
                  downArm: study == nil ? CardSlide.armAt : 110,
                  liftAt: slides ? CardSlide.liftAt : nil,
                  onLift: slides ? { liftChanged($0, word: words[i]) } : nil,
                  onTouch: slides ? { handOverLift() } : nil) { dir in
            handle(dir, words: words, i: i)
        } content: {
            face(words[i], flipped: flipped)
            .modifier(AskCardShade())
            .matchedTransitionSource(id: words[i].token, in: cardZoom) {
                $0.background(study == nil ? Theme.card : .clear).clipShape(Theme.cardShape)
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [box = cardFrame] in
                box.rect = $0
            }
            .background { ObservedLeaf { if piled { CardCast(lift: offset.height) } } }
            .modifier(CardTilt(on: study == nil && !askOpen && !deleteOpen))
            .modifier(LiftObscured(tracker: liftTracker, pulled: offset.height > 4))
        }
        .accessibilityHint(askOpen ? "Closes Ask AI" : deleteOpen ? "Hides delete"
                           : study != nil ? "Turns the card over"
                           : LessonCards.contains(words[i]) ? "" : "Shows all definitions")
        .accessibilityActions {
            if LessonCards.contains(words[i]) {
                if i < words.count - 1 { Button("Next gesture") { jump(to: i + 1) } }
                Button("Favorite or delete") { openDelete() }
            } else if study == nil {
                Button("Delete") { openDelete() }
            }
        }
        .accessibilityAction(named: "Collections") { if canStackPinch(words) { zoomOutToStack() } }
        .frame(height: cardHeight(size))
        .opacity(dustHidden == words[i].persistentModelID || searchCardOut ? 0 : 1)
        .modifier(DeckCardLent(opening: opening))
        .modifier(LiftHidden(tracker: liftTracker, word: words[i].persistentModelID, reduce: reduceMotion))
        .id(cardID(words[i]))
        .transition(.asymmetric(insertion: arrivalTransition(width: width), removal: .identity))
        .modifier(CardSwapStage(swap, width: width, peeks: pileLayers(words) > 0,
                                drag: { [drag] in drag.offset }, probe: swapProbe) {
            swapFace($0, height: cardHeight(size))
        })
    }

    private var wordFanHost: WordFanHost {
        WordFanHost(touch: wordTouch, scope: scope, stack: stack,
                    pinch: StackPinch(enabled: true, began: { _ in wordPinchBegan() }, changed: pinchChanged, ended: pinchEnded),
                    close: closeWordFan, pick: pickWord, refresh: refreshWordFan, deleted: wordFanDeleted, passed: wordsLeftBehind)
    }

    private var pinchTest: () -> Bool {
        { [stack, zoom = wordTouch.zoom] in stack.pinching || zoom.pinching }
    }

    private func landWords() {
        if wordTouch.zoom.leaving { wordTouch.zoom.finish() }
    }

    private func pinchGate(_ words: [Word]) -> StackPinchGate {
        StackPinchGate(pinch: StackPinch(enabled: wordTouch.zoom.pinching || canStackPinch(words), began: { _ in stackPinchBegan() },
                                         changed: pinchChanged, ended: pinchEnded))
    }

    private var menuSheet: some View {
        MenuView(notify: { toaster.show($0) })
    }

    private func pageLayers(words: [Word], i: Int) -> some View {
        ZStack {
            ghostLayer
            stackLayer(words: words, i: i)
        }
    }

    private func stackLayer(words: [Word], i: Int) -> some View {
        let own = study == nil ? words : deckWords
        let at = min(study?.returnIndex ?? i, max(own.count - 1, 0))
        return StackPage(zoom: stack, current: StackLead(scope), allWords: allWords, leaving: deleting, deck: own, index: at,
                  cardWidth: cardArea.width,
                  layers: stackHidden ? 0 : pileLayers(words), guide: guideShelved,
                  open: zoomIntoDeck,
                  study: openStudyLift(on:),
                  close: {
                      if stack.settledOnStack || stack.settlingToStack && wordTouch.fan == nil { zoomIntoDeck(StackLead(scope)) }
                  },
                  deleted: collectionsDeleted,
                  described: { Task { await backfillDetails() } },
                  pinch: StackPinch(enabled: !stack.editing, began: { _ in stackPinchBegan() },
                                    changed: pinchChanged, ended: pinchEnded)) {
            if own.isEmpty { emptyFace } else { face(own[at], flipped: flipped, studying: false) }
        }
        .modifier(StackHaptics(zoom: stack, words: wordTouch.zoom))
    }

    private func scopeChanged(_ old: DeckScope?, _ new: DeckScope?) {
        index = 0
        shuffleBag.empty()
        if new == .lessons, old != .lessons {
            lessonHearts = []
            lessonsDone = []
        }
        if new == .lessons { guideShelved = true } else if !stack.shown { guideShelved = false }
        if stack.settledOnStack { zoomIntoDeck(StackLead(new)) }
    }

    private func canStackPinch(_ words: [Word]) -> Bool {
        study == nil && !askOpen && !deleteOpen && !search.shown && collectHeld == nil
            && flying.isEmpty && !swap.moving && detailWord == nil
            && !showCollections && collectWord == nil
            && searchPick == nil && pageGhost == nil && quizLoading == nil && vanishing == nil
            && wordTouch.fan?.shown != true && !stack.editing
    }

    private enum PinchHold { case none, stack, words, both }

    private func stackPinchBegan() {
        endUndo()
        closeStudyLift()
        listHold?.cancel()
        listPress = nil
        wordTouch.holding = false
        titleHolding = false
        if wordTouch.fan?.shown == false { dropWordFan() }
        pinchHold = .stack
        if !stack.active {
            let nudge = cardProbe.value
            if offset != .zero { withAnimation(.spring(duration: StackZoom.nudgeSpring, bounce: 0)) { offset = .zero } }
            let onStack = stack.settledOnStack
            if showWordCards(at: onStack ? 1 : 0, nudge: nudge), !onStack {
                pinchHold = .words
                return wordTouch.zoom.begin()
            }
            stack.prepare(lead: StackLead(scope), card: deckRestFrame, nudge: nudge, from: wordTouch.fan == nil ? .deck : .cards)
        }
        stack.begin()
    }

    private func wordPinchBegan() {
        guard let fan = wordTouch.fan, fan.shown, fan.picked == nil, !wordTouch.editing else { return pinchHold = .none }
        let zoom = wordTouch.zoom
        if stack.active {
            pinchHold = .stack
            return stack.begin()
        }
        zoom.take()
        pinchHold = zoom.progress > 0.98 && !zoom.leaving ? .both : .words
        zoom.begin()
    }

    private func pinchChanged(_ magnification: CGFloat) {
        switch pinchHold {
        case .none: break
        case .stack: stack.change(magnification)
        case .words: wordTouch.zoom.change(magnification)
        case .both:
            StillWrite.all { pinchBoth(magnification) }
        }
    }

    private func pinchBoth(_ magnification: CGFloat) {
        if magnification < 1 {
            if !stack.isPinching {
                stack.prepare(lead: StackLead(scope), card: deckRestFrame, from: wordTouch.zoom.cards ? .cards : .list)
                stack.begin()
            }
            stack.change(magnification)
        } else {
            stack.drop()
        }
        wordTouch.zoom.change(max(1, magnification))
    }

    private func pinchEnded() {
        pinchHold = .none
        if stack.isPinching {
            let end = stack.end()
            if end.target >= 1 { lessonDid(.collections) }
            stack.settle(to: end.target, velocity: end.velocity)
        }
        let fromDeck = wordTouch.zoom.pinchedFromDeck
        if let end = wordTouch.zoom.end() {
            if fromDeck, end.target >= 1 { lessonDid(.collections) }
            wordTouch.zoom.settle(to: end.target, velocity: end.velocity, then: end.target < 1 ? dropWordFan : {})
        }
    }

    private func wordsLeftBehind() {
        dropWordFan()
        stack.origin = .deck
    }

    private func keepPlace(_ old: DeckPlace, _ new: DeckPlace) {
        guard old.total != new.total else { return }
        if old.total == 0 { firstStart.wordsArrived(from: 0, to: new.total) }
        guard study == nil else { return }
        if old.total == 0, new.total == 1, scope == nil, let first = allWords.first, first.language.isForeign {
            setScopeQuietly(.language(first.language))
            return
        }
        let words = self.words
        var goal = old.shown
        if new.total == old.total + 1, search.shown, !searchParked, detailWord == nil,
           let fresh = allWords.first, words.contains(where: { $0 === fresh }) {
            freshCard = (fresh, old.shown)
            goal = fresh
        } else if new.total < old.total, let fresh = freshCard, fresh.word === old.shown {
            goal = fresh.from
            freshCard = nil
        }
        guard let goal, let i = words.firstIndex(where: { $0 === goal }), i != index else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { index = i }
    }

    private var emptiedLanguage: Bool {
        guard let homeLanguage else { return false }
        return !allWords.contains { $0.language == homeLanguage }
    }

    private func leaveEmptiedLanguage() {
        if wordTouch.fan != nil { closeWordFan() }
        scope = nil
    }

    private func openStack() {
        landWords()
        if canStackPinch(words) { return zoomOutToStack() }
        Task { @MainActor in
            for _ in 0..<Self.stackTapFrames {
                try? await Task.sleep(for: .milliseconds(16))
                if canStackPinch(words) { return zoomOutToStack() }
            }
        }
    }

    private static let stackTapFrames = 30

    private func collectionsDeleted(_ ids: Set<PersistentIdentifier>) {
        if case .collection(let c) = scope, ids.contains(c.persistentModelID) { setScopeQuietly(.all) }
    }

    private func zoomOutToStack() {
        endUndo()
        if wordTouch.fan?.shown == false { dropWordFan() }
        lessonDid(.collections)
        stack.prepare(lead: StackLead(scope), card: deckRestFrame)
        stack.settle(to: 1)
    }

    private func zoomIntoDeck(_ lead: StackLead) {
        stack.editing = false
        if wordTouch.fan?.shown == true {
            stack.finish()
            wordsLeftBehind()
        }
        if lead != stack.lead { stack.finish() }
        guard lead != StackLead(scope) else {
            stack.prepare(lead: lead, card: deckRestFrame)
            stack.settle(to: 0)
            return
        }
        stack.prepare(lead: lead, card: deckRestFrame)
        stack.active = true
        setScopeQuietly(lead)
        Task { @MainActor in stack.settle(to: 0) }
    }

    private func scopeOf(_ lead: StackLead) -> DeckScope? {
        switch lead {
        case .all: .all
        case .lessons: .lessons
        case .language(let language): .language(language)
        case .collection(let id): (context.model(for: id) as? WordCollection).map { .collection($0) }
        }
    }

    private func setScopeQuietly(_ lead: StackLead) {
        guard let next = scopeOf(lead) else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            scope = lead == .all ? nil : next
            index = 0
        }
    }

    private func cardHeight(_ size: CGSize) -> CGFloat {
        min(size.height, size.width * 1.4)
    }

    private var askParkDistance: CGFloat {
        let cardBottom = cardArea.minY + (cardArea.height + cardHeight(cardArea.size)) / 2
        return max(0, cardBottom - safeTop - askPeek)
    }

    private var askCommit: Double { SwipePark.commitProgress(stop: askParkDistance) }

    private var askRestBottom: CGFloat {
        cardArea.minY + (cardArea.height + cardHeight(cardArea.size)) / 2
    }

    private var askProgress: Double {
        if deleteShown { return 0 }
        guard askParkDistance > 0 else { return askOpen ? 1 : 0 }
        return Double(min(1, max(0, -offset.height / askParkDistance)))
    }

    private let chromeAwayDistance: CGFloat = 40

    private var chromeAway: Double {
        if let collectHeld { return collectHeld }
        if deleteShown { return 0 }
        if askOpen && askParkDistance <= 0 { return 1 }
        return Double(min(1, abs(offset.height) / chromeAwayDistance))
    }

    private var liftProgress: Double {
        if rowsLeaving { return rowsGone ? 0 : 1 }
        if deleteShown { return Double(min(1, max(0, -offset.height / deleteLift))) }
        return 0
    }

    private var deckRestFrame: CGRect {
        let height = cardHeight(cardArea.size)
        return CGRect(x: cardArea.minX, y: askRestBottom - height, width: cardArea.width, height: height)
    }

    private func askSource(_ word: Word) -> AskSource {
        AskSource(word: word, opening: askQuestion, warm: pageGhost != nil || pageAsks, onPull: pullAsk,
                  onPullEnd: releaseAsk, onClose: closeAsk, onAddKey: { showCollections = true },
                  lesson: LessonCards.contains(word), reused: true)
    }

    struct VanishingCard: Identifiable {
        let id = UUID()
        let title: String
        let definition: String?
        let y: CGFloat
    }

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

    private func liftedCardRect(lift: CGFloat) -> CGRect {
        let h = cardHeight(cardArea.size)
        return CGRect(x: cardArea.minX, y: cardArea.midY - h / 2 + lift, width: cardArea.width, height: h)
    }

    private func prepareDust() {
        guard !reduceMotion, study == nil else { return }
        DustEngine.shared.warmUp()
        let ws = words
        let i = min(index, max(ws.count - 1, 0))
        guard ws.indices.contains(i) else { return }
        let id = ws[i].persistentModelID
        Task {
            try? await Task.sleep(for: .seconds(0.35))
            while dust != nil, deleteOpen { try? await Task.sleep(for: .milliseconds(50)) }
            guard deleteOpen, !rowsDone else { return }
            DustEngine.shared.capture(word: id, rect: liftedCardRect(lift: offset.height),
                                      cornerRadius: 28)
        }
    }

    private func deleteRow(_ word: Word, height: CGFloat) -> some View {
        ZStack {
            if deleteShown {
                deleteButton(word)
                    .transition(.rowReveal(reduce: reduceMotion))
            }
        }
        .frame(height: height, alignment: .bottom)
    }

    private func deleteButton(_ word: Word) -> some View {
        let favorite = isFavorite(word)
        let id = word.persistentModelID
        let (title, symbol) = heartHeld == id ? ("Favorited", "heart.fill")
            : favorite || unfavorited == id ? ("Unfavorite", "heart.slash")
            : ("Favorite", "heart")
        return HStack(spacing: rowGap) {
            actionRow(title, systemImage: symbol,
                      ink: .ink, fill: Color.ink.opacity(0.16)) { toggleFavorite(word) }
                .accessibilityLabel(favorite ? "Remove \(word.text) from Favorites" : "Add \(word.text) to Favorites")
            HoldToDelete(height: deleteHeight) { delete(word, keep: LessonCards.contains(word)) }
                .modifier(ObservedModifier { rowReveal(row: 0) })
                .accessibilityLabel("Delete \(word.text)")
        }
        .coordinateSpace(.named(Self.rowSpace))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { [marks] in marks.rowWidth = $0 }
        .opacity(rowsGone ? 0 : 1)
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
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.rowSpace)).midX } action: { [marks] x in
                        marks.heartIconMidX = x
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
        .modifier(ObservedModifier { rowReveal(row: 0) })
    }

    private func rowReveal(row: Int) -> RowReveal {
        if rowsLeaving { return RowReveal(p: 1, reduce: reduceMotion) }
        let start = CGFloat(row) * (deleteHeight + liftGap)
        return RowReveal(p: min(1, max(0, (-offset.height - start) / (deleteHeight + liftGap))), reduce: reduceMotion)
    }

    private func isFavorite(_ word: Word) -> Bool {
        LessonCards.contains(word) ? lessonHearts.contains(word.text) : word.collections.contains { $0.isFavorites }
    }

    private func favoritesCollection() -> WordCollection? {
        WordCollection.ensureDefaults(in: context)
        return favorites.first ?? (try? context.fetch(FetchDescriptor<WordCollection>(
            predicate: #Predicate { $0.isFavorites })))?.first
    }

    private func toggleFavorite(_ word: Word) {
        let lesson = LessonCards.contains(word)
        let fav = lesson ? nil : favoritesCollection()
        guard lesson || fav != nil else { return }
        let adding = !isFavorite(word)
        withAnimation(.strongEaseOut(0.2)) {
            if adding {
                if let fav { word.collections.append(fav) } else { lessonHearts.insert(word.text) }
                hearts += 1
                let id = UUID()
                bursts.append(id)
                let wordID = word.persistentModelID
                heartHeld = wordID
                Task {
                    try? await Task.sleep(for: .seconds(HeartBurst.length(lead: heartHold)))
                    if heartHeld == wordID {
                        heartArriving = wordID
                        withAnimation(.smooth(duration: 0.5)) { heartHeld = nil }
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
                if lesson { lessonHearts.remove(word.text) } else { word.collections.removeAll { $0.isFavorites } }
            }
        }
        if !lesson { try? context.save() }
        guard adding else { closeDelete(); return }
        rowsDone = true
        Task {
            try? await Task.sleep(for: .seconds(heartHold))
            rowsDone = false
            closeDelete(gentle: true)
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
        if LessonCards.contains(word), !askOpen, !deleteOpen { return }
        if askOpen { closeAsk() } else if deleteOpen { closeDelete() }
        else if study != nil {
            withAnimation(.spring(duration: 0.3, bounce: 0)) { flipped.toggle() }
        }
        else { openDetail(word) }
    }

    private func unpark() {
        if deleteOpen { deleteOpen = false; return }
        endAsk()
        dismissKeyboard()
    }

    private func openDelete() {
        guard !askOpen, !deleteOpen else { return }
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            underSide = nil
            unfavorited = nil
            rowsLeaving = false
            rowsGone = false
            deleteShown = true
            deleteOpen = true
            offset = CGSize(width: 0, height: -deleteLift)
        }
        if let word = currentWord, LessonCards.contains(word) { lessonDid(.hold) }
        prepareDust()
    }

    private func closeDelete() { closeDelete(gentle: false) }

    private func closeDelete(gentle: Bool) {
        guard deleteOpen else { return }
        withAnimation(.spring(duration: gentle ? 0.45 : 0.3, bounce: 0)) {
            deleteOpen = false
            offset = .zero
        }
    }

    private func delete(_ word: Word, keep: Bool = false) {
        let start = CACurrentMediaTime()
        stackHeld = true
        let rect = liftedCardRect(lift: offset.height)
        let center = CGPoint(x: (rect.width - rowGap) / 2 + rowGap + (rect.width - rowGap) / 4,
                             y: rect.height - deleteHeight / 2 - offset.height)
        let burst = reduceMotion ? nil
            : DustEngine.shared.burst(word: word.persistentModelID, rect: rect, center: center, start: start)
        guard let burst else { fadeDelete(word, keep: keep); return }
        pendingDelete = PendingDelete(word: word, keep: keep, burst: burst, start: start)
        if !DustLayerView.play(burst) {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { dust = burst }
        }
        Task {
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
        let start: CFTimeInterval
    }

    private func dustStarted() {
        guard let p = pendingDelete else { return }
        pendingDelete = nil
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            deleteOpen = false
            dust = p.burst
            dustHidden = p.word.persistentModelID
            rowsLeaving = true
        }
        withAnimation(.strongEaseOut(0.22)) {
            rowsGone = true
            if !p.keep { offerUndo(p.word) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            withTransaction(still) {
                offset = .zero
                arrival = .rise
                riseDelay = max(0.02, 0.2 - (CACurrentMediaTime() - p.start))
            }
            withAnimation(.strongEaseOut(0.22), completionCriteria: .logicallyComplete) {
                if !p.keep { deleting.insert(p.word.persistentModelID) }
                else if LessonCards.contains(p.word) { lessonReturns += 1; dustHidden = nil }
                stackHeld = false
            } completion: {
                withTransaction(still) {
                    if !deleteOpen { deleteShown = false }
                    rowsLeaving = false
                    rowsGone = false
                    riseDelay = 0
                    dustHidden = nil
                }
                commitDeletes()
            }
        }
    }

    private func fadeDelete(_ word: Word, keep: Bool) {
        let copy = VanishingCard(title: word.title, definition: word.primaryDefinition, y: offset.height)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            deleteOpen = false
            rowsLeaving = true
            offset = .zero
            arrival = .rise
            riseDelay = 0.06
        }
        withAnimation(.strongEaseOut(0.22), completionCriteria: .logicallyComplete) {
            vanishing = copy
            rowsGone = true
            if !keep {
                deleting.insert(word.persistentModelID)
                offerUndo(word)
            }
            else if LessonCards.contains(word) { lessonReturns += 1 }
            stackHeld = false
        } completion: {
            if vanishing?.id == copy.id { vanishing = nil }
            withTransaction(still) {
                if !deleteOpen { deleteShown = false }
                rowsLeaving = false
                rowsGone = false
                riseDelay = 0
            }
            commitDeletes()
        }
    }

    private func commitDeletes(now: Bool = false) {
        if now { undo.end() }
        let ids = undo.word.map { deleting.subtracting([$0]) } ?? deleting
        guard !ids.isEmpty, now || dust == nil else { return }
        if let held = panelHold, ids.contains(held.persistentModelID) { panelHold = nil }
        Word.delete(allWords.filter { ids.contains($0.persistentModelID) }, in: context)
        try? context.save()
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { deleting.subtract(ids) }
    }

    private func offerUndo(_ word: Word) {
        undo.offer(word.persistentModelID) { finishDeletes() }
        AccessibilityNotification.Announcement("Deleted \(word.title). Undo is available.").post()
    }

    private func endUndo() {
        guard undo.word != nil else { return }
        undo.end()
        finishDeletes()
    }

    private func finishDeletes() {
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            while !deckStill || stack.isPinching { try? await Task.sleep(for: .milliseconds(100)) }
            commitDeletes()
        }
    }

    private func takeBackDelete() -> Bool {
        guard study == nil, !askOpen, !deleteOpen, let id = undo.word, deleting.contains(id) else { return false }
        let deck = words
        let under = deck.isEmpty ? nil : CoveredCard(word: deck[min(index, deck.count - 1)])
        let left = deleting.subtracting([id])
        let home = scopedWords.words(in: scope ?? .all, from: allWords, reuse: false)
            .filter { !left.contains($0.persistentModelID) }
            .firstIndex { $0.persistentModelID == id }
        let flown = dust?.id
        _ = undo.take()
        DustLayerView.fadeAway()
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            underSide = nil
            flipped = false
            pile.clear()
            if swap.moving { swap.settle() }
            dustHidden = nil
            riseDelay = 0
            arrival = .back
        }
        withAnimation(.strongEaseOut(0.2), completionCriteria: .logicallyComplete) {
            deleting = left
            if let home { index = home }
            covered = under
        } completion: {
            withTransaction(still) {
                if covered?.id == under?.id { covered = nil }
                if dust?.id == flown { dust = nil }
            }
        }
        return true
    }

    private func dropCovered() {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { covered = nil }
    }

    @ViewBuilder
    private func coveredCard(height: CGFloat) -> some View {
        if let covered {
            CardFace(word: covered.word).equatable()
                .environment(\.cardFacePart, .blank)
                .modifier(CardTilt(on: true))
                .frame(height: height)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .id(covered.id)
                .transition(.identity)
        }
    }

    private func openDetail(_ word: Word) {
        guard !LessonCards.contains(word), detailWord == nil else { return }
        toaster.clearUndo()
        endUndo()
        underSide = nil
        guard detailSource == nil else {
            detailWord = word
            return
        }
        let card = deckRestFrame
        let key = keyTarget
        let window = KeyWindow.metrics
        let style = WordPageStyle.now
        opening.prepare(from: PageOpening.Origin(
            card: card,
            leadKey: key == .zero ? .zero : CGPoint(x: window.size.width - key.midX, y: key.midY),
            trailKey: key == .zero ? .zero : CGPoint(x: key.midX, y: key.midY),
            listKey: study == nil ? CGPoint(x: marks.listKey.midX, y: marks.listKey.midY) : .zero,
            studyKey: study == nil ? CGPoint(x: marks.study.midX, y: marks.study.midY) : .zero,
            leadsBack: scope != nil,
            titleSize: CardTitle.oneLineSize(for: word.title, width: card.width - 64)
        ), calm: reduceMotion || style == .row || card.isEmpty, style: style)
        #if DEBUG
        HitchMonitor.shared.trace(1.0)
        #endif
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { detailWord = word }
    }

    private func showsOnDeck(_ word: Word) -> Bool {
        let shown = words
        return shown.indices.contains(index) && shown[index] == word
    }

    private func primeAsk(about word: Word, asking question: String?) {
        if showsOnDeck(word) {
            askWord = nil
            panelHold = word
        } else {
            askWord = word
        }
        askQuestion = question
    }

    private func pageLanded(then ask: (word: Word, question: String?)? = nil) {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        window?.rootViewController?.presentedViewController?.dismiss(animated: false)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            detailWord = nil
            pageAsks = false
        }
        if let ask { openAsk(about: ask.word, asking: ask.question) }
    }

    private var aiPick: Binding<SearchPick?> {
        Binding(get: { searchPick?.note != nil ? searchPick : nil },
                set: { searchPick = $0 })
    }

    private func openSavedFromSearch(_ token: String) {
        guard let word = allWords.first(where: { $0.token == token }) else {
            searchPick = SearchPick(text: WordKey.title(ofToken: token))
            return
        }
        dismissKeyboard()
        detailSource = "search:" + word.token
        openDetail(word)
    }

    private func closeDetail(_ word: Word) {
        if detailSource != nil {
            detailWord = nil
        } else if showsOnDeck(word) {
            #if DEBUG
            HitchMonitor.shared.trace(1.0)
            #endif
            opening.close { pageLanded() }
        } else {
            closePageIntoCard(about: word, asking: nil, ask: false)
        }
    }

    private func askFromDetail(about word: Word, asking question: String?) {
        if detailSource != nil {
            searchClosesInstantly = true
            search.shown = false
        } else if word === detailWord, showsOnDeck(word) {
            primeAsk(about: word, asking: question)
            pageAsks = true
            opening.close(early: true) { pageLanded(then: (word, question)) }
            return
        }
        closePageIntoCard(about: word, asking: question)
    }

    private func openSearch() {
        endUndo()
        if searchClosesInstantly { searchClosesInstantly = false }
        search.shown = true
    }

    private func closeSearch() {
        dismissKeyboard()
        search.shown = false
    }

    private func openAsk(about word: Word, asking question: String?) {
        guard !askOpen, !deleteOpen else { return }
        toaster.clearUndo()
        underSide = nil
        askWord = word
        askQuestion = question
        askOpen = true
        withAnimation(.spring(duration: 0.45, bounce: 0)) { offset = CGSize(width: 0, height: -askParkDistance) }
    }

    private func closePageIntoCard(about word: Word, asking question: String?, ask: Bool = true) {
        guard let window = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              let snapshot = window.snapshotView(afterScreenUpdates: false) else {
            if ask { detailAsk = (word, question) }
            detailWord = nil
            return
        }
        let target = cardFrame.rect.isEmpty ? liftedCardRect(lift: 0) : cardFrame.rect
        let ghost = PageGhost(view: snapshot, word: word, screen: window.bounds.size,
                              cropTop: window.safeAreaInsets.top + 44, card: target)
        pageGhost = ghost
        #if DEBUG
        HitchMonitor.shared.trace(1.0)
        #endif
        if ask { primeAsk(about: word, asking: question) }
        opening.reset()
        window.rootViewController?.presentedViewController?.dismiss(animated: false)
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { detailWord = nil }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            guard pageGhost?.id == ghost.id else { return }
            if reduceMotion {
                withAnimation(.strongEaseOut(0.2)) { pageGhost?.textGone = true; pageGhost?.gone = true }
            } else {
                withAnimation(.spring(duration: 0.4, bounce: 0)) { pageGhost?.landed = true }
                withAnimation(.strongEaseOut(0.12)) { pageGhost?.textGone = true }
                withAnimation(.strongEaseOut(0.3).delay(0.1)) { pageGhost?.faceIn = true }
                withAnimation(.strongEaseOut(0.12).delay(ask ? 0.36 : 0.6)) { pageGhost?.gone = true }
            }
            guard ask else {
                try? await Task.sleep(for: .seconds(reduceMotion ? 0.25 : 0.8))
                if pageGhost?.id == ghost.id { pageGhost = nil }
                detailLanding = false
                return
            }
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.12 : 0.28))
            openAsk(about: word, asking: question)
            try? await Task.sleep(for: .seconds(0.55))
            if pageGhost?.id == ghost.id { pageGhost = nil }
            detailLanding = false
        }
    }

    @ViewBuilder
    private var ghostLayer: some View {
        if let g = pageGhost {
            PageGhostView(ghost: g, p: g.landed ? 1 : 0)
                .modifier(ObservedModifier { _OffsetEffect(offset: CGSize(width: 0, height: offset.height)) })
                .compositingGroup()
                .opacity(g.gone ? 0 : 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func crossAsk(_ line: AskLine) {
        switch line {
        case .near: break
        case .past:
            guard !askOpen, !askCrossed else { return }
            askCrossed = true
            askCrossTaps += 1
            if !reduceMotion { askDrift.turn(at: .now) }
        case .short:
            if askDrift.phase == .turning { askDrift.goHome(at: .now) }
            if askCrossed { askCrossed = false }
        }
    }

    private func endAsk() {
        askCrossed = false
        askOpen = false
    }

    private func closeAsk() {
        dismissKeyboard()
        endAsk()
        withAnimation(.spring(duration: 0.45, bounce: 0)) { offset = .zero }
    }

    private func pullAsk(_ dy: CGFloat) {
        if askPullBase == nil { askPullBase = cardProbe.value.height }
        let base = askPullBase ?? -askParkDistance
        let y = dy >= 0 ? min(0, base + dy) : base - rubberBand(-dy, limit: 60)
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { offset = CGSize(width: 0, height: y) }
    }

    private func releaseAsk(_ dy: CGFloat, _ vy: CGFloat) {
        askPullBase = nil
        let home = vy > 700 || (dy > 110 && vy > -300)
        let target: CGFloat = home ? 0 : -askParkDistance
        if home {
            askPullCloses += 1
            dismissKeyboard()
            endAsk()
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

    private let bookmarkSize: CGFloat = 60

    private func gestureHints(in size: CGSize) -> some View {
        ZStack {
            ObservedLeaf { collectHint(in: size) }
            askHint
        }
    }

    private func collectHint(in size: CGSize) -> some View {
        let lift = liftTracker.lift
        let pull = lift.map { $0.deck(finger: liftTracker.finger).y - $0.home.y } ?? collectHold?.pull ?? offset.height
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

    private var askHint: some View {
        let q = min(1, max(0, askProgress / max(askCommit, 0.01)))
        let armed = askCrossed && !askOpen
        return TurningSpark(drift: askDrift, grey: 1 - q, shown: q > 0 && !askHintGone)
        .animation(armed ? .spring(duration: 0.5, bounce: 0.2) : .spring(duration: 0.3, bounce: 0)) {
            $0.modifier(SparkScale(scale: armed && !reduceMotion ? 1 : AskSpark.rest / AskSpark.full, trace: askSpark))
        }
        .scaleEffect(reduceMotion ? 1 : 0.5 + 0.5 * q)
        .frame(width: bookmarkSize, height: bookmarkSize)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [box = askHintBox] in
            box.rect = $0
        }
        .blur(radius: 4 * (1 - q) + (askHintGone ? 2 : 0))
        .opacity(askHintGone ? 0 : q)
        .transaction(value: askFlight) { $0.animation = nil }
        .offset(y: reduceMotion ? 0 : -18 * (1 - q))
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func askOpenChanged(_ open: Bool) {
        askPullBase = nil
        if open, let word = askWord ?? currentWord, LessonCards.contains(word) { lessonDid(.ask) }
        if !open { askQuestion = nil }
        if open {
            endUndo()
            let flies = !reduceMotion && askHintBox.rect != .zero && askProgress >= askCommit * 0.9
            if flies { flyHome() } else { withAnimation(.strongEaseOut(0.2)) { askHintGone = true } }
        } else if askFlight {
            askFlightTask?.cancel()
            withAnimation(.strongEaseOut(0.12)) { askFlightFade = true }
            askFlightTask = Task { @MainActor in
                guard (try? await Task.sleep(for: .seconds(0.12))) != nil else { return }
                endFlight()
            }
        }
    }

    private func endFlight() {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            askFlight = false
            askFlying = false
            askFlightFade = false
        }
    }

    private func flyHome() {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            askHintGone = true
            askFlight = true
            askFlying = false
            askFlightFade = false
            let pose = askDrift.pose(at: .now)
            askFrom = SparkPose(centre: CGPoint(x: askHintBox.rect.midX, y: askHintBox.rect.midY),
                                size: askSpark.scale * AskSpark.full, turn: pose.turn, speed: pose.speed)
            askDrift = SparkDrift()
        }
        askFlightTask?.cancel()
        askFlightTask = Task { @MainActor in
            guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { return }
            withAnimation(.linear(duration: SparkFlight.duration)) { askFlying = true }
            guard (try? await Task.sleep(for: .seconds(SparkFlight.duration))) != nil else { return }
            askLandTick += 1
            guard (try? await Task.sleep(for: .seconds(0.05))) != nil else { return }
            endFlight()
        }
    }

    @ViewBuilder
    private var askFlightLayer: some View {
        if askFlight {
            let g = IslandGeometry.current
            SparkFlight(progress: askFlying ? 1 : 0, from: askFrom, to: CGPoint(x: g.rest.midX, y: g.rest.midY))
                .opacity(askFlightFade ? 0 : 1)
                .transition(.identity)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var slides: Bool { CardSlide.enabled && study == nil }

    private var liftLayer: some View {
        LiftLayer(tracker: liftTracker) { word in
            face(word, flipped: flipped)
                .modifier(AskCardShade())
                .pageObscured(true)
        }
    }

    private func liftChanged(_ event: CardLift, word: Word) {
        let lift = liftTracker
        let follow = collect.follow
        var still = Transaction()
        still.disablesAnimations = true
        switch event {
        case .began(let finger, let start):
            let rest = deckRestFrame
            let drawn = cardFrame.rect.isEmpty ? rest.offsetBy(dx: 0, dy: offset.height) : cardFrame.rect
            let home = CGPoint(x: drawn.midX, y: drawn.midY - offset.height)
            withTransaction(still) {
                lift.finger = finger
                lift.lift = CardLiftState(word: word, grab: CGSize(width: start.x - home.x, height: start.y - home.y),
                                          size: rest.size, home: home, start: start,
                                          from: CardSlide.chargedScale,
                                          span: CardSlide.span(start: start.y, screen: follow.screen))
                lift.hidden = word.persistentModelID
                lift.pileAway = true
                lift.c = 0
                lift.f = 0
                lift.fx = 0
                lift.fy = 0
                lift.h = 0
                lift.s = 0
                lift.ticked = nil
                lift.rowsSince = nil
                lift.broken = true
                lift.up = false
                lift.rise = 0
                lift.rolledAt = 0
                lift.flick = Flick()
                lift.flick.add(finger, at: CACurrentMediaTime())
                collectDrop.hover = nil
                collectDrop.taken = nil
                collectHold = nil
            }
            withAnimation(reduceMotion ? CardSlide.reduced : .strongEaseOut(0.18)) { collectGone = true }
            follow.begin()
            lift.ticks += 1
            lift.catchUntil = CACurrentMediaTime() + 0.35
            withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.peek) { follow.peek = 1 }
            collectHeld = chromeAway
            if collectWord == nil { collectWord = word }
            lift.startAiming { [lift, drop = collectDrop, reduce = reduceMotion] now in
                lift.aim(at: now, drop: drop, follow: follow, reduce: reduce)
                return lift.lift?.goal == nil && lift.lift != nil
            }
        case .moved(let finger):
            guard let state = lift.lift, state.goal == nil else { return }
            let now = CACurrentMediaTime()
            lift.finger = finger
            lift.flick.add(finger, at: now)
            if lift.up {
                if collectDrop.holds(finger) {
                    lift.aim(at: now, drop: collectDrop, follow: follow, reduce: reduceMotion)
                    touchPanel(state)
                    return
                }
                lift.up = false
                lift.catchUntil = now + 0.35
                withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.peek) { lift.s = 0 }
            }
            let dy = finger.y - state.start.y
            let pileAway = CardSlide.pull(dy, limit: state.size.height * 0.6) > DeckStack.fadeDistance
            if lift.pileAway != pileAway { withTransaction(still) { lift.pileAway = pileAway } }
            if lift.broken, dy < CardSlide.dropAt {
                lift.broken = false
                withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.catchUp) { lift.c = 0 }
                withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.peek) { follow.peek = 0 }
            } else if !lift.broken, dy > CardSlide.liftAt {
                lift.broken = true
                lift.ticks += 1
                lift.catchUntil = CACurrentMediaTime() + 0.35
                withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.catchUp) { lift.c = 1 }
                withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.peek) { follow.peek = 1 }
            }
            var rise = lift.broken ? max(0, (dy - CardSlide.liftAt) / state.span) : 0
            if lift.broken, reduceMotion || rise >= 1, collectDrop.holds(finger), finger.y > collectDrop.viewport.minY {
                lift.up = true
                rise = CardSlide.heldUp
                withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.peek) {
                    follow.rise = rise
                    lift.s = 1
                }
            } else if now < lift.catchUntil, !reduceMotion {
                withAnimation(CardSlide.peek) { follow.rise = rise }
            } else {
                withTransaction(still) { follow.rise = rise }
            }
            lift.rise = rise
            lift.aim(at: now, drop: collectDrop, follow: follow, reduce: reduceMotion)
            touchPanel(state)
        case .ended(let finger, let velocity):
            guard let state = lift.lift, state.goal == nil else { return }
            lift.finger = finger
            settleLift(state, at: finger, velocity: velocity, flick: lift.flick.speed(at: CACurrentMediaTime()))
        case .cancelled:
            guard let state = lift.lift, state.goal == nil else { return }
            collectDrop.hover = nil
            settleLift(state, at: lift.finger, velocity: .zero, flick: .zero)
        }
        #if DEBUG
        if CardSlide.log, case .moved = event {} else if CardSlide.log {
            print("[slide] \(event) finger=\(lift.finger) hover=\(String(describing: collectDrop.hover)) rows=\(collectDrop.frames.count) viewport=\(collectDrop.viewport)")
        }
        #endif
    }

    private func armChanged(_ on: Bool, word: Word) {
        collectArmed = on
        guard slides else { return }
        let follow = collect.follow
        if on {
            guard collectWord == nil else { return }
            follow.begin()
            collectWord = word
        } else if follow.on, !follow.opening, liftTracker.lift == nil {
            collectWord = nil
        }
    }

    private func settleLift(_ state: CardLiftState, at finger: CGPoint, velocity: CGSize, flick: CGSize) {
        let dy = finger.y - state.start.y
        liftTracker.stopAiming()
        withAnimation(.strongEaseOut(0.18)) { collectGone = true }
        if let row = collectDrop.hover, !Flick.throwsBack(flick) {
            takeLift(into: row)
        } else if !LessonCards.contains(state.word) || dy <= CardSlide.armAt || Flick.throwsBack(flick) {
            let k = liftTracker.c + (1 - liftTracker.c) * CardSlide.pullSlope(dy, limit: state.size.height * 0.6)
            returnLift(velocity: CGSize(width: velocity.width * liftTracker.c, height: velocity.height * k))
        } else {
            let riseSpeed = liftTracker.broken && !reduceMotion ? velocity.height / state.span : 0
            collect.follow.open(riseSpeed: riseSpeed)
            lessonDid(.collect)
            dissolveLift()
        }
    }

    private func takeLift(into row: PersistentIdentifier) {
        let tracker = liftTracker
        let drop = collectDrop
        guard let lift = tracker.lift else { return }
        let id = lift.id
        let collection = context.model(for: row) as? WordCollection
        let already = lift.word.collections.contains { $0.persistentModelID == row }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            tracker.lift?.goal = LiftGoal(point: .zero, scale: 1, dissolves: true)
        }
        withAnimation(reduceMotion ? nil : CardSlide.take) {
            drop.give = reduceMotion ? CardSlide.rowHeld : CardSlide.rowTaken
            drop.taken = row
            drop.hover = nil
        }
        if let collection, !already { lift.word.collections.append(collection) }
        tracker.lands += 1
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .strongEaseOut(0.12)) { tracker.f = 1 }
        #if DEBUG
        if CardSlide.log { print("[slide] landed collection=\(collection?.name ?? "nil") already=\(already)") }
        #endif
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CardSlide.givesBack))
            guard tracker.lift?.id == id else { return }
            withAnimation(reduceMotion ? nil : CardSlide.giveBack) { drop.give = 1 }
            try? await Task.sleep(for: .seconds(CardSlide.leaves - CardSlide.givesBack))
            guard tracker.lift?.id == id else { return }
            withAnimation(.drawerClose, completionCriteria: .removed) {
                tracker.comeBack(pileAfter: CardSlide.pileAfter)
                collectGone = false
                collectHeld = nil
                collectWord = nil
            } completion: {
                if tracker.lift == nil { drop.taken = nil }
            }
            if let collection { toaster.show(.pill(already ? "Already in" : "Added to", collection.name)) }
        }
    }

    private func dissolveLift() {
        let tracker = liftTracker
        guard let lift = tracker.lift else { return }
        let id = lift.id
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            tracker.lift?.goal = LiftGoal(point: .zero, scale: 1, dissolves: true)
            collectDrop.hover = nil
        }
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .strongEaseOut(0.12)) { tracker.f = 1 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            guard tracker.lift?.id == id else { return }
            withAnimation(.strongEaseOut(0.25)) {
                tracker.comeBack(pileAfter: CardSlide.pileAfter)
                collectGone = false
            }
        }
    }

    private func returnLift(velocity: CGSize) {
        let tracker = liftTracker
        guard let lift = tracker.lift else { return }
        let id = lift.id
        let goal = LiftGoal(point: lift.home, scale: 1, dissolves: false)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            tracker.lift?.goal = goal
            collectDrop.hover = nil
        }
        let from = tracker.center
        let release = LiftRelease(velocity: velocity, from: from, to: goal.point)
        withAnimation(.drawerClose) {
            tracker.showPile(after: reduceMotion ? 0 : CardSlide.pileHome)
            collectWord = nil
            collectHeld = nil
        }
        let settle = LiftSettle(springs: 3) {
            guard tracker.lift?.id == id else { return }
            withTransaction(still) {
                tracker.lift = nil
                tracker.hidden = nil
                collectGone = false
            }
        }
        for (key, v) in [(\LiftTracker.fx, release.x), (\LiftTracker.fy, release.y), (\LiftTracker.f, release.scale)] {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2)
                          : .interpolatingSpring(duration: 0.4, bounce: 0, initialVelocity: v),
                          completionCriteria: .removed) {
                tracker[keyPath: key] = 1
            } completion: {
                settle.done()
            }
        }
    }

    private func handOverLift() {
        let tracker = liftTracker
        guard let goal = tracker.lift?.goal, !goal.dissolves else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            tracker.lift = nil
            tracker.hidden = nil
            tracker.pileAway = false
            collectGone = false
        }
    }

    private func touchPanel(_ state: CardLiftState) {
        let lift = liftTracker
        let follow = collect.follow
        let bottom = state.heldBottom(finger: lift.finger)
        let edge = follow.panelTop()
        let now = lift.broken && follow.forming && (follow.touched ? bottom > edge - CardSlide.touchSlop : bottom > edge)
        guard now != follow.touched else { return }
        follow.touch(now, lean: reduceMotion ? 0 : CardSlide.lean)
        if now { lift.touches += 1 }
    }

    private func collectPull(_ size: CGSize) -> CGFloat {
        let limit = cardHeight(size) * 0.6
        guard limit > 0 else { return 50 }
        return (1 - 1 / (CardSlide.armAt * 0.55 / limit + 1)) * limit
    }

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

    struct FlyingCard: Identifiable {
        let id = UUID()
        let word: Word
        let from: CGFloat
        let to: CGFloat
        var flipped = false
    }

    private enum CardArrival: Equatable {
        case rise
        case still
        case back
        case turn(from: CGFloat, peeks: Bool)
    }

    private func arrivalTransition(width: CGFloat) -> AnyTransition {
        if arrival == .still { return .identity }
        if arrival == .back { return .cameBack(reduce: reduceMotion) }
        guard case let .turn(from, peeks) = arrival else { return .rise(delay: riseDelay, reduce: reduceMotion) }
        return .modifier(active: PileSlot(progress: from, width: width, peeks: peeks, flat: reduceMotion, tilts: piled),
                         identity: PileSlot(progress: 1, width: width, peeks: peeks, flat: reduceMotion, tilts: piled))
    }

    private func travel(_ width: CGFloat) -> CGFloat { width + 32 }

    private func swapFace(_ word: Word, height: CGFloat) -> some View {
        CardFace(word: word).equatable().background { CardCast() }.modifier(CardTilt(on: true)).frame(height: height)
    }

    private func pileLayers(_ words: [Word]) -> Int {
        study == nil ? max(0, min(2, words.count - 1)) : 0
    }

    private var piled: Bool { study == nil }

    private var loops: Bool { study == nil && scope?.isLessons != true }

    private func neighbor(_ side: SwipeDirection, of i: Int, in words: [Word]) -> Int? {
        let next = side == .left ? i + 1 : i - 1
        if words.indices.contains(next) { return next }
        return loops && words.count > 1 ? (next + words.count) % words.count : nil
    }

    private var turnSide: SwipeDirection? {
        offset.width == 0 ? underSide : offset.width < 0 ? .left : .right
    }

    private func turnProgress(_ side: SwipeDirection, width: CGFloat) -> CGFloat {
        (side == .left ? -offset.width : offset.width) / travel(width)
    }

    private func pileTurn(words: [Word], i: Int, width: CGFloat) -> PileTurn {
        let rest = pileLayers(words)
        guard !reduceMotion else { return .rest(rest) }
        if study == nil, let turn = pile.turn { return turn }
        guard let side = turnSide else { return .rest(rest) }
        guard neighbor(side, of: i, in: words) != nil else { return .rest(rest) }
        return PileTurn(layers: rest, progress: turnProgress(side, width: width))
    }

    @ViewBuilder
    private func behindCard(words: [Word], i: Int, width: CGFloat) -> some View {
        if let side = turnSide {
            if let neighbor = neighbor(side, of: i, in: words) {
                face(words[neighbor], flipped: false)
                    .background { if piled { CardCast() } }
                    .modifier(CardTilt(on: study == nil))
                    .modifier(PileSlot(progress: turnProgress(side, width: width), width: width,
                                       peeks: pileLayers(words) > 0, hidesAtRest: true, flat: reduceMotion,
                                       tilts: piled))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.identity)
            }
        }
    }

    private var deckStill: Bool { !drag.moving && flying.isEmpty && !swap.moving && dust == nil }

    private var homeLanguage: Language? {
        if case .language(let language) = scope { return language }
        return nil
    }

    private var stackHidden: Bool {
        stackHeld || askOpen || deleteOpen || searchCardOut
    }

    private func panelWord(words: [Word], i: Int) -> Word {
        if askOpen || (drag.raised && !deleteShown) { return askWord ?? words[i] }
        return panelHold.flatMap { held in
            words.first { $0 == held } ?? (deleting.contains(held.persistentModelID) ? held : nil)
        } ?? words[i]
    }

    struct PanelSync: Hashable {
        let word: PersistentIdentifier
        let still: Bool
    }

    struct PanelSyncTask: ViewModifier {
        let key: PanelSync?
        let action: () async -> Void

        func body(content: Content) -> some View {
            content.task(id: key) { await action() }
        }
    }

    private func syncPanelWhenIdle(_ word: Word, still: Bool) async {
        guard still, panelHold != word else { return }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        panelHold = word
    }

    private func trackUnderSide(_ offset: CGSize) {
        if offset.width != 0 {
            let side: SwipeDirection = offset.width < 0 ? .left : .right
            if underSide != side { underSide = side }
        } else if offset.height != 0, underSide != nil {
            underSide = nil
        }
    }

    private func shuffle() -> Bool {
        let deck = words
        guard study == nil, deck.count > 1, !askOpen, !deleteOpen, !drag.moving, collectHeld == nil, collectWord == nil,
              liftTracker.lift == nil, !stack.active, wordTouch.fan?.shown != true else { return false }
        let i = min(index, deck.count - 1)
        guard let goal = shuffleBag.next(in: deck, from: i) else { return false }
        if reduceMotion { jump(to: goal) } else { trade(words: deck, from: i, to: goal) }
        return true
    }

    private func trade(words: [Word], from i: Int, to goal: Int) {
        #if DEBUG
        HitchMonitor.shared.mark()
        #endif
        let shown = swapProbe.turn
        if swap.waits(at: shown) { shuffleBag.forget(words[i]) }
        var next = swap
        next.advance(past: words[i], at: shown)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            arrival = .still
            underSide = nil
            pile.clear()
            flipped = false
        }
        withAnimation(CardSwap.spring) {
            if panelHold == nil { panelHold = words[i] }
            index = goal
            swap = next
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CardSwap.rest))
            guard swap.run == next.run else { return }
            withTransaction(still) { swap.settle() }
        }
    }

    private func flip(_ dir: SwipeDirection, velocity: CGFloat, words: [Word], i: Int, width: CGFloat) {
        #if DEBUG
        HitchMonitor.shared.mark()
        #endif
        guard let next = neighbor(dir, of: i, in: words) else { return }
        let card = FlyingCard(word: words[i], from: offset.width,
                              to: dir == .left ? -travel(width) : travel(width), flipped: flipped)
        let progress = min(1, abs(card.from) / travel(width))
        let layers = pileLayers(words)
        let spring = Animation.interpolatingSpring(duration: 0.3, bounce: 0,
                                                   initialVelocity: relative(velocity, from: card.from, to: card.to))
        var settle = 0
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            underSide = nil
            arrival = .turn(from: progress, peeks: layers > 0)
            settle = pile.settle(layers: layers, spring: spring)
            if swap.moving { swap.settle() }
            flipped = false
        }
        if LessonCards.contains(words[i]) { lessonDid(.next) }
        withAnimation(spring, completionCriteria: .logicallyComplete) {
            if panelHold == nil { panelHold = words[i] }
            index = next
            flying.append(card)
        } completion: {
            flying.removeAll { $0.id == card.id }
            withTransaction(still) { pile.finish(settle) }
        }
    }

    private func relative(_ velocity: CGFloat, from current: CGFloat, to target: CGFloat) -> Double {
        let remaining = target - current
        guard abs(remaining) > 1 else { return 0 }
        return Double(velocity / remaining)
    }

    private var emptyCard: some View {
        SwipeCard(drag: drag, allowed: []) { _ in
        } content: {
            emptyFace
        }
    }

    private var emptyFace: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("No words yet")
                .font(.system(size: Theme.cardWordSize, weight: Theme.titleWeight))
                .tracking(Theme.wordTracking)
                .foregroundStyle(.ink5)
            Text("Tap add \(Text(Image(systemName: "plus.circle.fill")).foregroundStyle(.ink)) to search for a word.")
                .accessibilityLabel("Tap add to search for a word.")
                .font(.system(size: Theme.cardDefinitionSize, weight: .semibold))
                .tracking(Theme.definitionTracking)
                .foregroundStyle(.ink4)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.card, in: Theme.cardShape)
    }

    private func topBar(count: Int, i: Int) -> some View {
        let nudgeX = keySlotX == 0 ? 0 : keyTarget.midX - keySlotX
        let nudgeY = topBarFrame == .zero ? 0 : keyTarget.midY - topBarFrame.midY
        let lessons = scope?.isLessons == true
        return ZStack {
            Text((scope ?? .all).title)
                .font(.system(size: WordFanOverlay.titleSize, weight: .bold))
                .foregroundStyle(.ink)
                .lineLimit(1)
                .accessibilityValue(lessons || count == 0 ? "" : "Card \(i + 1) of \(count)")
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [marks] in marks.title = $0 }
                .modifier(UndoTitle(undo: undo))
                .modifier(FanHidden(touch: wordTouch))
                .overlay(alignment: .bottom) {
                    if lessons {
                        progressBar(Double(lessonsDone.count) / Double(LessonPlan.order.count))
                            .offset(y: 14)
                            .modifier(FanKeyHidden(touch: wordTouch, early: true))
                    }
                }
                .frame(height: IslandGeometry.headerHeight)
                .contentShape(Rectangle())
                .scaleEffect(titleHolding ? 0.94 : 1)
                .animation(titleHolding ? .linear(duration: 0.35) : .strongEaseOut(0.12), value: titleHolding)
                .onTapGesture(perform: openStack)
                .onLongPressGesture(minimumDuration: 0.35, maximumDistance: 10) {
                    titleHolding = false
                    guard study == nil, canStackPinch(words) else { return }
                    titleHolds += 1
                    zoomOutToStack()
                } onPressingChanged: { down in
                    titleHolding = down && study == nil && canStackPinch(words)
                }
                .sensoryFeedback(.impact(weight: .medium), trigger: titleHolds)
                .accessibilityHint("Shows your collections")
                .accessibilityAction(named: "Collections") { if canStackPinch(words) { zoomOutToStack() } }
                .padding(.horizontal, 60)
                .modifier(DeckChromeLeaves(opening: opening, until: 0.4))
                .id(scope?.title)
                .transition(.blurReplace)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button {
                    if scope == nil { endUndo(); showCollections = true } else if lessons { endLessons() } else { openStack() }
                } label: {
                    CircleKey(film: Theme.keyFilm()) {
                        DeckLeadGlyph(back: scope != nil)
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(scope == nil ? "Settings" : lessons ? "Leave the gesture guide" : "Back to Collections")
                .modifier(FanKeyHidden(touch: wordTouch, early: true))
                .modifier(DeckCardLent(opening: opening))
                .offset(x: -nudgeX)
                Spacer()
                Button(action: openSearch) {
                    CircleKey(inked: 1) { PlusCloseGlyph(morph: 0) }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Add word")
                .modifier(TapInvite(playing: allWords.isEmpty && scope == nil && study == nil && lessonIdle))
                .modifier(SearchKeyHidden(search: search))
                .modifier(FanKeyHidden(touch: wordTouch, early: true))
                .modifier(DeckCardLent(opening: opening))
                .offset(x: nudgeX)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midX } action: { keySlotX = $0 }
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: scope)
        .offset(y: nudgeY)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { topBarFrame = $0 }
    }

    private func studyCounterText(_ n: Int, of count: Int) -> Text {
        Text("\(Text(verbatim: n.formatted()).foregroundStyle(.ink))\(Text(verbatim: "/" + count.formatted()).foregroundStyle(.ink3))")
    }

    private var keyEdge: CGFloat {
        keyTarget == .zero ? 20 : KeyWindow.metrics.size.width - keyTarget.maxX
    }

    private func bottomBar(count: Int) -> some View {
        let lessons = scope?.isLessons == true
        return HStack(spacing: 0) {
            DeckKey { CardsCrossGlyph(cross: 0) }
                .foregroundStyle(count == 0 ? Color.ink5 : Color.ink)
                .modifier(ListKeyLook(touch: wordTouch))
                .modifier(ObservedModifier { UndoQuiet(quiet: undo.shown && !wordTouch.holding, taken: undo.taken, lift: liftProgress) })
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [marks] in marks.listKey = $0 }
                .contentShape(Circle())
                .gesture(listDrag)
                .allowsHitTesting(count > 0)
                .accessibilityElement()
                .accessibilityLabel("Show every word")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { openWordFan() }
            Spacer(minLength: 0)
            ShuffleKey(touch: wordTouch, enabled: count > 1 && !lessons, action: shuffle, takeBack: takeBackDelete)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [marks] in marks.shuffle = $0 }
                .modifier(ObservedModifier { UndoQuiet(quiet: false, lift: liftProgress) })
                .opacity(lessons ? 0 : 1)
                .accessibilityHidden(lessons)
            Spacer(minLength: 0)
            Button(action: openStack) { DeckKey { CollectionsGlyph() } }
                .buttonStyle(PressStyle())
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [marks] in marks.study = $0 }
                .modifier(FanHidden(touch: wordTouch))
                .modifier(ObservedModifier { UndoQuiet(quiet: undo.shown, taken: undo.taken, lift: liftProgress) })
                .opacity(lessons ? 0 : 1)
                .allowsHitTesting(!lessons)
                .accessibilityLabel("Collections")
                .accessibilityHidden(lessons)
        }
        .frame(height: DeckKeys.shuffle.height)
        .padding(.horizontal, keyEdge - 24)
        .padding(.bottom, 8)
    }

    private var longPress: (() -> Void)? {
        study == nil ? { openDelete() } : nil
    }

    @ViewBuilder
    private func topChrome(count: Int, i: Int) -> some View {
        if let study {
            studyTopBar(study).transition(deckSwap(0.08))
        } else {
            topBar(count: count, i: i).transition(deckSwap(0.07))
        }
    }

    @ViewBuilder
    private func bottomChrome(count: Int, i: Int) -> some View {
        if let study, study.mode == .quiz {
            if study.queue.isEmpty {
                studyEndBar.transition(quizSwap(0.14))
            } else {
                quizTiles(study, i: i).transition(QuizTilesSwap(exit: deckExit, delay: 0.09, reduce: reduceMotion))
            }
        } else if let study {
            Group {
                if study.queue.isEmpty { studyEndBar } else { gradeBar }
            }
            .transition(.blurReplace)
        } else {
            bottomBar(count: count).transition(deckSwap(0.09))
        }
    }

    private func quizSwap(_ delay: Double, from: CGSize = .zero) -> QuizSwap {
        QuizSwap(delay: delay, from: from, reduce: reduceMotion)
    }

    private func deckSwap(_ delay: Double) -> DeckSwap<BlurReplaceTransition> {
        deckSwap(delay, other: BlurReplaceTransition(configuration: .downUp))
    }

    private func deckSwap<Other: Transition>(_ delay: Double, other: Other) -> DeckSwap<Other> {
        DeckSwap(exit: deckExit, quiz: quizSwap(delay), other: other)
    }

    private func quizStage(_ s: StudySession, words: [Word], i: Int, height: CGFloat) -> some View {
        ZStack {
            if s.queue.isEmpty {
                studyDoneCard(s)
                    .frame(height: height)
                    .transition(s.results.isEmpty ? AnyTransition(QuizSwap.page(delay: 0.04, reduce: reduceMotion)) : .identity)
            } else {
                QuizCard(question: quizFeed.question(for: words[i]), answered: quizPicked != nil, width: cardArea.width)
                    .contentShape(Rectangle())
                    .onTapGesture { tapQuiz() }
                    .frame(height: height)
                    .id(words[i].token)
                    .transition(QuizSwap.page(delay: 0.04, reduce: reduceMotion))
            }
        }
        .background { if !s.queue.isEmpty { Theme.cardShape.fill(Theme.card) } }
    }

    @ViewBuilder
    private func face(_ word: Word, flipped: Bool, studying: Bool = true) -> some View {
        if let lesson = LessonCards.gesture(for: word) {
            CardFace(title: lesson.title, definition: lesson.line, restingLight: true,
                     favorited: lessonHearts.contains(word.text),
                     heartHeld: heartHeld == word.persistentModelID,
                     heartArriving: heartArriving == word.persistentModelID)
        } else if studying, study != nil {
            StudyCard(word: word, flipped: flipped)
        } else {
            CardFace(word: word, heartHeld: heartHeld == word.persistentModelID,
                     heartArriving: heartArriving == word.persistentModelID)
                .equatable()
        }
    }

    private func studyTopBar(_ s: StudySession) -> some View {
        let count = s.queue.count
        let i = min(index, max(count - 1, 0))
        let mirrorX = KeyWindow.metrics.size.width - keyTarget.midX
        let nudgeX = studyKeyX == 0 || keyTarget == .zero ? 0 : mirrorX - studyKeyX
        let nudgeY = topBarFrame == .zero ? 0 : keyTarget.midY - topBarFrame.midY
        return ZStack {
            VStack(spacing: 8) {
                let quiz = s.mode == .quiz
                if count > 0 || (quiz && reduceMotion) {
                    studyCounterText(quiz ? s.question : i + 1, of: quiz ? s.total : count)
                        .font(.system(size: 22, weight: Theme.titleWeight).monospacedDigit())
                        .contentTransition(quiz ? .opacity : .identity)
                        .animation(quiz ? .strongEaseOut(0.16).delay(0.04) : nil, value: quiz ? s.question : 0)
                        .lineLimit(1)
                        .accessibilityLabel(quiz ? "Question \(s.question) of \(s.total)" : "Card \(i + 1) of \(count) left")
                        .animation(.strongEaseOut(0.12)) { $0.opacity(count > 0 ? 1 : 0) }
                        .accessibilityHidden(count == 0)
                        .transition(quiz ? .opacity.animation(.strongEaseOut(0.12)) : .opacity)
                }
                studyProgress(s)
            }
            HStack {
                Button(action: endStudy) {
                    CircleKey(film: Theme.keyFilm(on: s.mode == .quiz ? Theme.cardGrey : Theme.pageGrey)) {
                        PlusCloseGlyph(morph: 1)
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("End study")
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midX } action: { studyKeyX = $0 }
                .offset(x: nudgeX)
                Spacer()
            }
        }
        .frame(height: Theme.headerKey)
        .offset(y: nudgeY)
    }

    private func studyProgress(_ s: StudySession) -> some View {
        progressBar(s.progress)
    }

    private func progressBar(_ progress: Double) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.ink.opacity(0.1))
            Rectangle().fill(Accent.ink.gradient)
                .scaleEffect(x: progress, anchor: .leading)
        }
        .frame(width: 56, height: 6)
        .clipShape(Capsule())
        .animation(.snappy(duration: 0.3), value: progress)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((progress * 100).rounded())) percent")
    }

    private var gradeBar: some View {
        HStack(spacing: 12) {
            gradeButton("Forgot", .again, tint: .systemRed)
            gradeButton("Almost", .hard, tint: .systemOrange)
            gradeButton("Knew it", .good, tint: .systemGreen)
        }
        .padding(.bottom, 8)
        .sensoryFeedback(.impact(weight: .light), trigger: study?.reviewed) { _, _ in
            study?.queue.isEmpty == false
        }
    }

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

    @ViewBuilder
    private func studyDoneCard(_ s: StudySession) -> some View {
        if s.mode == .quiz, !s.results.isEmpty {
            QuizResultsCard(results: s.results)
                .modifier(SucceedsOnAppear(enabled: true))
        } else {
            studyDoneText(s)
        }
    }

    private func studyDoneText(_ s: StudySession) -> some View {
        let earned = s.reviewed > 0
        let held = earned ? 0 : StudyPlan.held(from: s.scope.words(from: allWords))
        return VStack(alignment: .leading, spacing: 12) {
            Text(s.reviewed > 0 ? "Done for now" : s.dropped > 0 ? "No questions" : "Nothing due")
                .font(.system(size: 40, weight: Theme.titleWeight))
                .modifier(ArrivesOnAppear(delay: 0.08, enabled: earned))
            Text(s.reviewed == 0 && s.dropped > 0
                 ? "Save a few more words first. The quiz needs them as wrong answers."
                 : s.reviewed == 0
                 ? held > 0 ? "You've had your \(StudyPlan.newPerDay) new words for today. More tomorrow."
                 : (s.scope == .all ? "Every word is scheduled for later."
                    : "Every word in \(s.scope.title) is scheduled for later.")
                 : "\(s.reviewed == 1 ? "1 review" : "\(s.reviewed.formatted()) reviews"). Words come back when you're about to forget them.")
                .font(.title3).foregroundStyle(.ink3)
                .modifier(ArrivesOnAppear(delay: 0.14, enabled: earned))
            Spacer()
            Button {
                if s.mode == .quiz { chooseQuiz(s.scope, all: true) } else { startStudy(s.scope, all: true, mode: s.mode) }
            } label: {
                Text("Study everything anyway")
                    .font(.headline).frame(maxWidth: .infinity).frame(height: 56)
                    .background(Theme.control, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))
            .disabled(s.scope.words(from: allWords).isEmpty)
            .allowsHitTesting(doneArmed)
            .modifier(ArrivesOnAppear(delay: 0.2, enabled: earned))
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.card, in: Theme.cardShape)
        .modifier(SucceedsOnAppear(enabled: earned))
        .task {
            doneArmed = false
            guard (try? await Task.sleep(for: .seconds(0.5))) != nil else { return }
            doneArmed = true
        }
    }

    private struct ListPress {
        let start: CGPoint
        var held = false
        var ignore = false
        var moved = false
    }

    private var listDrag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { v in
                if stack.pinching || wordTouch.zoom.pinching { return }
                if listPress == nil {
                    let ignore = wordTouch.fan?.shown == true
                    listPress = ListPress(start: v.location, ignore: ignore)
                    wordTouch.holding = !ignore
                    listHold?.cancel()
                    listHold = Task { @MainActor in
                        try? await Task.sleep(for: .seconds(0.35))
                        guard !Task.isCancelled, let press = listPress, !press.ignore, !press.held else { return }
                        listPress?.held = true
                        wordTouch.holding = false
                        openWordFan()
                    }
                }
                guard let press = listPress, !press.ignore else { return }
                let distance = hypot(v.location.x - press.start.x, v.location.y - press.start.y)
                guard press.held else {
                    if distance > 10 {
                        listHold?.cancel()
                        listPress?.ignore = true
                        wordTouch.holding = false
                    }
                    return
                }
                guard wordTouch.fan?.shown == true, wordTouch.fan?.picked == nil else { return }
                if !press.moved, distance > 8 {
                    listPress?.moved = true
                    wordTouch.moved = true
                }
                wordTouch.finger = v.location
            }
            .onEnded { _ in
                listHold?.cancel()
                wordTouch.holding = false
                let press = listPress
                listPress = nil
                defer { wordTouch.finger = nil }
                if let press, !press.held, !press.ignore {
                    openWordFan()
                    return
                }
                guard let press, press.held, !press.ignore, wordTouch.fan?.shown == true, wordTouch.fan?.picked == nil else { return }
                if wordTouch.fieldLit {
                    wordTouch.focusRequests += 1
                    return
                }
                if let j = wordTouch.hovered { pickWord(j); return }
                if press.moved { closeWordFan() }
            }
    }

    private func openWordFan() {
        let words = self.words
        guard study == nil, !words.isEmpty, !askOpen, !deleteOpen else { return }
        if wordTouch.zoom.cards { dropWordFan() }
        wordFanRemoval?.cancel()
        if undo.word != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { endUndo() } }
        wordTouch.hovered = nil
        wordTouch.fieldLit = false
        wordTouch.moved = false
        wordTouch.editing = false
        wordTouch.editSeed = nil
        wordTouch.editStart = nil
        wordTouch.editEnd = nil
        wordTouch.shelf.fill(words)
        wordTouch.zoom.leave()
        if scope?.isLessons == true { lessonDid(.count) }
        let current = min(index, words.count - 1)
        if var closing = wordTouch.fan {
            closing.words = words.map(\.token)
            closing.names = WordFan.names(of: words)
            closing.current = current
            closing.picked = nil
            closing.shown = true
            wordTouch.fan = closing
            wordTouch.zoom.mounted = true
            return
        }
        wordTouch.fan = wordFan(of: words, current: current)
    }

    private func wordFan(of words: [Word], current: Int) -> WordFan {
        WordFan(anchor: listKeyFrame, title: (scope ?? .all).title, titleFrame: marks.title,
                keyX: keySlotX == 0 ? 0 : keyTarget.midX, pill: scope?.isLessons == true ? nil : marks.shuffle,
                card: deckRestFrame, layers: pileLayers(words),
                words: words.map(\.token), names: WordFan.names(of: words), current: current)
    }

    private func showWordCards(at progress: CGFloat, nudge: CGSize = .zero) -> Bool {
        endUndo()
        let words = self.words
        guard study == nil, !words.isEmpty, wordTouch.fan == nil else { return false }
        toaster.clearUndo()
        wordFanRemoval?.cancel()
        wordTouch.hovered = nil
        wordTouch.fieldLit = false
        wordTouch.moved = false
        wordTouch.editing = false
        wordTouch.editSeed = nil
        wordTouch.shelf.fill(words)
        wordTouch.zoom.leave()
        wordTouch.zoom.enter(at: progress, nudge: nudge)
        wordTouch.fan = wordFan(of: words, current: min(index, words.count - 1))
        return true
    }

    private func dropWordFan() {
        wordFanRemoval?.cancel()
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            wordTouch.fan = nil
            wordTouch.zoom.leave()
        }
    }

    private func openCard(_ j: Int, of fan: WordFan) {
        let words = self.words
        guard fan.words.indices.contains(j), let target = words.firstIndex(where: { $0.token == fan.words[j] }) else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            arrival = .still
            underSide = nil
            flipped = false
            index = target
            wordTouch.fan?.current = j
        }
        closeWordFan()
    }

    private func pickWord(_ j: Int) {
        guard let fan = wordTouch.fan, fan.shown, fan.picked == nil, !wordTouch.zoom.leaving else { return }
        if backToWords({ pickWord(j) }) { return }
        if wordTouch.zoom.cards { return openCard(j, of: fan) }
        wordTouch.fan?.picked = j
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.16))
            guard wordTouch.fan?.id == fan.id else { return }
            closeWordFan()
            let words = self.words
            guard fan.words.indices.contains(j),
                  let target = words.firstIndex(where: { $0.token == fan.words[j] }),
                  target != min(index, words.count - 1) else { return }
            jump(to: target)
        }
    }

    private func refreshWordFan() {
        let shown = wordTouch.fan.flatMap { f in f.words.indices.contains(f.current) ? f.words[f.current] : nil }
        let words = self.words
        guard !words.isEmpty else {
            if wordTouch.zoom.cards { emptyWordCards() }
            return closeWordFan()
        }
        if let shown, let i = words.firstIndex(where: { $0.token == shown }), i != index {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { index = i }
        }
        wordTouch.shelf.fill(words)
        wordTouch.fan?.words = words.map(\.token)
        wordTouch.fan?.names = WordFan.names(of: words)
        wordTouch.fan?.current = min(index, words.count - 1)
    }

    private func emptyWordCards() {
        wordTouch.shelf.fill([])
        wordTouch.fan?.words = []
        wordTouch.fan?.names = [:]
        wordTouch.zoom.mounted = false
    }

    private func wordFanDeleted(_ ids: Set<PersistentIdentifier>) {
        wordTouch.shelf.forget(ids)
        if let held = panelHold, ids.contains(held.persistentModelID) { panelHold = nil }
    }

    private func jump(to target: Int) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            arrival = .rise
            underSide = nil
            flipped = false
        }
        withAnimation(.snappy(duration: 0.3)) { index = target }
    }

    private func startLessonsWhenQuiet() async {
        guard firstStart.lessonsWait, !allWords.isEmpty else {
            if !firstStart.lessonsWait { FirstStart.remember() }
            return
        }
        while !Task.isCancelled {
            let step = 0.1
            guard (try? await Task.sleep(for: .seconds(step))) != nil else { return }
            let idle = lessonIdle && canStackPinch(words) && studyLift == nil && !toaster.shown
                && scope?.isLessons != true && UIApplication.shared.applicationState == .active
            guard firstStart.passed(step, idle: idle) else { continue }
            FirstStart.remember()
            startLessons()
            return
        }
    }

    private func startLessons() {
        lessonsFrom = scope
        turnDeck(to: .lessons)
    }

    private func endLessons() {
        guard !askOpen, !deleteOpen, !stack.shown else { return }
        turnDeck(to: lessonsFrom)
        lessonsFrom = nil
    }

    private func turnDeck(to next: DeckScope?) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            arrival = .rise
            underSide = nil
            flipped = false
        }
        withAnimation(.snappy(duration: 0.3)) {
            scope = next
            index = 0
        }
    }

    private var currentWord: Word? {
        let ws = words
        return ws.isEmpty ? nil : ws[min(index, ws.count - 1)]
    }

    private func cardID(_ word: Word) -> String {
        LessonCards.contains(word) ? "\(word.text)#\(lessonReturns)" : word.token
    }

    private func lessonDid(_ gesture: DeckGesture) {
        guard scope?.isLessons == true, !lessonsDone.contains(gesture) else { return }
        lessonsDone.insert(gesture)
    }

    @ViewBuilder
    private func lessonFingers(words: [Word], i: Int) -> some View {
        if scope?.isLessons == true, study == nil, words.indices.contains(i),
           let gesture = LessonCards.gesture(for: words[i]) {
            let learned = lessonsDone.contains(gesture)
            let hint: DeckGesture = learned ? .next : gesture
            LessonFingers(gesture: hint, card: deckRestFrame, listKey: listKeyFrame,
                          playing: lessonIdle && (!learned || i < words.count - 1))
        }
    }

    private var lessonIdle: Bool {
        !drag.moving && flying.isEmpty && !askOpen && !deleteOpen && !deleteShown && dust == nil
            && collectWord == nil && collectHeld == nil && wordTouch.fan == nil && !stack.active
            && stack.progress < 0.001 && !search.shown && !showCollections
            && detailWord == nil && pageGhost == nil && vanishing == nil
    }

    private func backToWords(_ next: @escaping () -> Void) -> Bool {
        guard stack.active, stack.origin != .deck else { return false }
        stack.turnBack(then: next)
        return true
    }

    private func closeWordFan() {
        guard wordTouch.fan?.shown == true else { return }
        if backToWords(closeWordFan) { return }
        wordTouch.editing = false
        wordTouch.editSeed = nil
        wordTouch.renaming = false
        wordTouch.hovered = nil
        wordTouch.fieldLit = false
        if wordTouch.zoom.cards { return wordTouch.zoom.settle(to: 0, then: dropWordFan) }
        wordTouch.zoom.release()
        wordTouch.fan?.shown = false
        wordFanRemoval = Task {
            try? await Task.sleep(for: .seconds(0.5))
            if !Task.isCancelled { wordTouch.fan = nil }
        }
    }

    private func openStudyLift(on lead: StackLead) {
        if studyLift?.phase == .closing { dropStudyLift() }
        guard studyLift == nil, let scope = scopeOf(lead), let tile = stack.slots.tiles.first(where: { $0.lead == lead }), tile.studies else { return }
        toaster.clearUndo()
        endUndo()
        let card = deckRestFrame
        let row = stack.slots.frames[lead]
            ?? CGRect(x: card.minX, y: card.midY - StackMetrics.browseHeight / 2, width: card.width, height: StackMetrics.browseHeight)
        studyLift = StudyLift(scope: scope, tile: tile, row: row, card: card, last: studyLastQuiz ? .quiz : .cards)
    }

    private func pickStudy(_ mode: StudyMode) {
        guard let lift = studyLift, lift.phase == .open else { return }
        studyLastQuiz = mode == .quiz
        switch mode {
        case .cards: enterStudy(lift.scope, all: false, mode: .cards)
        case .quiz: chooseQuiz(lift.scope)
        }
    }

    private func enterStudy(_ scope: DeckScope, all: Bool, mode: StudyMode) {
        guard let lift = studyLift, lift.phase == .open else { return startStudy(scope, all: all, mode: mode) }
        studyLift?.phase = .leaving
        studyLiftRemoval = Task { @MainActor in
            try? await Task.sleep(for: .seconds(StudyLiftMotion.clearFor))
            guard studyLift?.id == lift.id else { return }
            leaveStackUnseen(for: scope)
            startStudy(scope, all: all, mode: mode, animated: false)
            studyLift?.phase = .landed
            try? await Task.sleep(for: .seconds(StudyLiftMotion.revealFor))
            if studyLift?.id == lift.id { dropStudyLift() }
        }
    }

    private func closeStudyLift() {
        guard let lift = studyLift, lift.phase == .open || lift.phase == .loading else { return }
        if lift.phase == .loading { stack.lifted = nil }
        studyLift?.phase = .closing
        studyLiftRemoval = Task { @MainActor in
            try? await Task.sleep(for: .seconds(StudyLiftMotion.closeFor))
            if studyLift?.id == lift.id { dropStudyLift() }
        }
    }

    private func dropStudyLift() {
        studyLiftRemoval?.cancel()
        stack.lifted = nil
        studyLift = nil
    }

    private func leaveStackUnseen(for scope: DeckScope) {
        guard stack.settledOnStack else { return }
        let lead = StackLead(scope)
        if lead != StackLead(self.scope) { setScopeQuietly(lead) }
        stack.prepare(lead: lead, card: deckRestFrame)
        stack.settle(to: 0)
        stack.finish()
    }

    private func quizEngine() -> (any Explainer)? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fakeAI") { return FakeQuizAI.shared }
        if ProcessInfo.processInfo.arguments.contains("-noQuizAI") { return nil }
        #endif
        return Engine.cloud()
    }

    private func chooseQuiz(_ scope: DeckScope, all: Bool = false) {
        guard quizLoading == nil else { return }
        let queue = StudyPlan.queue(from: scope.words(from: staying(allWords)), all: all)
        guard !queue.isEmpty, let explainer = quizEngine() else {
            let meanings = MeaningQuiz(pool: staying(allWords))
            if !queue.isEmpty, !queue.contains(where: { $0.unseenQuestion != nil || meanings.question(for: $0) != nil }) {
                closeStudyLift()
                toaster.show(.note("Quiz needs more words"))
                return
            }
            enterStudy(scope, all: all, mode: .quiz)
            return
        }
        quizFeed.start(queue: queue, pool: staying(allWords), explainer: explainer) { try? context.save() }
        quizPending = (scope, queue)
        quizLoadingStart = .now
        studyLift?.phase = .loading
        quizLoading = QuizLoading()
    }

    private var quizLoadingReady: Bool {
        guard quizLoading?.phase == .waiting, let pending = quizPending else { return false }
        let failed = Set(quizFeed.failed)
        guard let first = pending.queue.first(where: { !failed.contains($0.token) }) else { return false }
        return quizFeed.question(for: first) != nil
    }

    private func finishQuizLoading() {
        guard let pending = quizPending else { return }
        quizLoadingTask?.cancel()
        quizLoadingTask = Task { @MainActor in
            let waited = Date.now.timeIntervalSince(quizLoadingStart)
            let floor = reduceMotion ? 1.0 : 3.0
            if waited < floor { try? await Task.sleep(for: .seconds(floor - waited)) }
            guard !Task.isCancelled, quizLoading?.phase == .waiting else { return }
            quizLoading?.phase = .filling
            withAnimation(.strongEaseOut(0.12)) { dropStudyLift() }
            try? await Task.sleep(for: .seconds(0.08))
            guard !Task.isCancelled else { return }
            let failed = Set(quizFeed.failed)
            leaveStackUnseen(for: pending.scope)
            startStudy(pending.scope, all: false, mode: .quiz, queue: pending.queue.filter { !failed.contains($0.token) }, animated: false)
            quizPending = nil
            try? await Task.sleep(for: .seconds(0.55))
            guard !Task.isCancelled else { return }
            quizLoading = nil
        }
    }

    private func cancelQuizLoading() {
        guard quizLoading?.phase == .waiting else { return }
        quizLoadingTask?.cancel()
        quizFeed.stop()
        quizPending = nil
        quizLoading?.phase = .cancelled
        closeStudyLift()
        quizLoadingTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.4))
            guard !Task.isCancelled else { return }
            quizLoading = nil
        }
    }

    private func failQuizLoadingIfEmpty() {
        guard quizLoading?.phase == .waiting, let pending = quizPending else { return }
        let failed = Set(quizFeed.failed)
        guard pending.queue.allSatisfy({ failed.contains($0.token) }) else { return }
        let message = quizFeed.problem
        cancelQuizLoading()
        toaster.show(.failed(message ?? "Couldn't make a quiz"))
    }

    private func startStudy(_ scope: DeckScope, all: Bool, mode: StudyMode = .cards, queue running: [Word]? = nil, animated: Bool = true) {
        guard !scope.isLessons else { return }
        let queue = running ?? StudyPlan.queue(from: scope.words(from: staying(allWords)), all: all)
        let back = study?.returnIndex ?? index
        if running == nil {
            quizFeed.stop()
            if mode == .quiz {
                quizFeed.start(queue: queue, pool: staying(allWords), explainer: quizEngine()) { try? context.save() }
            }
        }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            arrival = .rise
            deckExit.quiz = mode == .quiz || study?.mode == .quiz
            deckExit.turns = false
            underSide = nil
            flipped = false
            quizPicked = nil
        }
        if mode == .quiz, study?.mode != .quiz { quizFrom = deckRestFrame }
        withTransaction(animated ? Transaction(animation: .snappy(duration: 0.3)) : still) {
            study = StudySession(scope: scope, queue: queue, total: queue.count, returnIndex: back, mode: mode)
            index = 0
        }
    }

    private func quizTiles(_ s: StudySession, i: Int) -> some View {
        let word = s.queue[min(max(i, 0), s.queue.count - 1)]
        return QuizTiles(page: word.token, question: quizFeed.question(for: word), meaning: word.primaryDefinition?.capitalizedFirst,
                         picked: quizPicked, pick: { answerQuiz($0, word: word) }, next: advanceQuiz, tap: tapQuiz)
    }

    private func answerQuiz(_ choice: String, word: Word) {
        guard quizPicked == nil, !askOpen, let q = quizFeed.question(for: word) else { return }
        word.markShown(q.id)
        try? context.save()
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            quizPicked = choice
            quizPickedAt = CACurrentMediaTime()
        }
    }

    private func tapQuiz() {
        guard CACurrentMediaTime() - quizPickedAt > QuizMotion.settle else { return }
        advanceQuiz()
    }

    private func advanceQuiz() {
        guard let s = study, s.mode == .quiz, !s.queue.isEmpty, let picked = quizPicked else { return }
        let word = s.queue[min(index, s.queue.count - 1)]
        grade(picked == quizFeed.question(for: word)?.answer ? .good : .again)
    }

    private func dropFailedQuizWords() {
        guard var s = study, s.mode == .quiz else { return }
        let failed = Set(quizFeed.failed)
        let current = s.queue.indices.contains(index) ? s.queue[index] : nil
        let before = s.queue.count
        s.queue.removeAll { failed.contains($0.token) }
        guard s.queue.count != before else { return }
        s.total = max(0, s.total - (before - s.queue.count))
        s.dropped += before - s.queue.count
        let next = current.flatMap { c in s.queue.firstIndex { $0 === c } } ?? 0
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            study = s
            index = next
        }
    }

    private func endStudy() {
        guard let s = study else { return }
        quizFeed.stop()
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            arrival = .rise
            deckExit.quiz = s.mode == .quiz
            deckExit.turns = false
            underSide = nil
            flipped = false
        }
        withAnimation(.snappy(duration: 0.3)) {
            study = nil
            index = s.returnIndex
            quizPicked = nil
        }
    }

    private func grade(_ g: Grade) {
        guard var s = study, !s.queue.isEmpty, !askOpen else { return }
        let i = min(index, s.queue.count - 1)
        let word = s.queue[i]
        if word.reps == 0 { StudyPlan.started(word.language) }
        FSRS.review(word, grade: g)
        try? context.save()
        if s.mode == .quiz, let picked = quizPicked {
            s.results.append(QuizResult(word: word.title, right: picked == quizFeed.question(for: word)?.answer))
        }
        s.queue.remove(at: i)
        if g == .again && s.mode == .cards { s.queue.append(word) }
        s.reviewed += 1
        if s.mode == .quiz {
            deckExit.turns = true
            withAnimation(QuizMotion.move) {
                study = s
                index = i < s.queue.count ? i : 0
                quizPicked = nil
            }
            return
        }
        let card = FlyingCard(word: word, from: 0, to: -travel(cardArea.width), flipped: flipped)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offset = .zero
            arrival = .turn(from: 0, peeks: false)
            underSide = nil
            flipped = false
        }
        withAnimation(.spring(duration: 0.3, bounce: 0), completionCriteria: .logicallyComplete) {
            study = s
            index = i < s.queue.count ? i : 0
            flying.append(card)
        } completion: {
            flying.removeAll { $0.id == card.id }
        }
    }

    private func allowed(words: [Word], i: Int) -> Set<SwipeDirection> {
        var set: Set<SwipeDirection> = [.up, .down]
        for side in [SwipeDirection.left, .right] where neighbor(side, of: i, in: words) != nil { set.insert(side) }
        return set
    }

    private func handle(_ dir: SwipeDirection, words: [Word], i: Int) {
        switch dir {
        case .left, .right: break
        case .up:
            askWord = nil
            askQuestion = nil
            askOpen = true
        case .down:
            holdBookmark()
            collectHeld = chromeAway
            if collect.follow.on, collectWord != nil {
                collect.follow.open(riseSpeed: 0)
            } else {
                collectWord = words[i]
            }
            if LessonCards.contains(words[i]) { lessonDid(.collect) }
        }
    }

    private func backfillDetails() async {
        var cleaned = false
        for word in allWords {
            guard var d = word.details, d.dropNonTerms() else { continue }
            word.details = d
            cleaned = true
        }
        if cleaned { try? context.save() }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-noBackfill") { return }
        #endif
        try? await Task.sleep(for: .seconds(2))
        for id in allWords.filter({ $0.details?.senseTags == nil }).map(\.persistentModelID) {
            guard !Task.isCancelled else { return }
            guard let word = allWords.first(where: { $0.persistentModelID == id }),
                  word.details?.senseTags == nil, !onScreen(word),
                  let fetched = try? await Wiktionary.details(for: word.text, in: word.language) else { continue }
            guard word.details?.senseTags == nil, !onScreen(word) else { continue }
            word.details = fetched
            try? context.save()
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    private func backfillPronunciations() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-noBackfill") { return }
        #endif
        let ids = allWords.filter { $0.details != nil && $0.details?.pronunciationsChecked != true }
            .map(\.persistentModelID)
        for id in ids {
            guard !Task.isCancelled else { return }
            guard let word = allWords.first(where: { $0.persistentModelID == id }), !onScreen(word),
                  let fetched = try? await Wiktionary.details(for: word.text, in: word.language),
                  !onScreen(word), var details = word.details else { continue }
            details.ipaUS = fetched.ipaUS
            details.ipaUK = fetched.ipaUK
            details.pronunciationsChecked = true
            word.details = details
            try? context.save()
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    private func onScreen(_ word: Word) -> Bool {
        if detailWord === word || panelHold === word { return true }
        let words = self.words
        guard !words.isEmpty else { return false }
        let i = min(index, words.count - 1)
        return [i, neighbor(.left, of: i, in: words), neighbor(.right, of: i, in: words)]
            .contains { $0.map { words[$0] === word } ?? false }
    }

    #if DEBUG
    private func demoPinch(from: CGFloat, to: CGFloat) async {
        if wordTouch.fan?.shown != true { stackPinchBegan() } else { wordPinchBegan() }
        let steps = 24
        let end = 0.5 - cos(Double.pi * 0.85) / 2
        for step in 1...steps {
            let t = Double(step) / Double(steps)
            let e = (0.5 - cos(Double.pi * t * 0.85) / 2) / end
            pinchChanged(from + (to - from) * CGFloat(e))
            try? await Task.sleep(for: .milliseconds(16))
        }
        pinchEnded()
    }
    #endif

    #if DEBUG
    private func demoLanguages() async {
        func at(_ step: String) async {
            try? await Task.sleep(for: .seconds(1.4))
            print("[languages] \(step) deck=\((scope ?? .all).title) words=\(words.map(\.token)) stack=\(stack.settledOnStack)")
            try? await Task.sleep(for: .seconds(4))
        }
        await at("start")
        openStack()
        await at("title")
        zoomIntoDeck(.language(.spanish))
        await at("spanish")
        openSearch()
        await at("search")
        closeSearch()
        try? await Task.sleep(for: .seconds(0.6))
        openStack()
        await at("back")
        zoomIntoDeck(.language(.korean))
        await at("korean")
        for word in words { context.delete(word) }
        try? context.save()
        await at("emptied")
        openSearch()
        await at("whole")
        closeSearch()
        try? await Task.sleep(for: .seconds(0.6))
        for word in words { context.delete(word) }
        try? context.save()
        await at("noenglish")
        openStack()
        await at("noenglishstack")
        zoomIntoDeck(.language(.spanish))
        await at("spanishagain")
        openStack()
        try? await Task.sleep(for: .seconds(1.4))
        zoomIntoDeck(.all)
        await at("home")
        showCollections = true
        await at("menu")
    }
    #endif

    private func debugHooks() async {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-hitchLog") { HitchMonitor.shared.start() }
        if args.contains("-layerDump") { LayerCensus.start() }
        if args.contains("-seedDemo") { await DemoSeed.run(context) }
        if args.contains("-seedShowcase") { ShowcaseSeed.run(context) }
        if args.contains("-seedStress") { StressSeed.run(context) }
        if let i = args.firstIndex(of: "-seedMany") { ManySeed.run(context, count: args[safe: i + 1].flatMap { Int($0) } ?? 2000) }
        if args.contains("-seedLanguages") { LanguageSeed.run(context) }
        if args.contains("-seedStackStress") { StackStressSeed.run(context) }
        if args.contains("-forgetDetails") {
            for w in (try? context.fetch(FetchDescriptor<Word>())) ?? [] { w.details = nil }
            try? context.save()
        }
        if let i = args.firstIndex(of: "-demo"), let screen = args[safe: i + 1] {
            try? await Task.sleep(for: .milliseconds(600))
            switch screen {
            case "words": await demoPinch(from: 1, to: 0.42)
            case "wordslist": openWordFan()
            case "ladder":
                for _ in 0..<3 {
                    for to in [0.42, 0.42, 2.3, 2.3] {
                        try? await Task.sleep(for: .seconds(1.2))
                        HitchMonitor.shared.trace(1.1)
                        await demoPinch(from: 1, to: to)
                        print("LADDER words=\(wordTouch.zoom.progress) stack=\(stack.progress) fan=\(wordTouch.fan != nil)")
                    }
                }
            case "stack":
                for _ in 0..<2 {
                    try? await Task.sleep(for: .seconds(1))
                    HitchMonitor.shared.trace(1.2)
                    zoomOutToStack()
                    try? await Task.sleep(for: .seconds(1.6))
                    let all = (try? context.fetch(FetchDescriptor<WordCollection>(sortBy: WordCollection.userOrder))) ?? []
                    let pick = all.first { !$0.words.isEmpty && StackLead(.collection($0)) != StackLead(scope) }
                    HitchMonitor.shared.trace(0.9)
                    if let pick { zoomIntoDeck(StackLead(.collection(pick))) }
                    try? await Task.sleep(for: .seconds(1.6))
                }
            case "stackout":
                try? await Task.sleep(for: .seconds(1))
                zoomOutToStack()
                try? await Task.sleep(for: .seconds(1.4))
                await demoPinch(from: 1, to: 2.3)
                try? await Task.sleep(for: .seconds(1.4))
                await demoPinch(from: 1, to: 0.8)
                try? await Task.sleep(for: .milliseconds(40))
                print("[stackout] catch zoom-in mid-flight probe=\(stack.progress)")
                await demoPinch(from: 1, to: 2.3)
                try? await Task.sleep(for: .seconds(1.2))
                print("[stackout] end scope=\(String(describing: scope?.title)) progress=\(stack.progress) active=\(stack.active)")
            case "stackbreak":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>(sortBy: WordCollection.userOrder))) ?? []
                if let last = all.last(where: { !$0.words.isEmpty && !$0.isFavorites }) { scope = .collection(last) }
                try? await Task.sleep(for: .seconds(2))
                zoomOutToStack()
            case "interrupt":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>(sortBy: WordCollection.userOrder))) ?? []
                let picks = all.filter { !$0.words.isEmpty }.map { StackLead(.collection($0)) }
                func tap(_ lead: StackLead, _ label: String) {
                    let ok = stack.canOpen(lead)
                    print("[interrupt] \(label) probe=\(stack.progress) accepted=\(ok)")
                    if ok { zoomIntoDeck(lead) }
                }
                try? await Task.sleep(for: .seconds(1))
                zoomOutToStack()
                try? await Task.sleep(for: .milliseconds(320))
                if let a = picks.first { tap(a, "tail tap other card") }
                try? await Task.sleep(for: .milliseconds(120))
                print("[interrupt] pinch while growing probe=\(stack.progress)")
                await demoPinch(from: 1, to: 0.42)
                try? await Task.sleep(for: .seconds(1.4))
                if picks.count > 1 {
                    tap(picks[1], "first quick tap")
                    try? await Task.sleep(for: .milliseconds(60))
                    tap(picks[0], "second quick tap")
                }
                try? await Task.sleep(for: .seconds(1.2))
                print("[interrupt] end scope=\(String(describing: scope?.title)) active=\(stack.active) progress=\(stack.progress)")
            case "switch":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>(sortBy: WordCollection.userOrder))) ?? []
                for c in all.filter({ !$0.words.isEmpty }).prefix(3) {
                    try? await Task.sleep(for: .seconds(1.2))
                    HitchMonitor.shared.trace(0.4)
                    scope = .collection(c)
                }
            case "search": openSearch()
            case "shuffle":
                let before = words.map(\.text)
                var seen = [index]
                for _ in 1..<min(before.count, 12) {
                    try? await Task.sleep(for: .seconds(1))
                    HitchMonitor.shared.trace(0.6)
                    let took = shuffle()
                    try? await Task.sleep(for: .milliseconds(800))
                    seen.append(index)
                    print("SHUFFLE took=\(took) index=\(index) settled=\(!swap.moving)")
                }
                print("SHUFFLE repeats=\(seen.count - Set(seen).count) sameOrder=\(words.map(\.text) == before)")
                for _ in 0..<6 {
                    _ = shuffle()
                    try? await Task.sleep(for: .milliseconds(120))
                }
                openWordFan()
                try? await Task.sleep(for: .seconds(1))
                print("SHUFFLE quick index=\(index) settled=\(!swap.moving) list=\(wordTouch.fan?.current == index)")
                closeWordFan()
                try? await Task.sleep(for: .seconds(1))
                _ = shuffle()
                openWordFan()
                print("SHUFFLE midswap list=\(wordTouch.fan?.current == index)")
                try? await Task.sleep(for: .seconds(1))
                closeWordFan()
                try? await Task.sleep(for: .seconds(1))
                print("SHUFFLE end settled=\(!swap.moving) sameOrder=\(words.map(\.text) == before)")
            case "wordfan":
                for round in 0..<3 {
                    try? await Task.sleep(for: .seconds(1))
                    HitchMonitor.shared.trace(2.8)
                    wordTouch.holding = true
                    try? await Task.sleep(for: .milliseconds(350))
                    wordTouch.holding = false
                    openWordFan()
                    try? await Task.sleep(for: .milliseconds(450))
                    let x = listKeyFrame.midX, from = listKeyFrame.midY, to = topBarFrame.maxY + 50
                    wordTouch.moved = true
                    for step in 0...50 {
                        wordTouch.finger = CGPoint(x: x, y: from + (to - from) * Double(step) / 50)
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                    try? await Task.sleep(for: .milliseconds(700))
                    let hovered = wordTouch.hovered
                    wordTouch.finger = nil
                    if round == 0, let hovered { pickWord(hovered) } else { closeWordFan() }
                    try? await Task.sleep(for: .seconds(1))
                    print("WORDFAN round=\(round) hovered=\(hovered.map(String.init) ?? "nil") open=\(wordTouch.fan != nil) index=\(index) count=\(words.count)")
                }
            case "studyliftloop":
                zoomOutToStack()
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(1))
                    HitchMonitor.shared.trace(2.8)
                    openStudyLift(on: StackLead(scope))
                    try? await Task.sleep(for: .seconds(1.95))
                    closeStudyLift()
                    try? await Task.sleep(for: .seconds(1))
                    print("WORDFAN studyround")
                }
            case "wordfanrehold":
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(1))
                    wordTouch.holding = true
                    try? await Task.sleep(for: .milliseconds(350))
                    wordTouch.holding = false
                    openWordFan()
                    try? await Task.sleep(for: .seconds(1))
                    closeWordFan()
                    try? await Task.sleep(for: .milliseconds(150))
                    wordTouch.holding = true
                    try? await Task.sleep(for: .milliseconds(350))
                    wordTouch.holding = false
                    openWordFan()
                    try? await Task.sleep(for: .seconds(1))
                    closeWordFan()
                }
            case "wordfaninterrupt":
                openWordFan()
                try? await Task.sleep(for: .milliseconds(150))
                closeWordFan()
                try? await Task.sleep(for: .milliseconds(120))
                openWordFan()
                try? await Task.sleep(for: .seconds(1.5))
                print("WORDFAN interrupt reopened=\(wordTouch.fan?.shown == true)")
                closeWordFan()
                try? await Task.sleep(for: .seconds(1))
                print("WORDFAN interrupt closed=\(wordTouch.fan == nil)")
            case "searchcycle":
                for _ in 0..<3 {
                    openSearch()
                    try? await Task.sleep(for: .seconds(2.2))
                    closeSearch()
                    try? await Task.sleep(for: .seconds(1.4))
                }
            case "searchinterrupt":
                openSearch()
                try? await Task.sleep(for: .milliseconds(150))
                closeSearch()
                try? await Task.sleep(for: .milliseconds(120))
                openSearch()
                try? await Task.sleep(for: .seconds(1.5))
                closeSearch()
            case "searchpick":
                let named = args.firstIndex(of: "-demoWord").flatMap { args[safe: $0 + 1] } ?? "sanguine"
                openSearch()
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(1.5))
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    try? await Task.sleep(for: .seconds(0.5))
                    searchPick = SearchPick(text: named)
                    try? await Task.sleep(for: .seconds(4))
                    searchPick = nil
                }
            case "ask":
                askOpen = true
                withAnimation(.spring(duration: 0.45, bounce: 0)) { offset = CGSize(width: 0, height: -askParkDistance) }
            case "askq":
                try? await Task.sleep(for: .seconds(1))
                if let w = words.first { openAsk(about: w, asking: "How is it different from its closest synonyms?") }
            case "askpull":
                try? await Task.sleep(for: .seconds(1.5))
                withAnimation(.easeOut(duration: 0.6)) { offset = CGSize(width: 0, height: -askParkDistance * CGFloat(askCommit) * 1.3) }
                try? await Task.sleep(for: .seconds(1.4))
                askOpen = true
                withAnimation(.spring(duration: 0.45, bounce: 0)) { offset = CGSize(width: 0, height: -askParkDistance) }
            case "askdrag":
                if !args.contains("-demoNoScope") { scope = .all }
                try? await Task.sleep(for: .seconds(1))
                var still = Transaction()
                still.disablesAnimations = true
                let top = -askParkDistance * 0.95
                let hold = args.contains("-demoHold")
                if hold {
                    for step in 0...30 {
                        withTransaction(still) { offset = CGSize(width: 0, height: top * Double(step) / 30) }
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                }
                for _ in 0..<(hold ? 0 : 3) {
                    HitchMonitor.shared.trace(3.2)
                    for step in 0...180 {
                        let t = Double(step) / 180
                        let y = t < 0.35 ? top * t / 0.35 : t < 0.7 ? top + sin(t * 90) : top * (1 - (t - 0.7) / 0.3)
                        withTransaction(still) { offset = CGSize(width: 0, height: y) }
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                    withTransaction(still) { offset = .zero }
                    try? await Task.sleep(for: .seconds(1.2))
                }
            case "study":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
                if let c = all.first(where: { !$0.words.isEmpty }) { startStudy(.collection(c), all: true) }
            case "quiz":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
                if let c = all.first(where: { !$0.words.isEmpty }) { startStudy(.collection(c), all: true, mode: .quiz) }
            case "quizload":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
                if let c = all.first(where: { !$0.words.isEmpty }) {
                    scope = .collection(c)
                    try? await Task.sleep(for: .milliseconds(500))
                    zoomOutToStack()
                    try? await Task.sleep(for: .seconds(1))
                    openStudyLift(on: StackLead(.collection(c)))
                    try? await Task.sleep(for: .milliseconds(900))
                    chooseQuiz(.collection(c))
                }
            case "quizrun":
                await demoQuizRun()
            case "quizshots":
                await demoQuizShots()
            case "studysheet":
                let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
                if let c = all.first(where: { !$0.words.isEmpty }) {
                    scope = .collection(c)
                    try? await Task.sleep(for: .milliseconds(500))
                    zoomOutToStack()
                    try? await Task.sleep(for: .seconds(1))
                    openStudyLift(on: StackLead(.collection(c)))
                }
            case "menu": showCollections = true
            case "collections": zoomOutToStack()
            case "languages": await demoLanguages()
            case "collectionsedit":
                zoomOutToStack()
                try? await Task.sleep(for: .seconds(1))
                stack.editing = true
            case "collect": collectWord = words.first
            case "turns":
                let fast = args.contains("-demoFast")
                for round in 0..<16 {
                    try? await Task.sleep(for: fast && round % 4 != 0 ? .milliseconds(150) : .seconds(1))
                    let deck = words, at = min(index, deck.count - 1)
                    let left = round % 8 < 4
                    guard deck.indices.contains(left ? at + 1 : at - 1) else { continue }
                    var still = Transaction()
                    still.disablesAnimations = true
                    HitchMonitor.shared.trace(0.5)
                    for step in 1...6 {
                        withTransaction(still) { offset = CGSize(width: CGFloat(step) * (left ? -14 : 14), height: 0) }
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                    flip(left ? .left : .right, velocity: left ? -1300 : 1300, words: deck, i: at, width: cardArea.width)
                }
                print("TURNS done")
            case "liftreturn":
                for round in 0..<(ProcessInfo.processInfo.arguments.contains("-rounds6") ? 6 : 3) {
                    try? await Task.sleep(for: .seconds(1.5))
                    guard let w = words.first else { break }
                    let rest = deckRestFrame
                    let start = CGPoint(x: rest.midX, y: rest.minY + 40)
                    var still = Transaction()
                    still.disablesAnimations = true
                    withTransaction(still) { drag.offset = CGSize(width: 0, height: 110) }
                    try? await Task.sleep(for: .milliseconds(120))
                    var finger = CGPoint(x: start.x, y: start.y + 150)
                    print("LIFTRETURN begin round=\(round)")
                    HitchMonitor.shared.trace(0.25)
                    liftChanged(.began(finger, start: start), word: w)
                    let hold = [150, 300, 800][round % 3]
                    for _ in 0..<(hold / 16) {
                        finger.x += 1.5
                        finger.y -= 1
                        liftChanged(.moved(finger), word: w)
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                    print("LIFTRETURN release round=\(round)")
                    HitchMonitor.shared.trace(0.25)
                    liftChanged(.ended(finger, velocity: CGSize(width: round % 3 == 1 ? 900 : 0, height: round % 3 == 2 ? -700 : 0)), word: w)
                    withTransaction(still) { drag.offset = .zero }
                    try? await Task.sleep(for: .seconds(1.2))
                    print("LIFTRETURN round=\(round) hold=\(hold) card=\(CGPoint(x: cardFrame.rect.midX, y: cardFrame.rect.midY))")
                }
            case "peek":
                for round in 0..<5 {
                    try? await Task.sleep(for: .seconds(1.5))
                    guard let w = words.first else { break }
                    let rest = deckRestFrame
                    let start = CGPoint(x: rest.midX, y: rest.minY + rest.height / 2 + 60)
                    var still = Transaction()
                    still.disablesAnimations = true
                    withTransaction(still) {
                        drag.offset = CGSize(width: 0, height: CardSlide.pull(CardSlide.liftAt + 1, limit: rest.height * 0.6))
                    }
                    try? await Task.sleep(for: .milliseconds(120))
                    print("PEEK arm round=\(round)")
                    HitchMonitor.shared.trace(0.4)
                    armChanged(true, word: w)
                    try? await Task.sleep(for: .milliseconds(600))
                    if round == 3 {
                        print("PEEK release round=3 pull-and-release")
                        HitchMonitor.shared.trace(0.6)
                        handle(.down, words: words, i: 0)
                        armChanged(false, word: w)
                        withTransaction(still) { drag.offset = .zero }
                        try? await Task.sleep(for: .seconds(1.2))
                        print(String(format: "PEEK after round=3 sheetOpen=%@ rows=%.0f", collectWord == nil ? "no" : "yes", collectDrop.viewport.minY))
                        if args.contains("-peekPause") {
                            print("PEEK hold open")
                            try? await Task.sleep(for: .seconds(4))
                        }
                        collectWord = nil
                        continue
                    }
                    var dy = CardSlide.liftAt + 1
                    print("PEEK begin round=\(round)")
                    HitchMonitor.shared.trace(round == 0 ? 1.0 : 0.6)
                    liftChanged(.began(CGPoint(x: start.x, y: start.y + dy), start: start), word: w)
                    let path: [CGFloat] = round == 0 ? [255] : round == 1 ? [190] : round == 4 ? [175] : [200, 50]
                    let step: CGFloat = round == 4 ? 16 : 4
                    for target in path {
                        while abs(target - dy) > 1 {
                            dy += max(-step, min(step, target - dy))
                            liftChanged(.moved(CGPoint(x: start.x, y: start.y + dy)), word: w)
                            try? await Task.sleep(for: .milliseconds(16))
                            if round == 0, args.contains("-peekPause"), [139, 179, 255].contains(Int(dy)) {
                                print("PEEK pause dy=\(Int(dy))")
                                try? await Task.sleep(for: .seconds(4))
                            }
                            if Int(dy) % 5 == 0 {
                                print(String(format: "PEEK dy=%.0f rows=%.0f hover=%@ c=%.2f", dy, collectDrop.viewport.minY,
                                             collectDrop.hover == nil ? "no" : "yes", liftTracker.c))
                            }
                        }
                    }
                    if round != 4 { try? await Task.sleep(for: .milliseconds(250)) }
                    print("PEEK release round=\(round) dy=\(Int(dy)) hover=\(collectDrop.hover != nil)")
                    HitchMonitor.shared.trace(0.6)
                    liftChanged(.ended(CGPoint(x: start.x, y: start.y + dy),
                                       velocity: CGSize(width: 0, height: round == 4 ? 1000 : 0)), word: w)
                    withTransaction(still) { drag.offset = .zero }
                    try? await Task.sleep(for: .seconds(1.2))
                    print(String(format: "PEEK after round=%d sheetOpen=%@ rows=%.0f", round, collectWord == nil ? "no" : "yes", collectDrop.viewport.minY))
                    if collectWord != nil { collectWord = nil }
                    try? await Task.sleep(for: .seconds(0.8))
                }
            case "slidetoast":
                collectWord = words.first
                try? await Task.sleep(for: .seconds(1.5))
                collectWord = nil
                toaster.show(.done("Added to", "Literary"))
            case "askdetail":
                if let w = words.first { openDetail(w) }
                try? await Task.sleep(for: .seconds(2))
                if let w = words.first { askFromDetail(about: w, asking: nil) }
            case "detailclose":
                for _ in 0..<3 {
                    if let w = words.first { openDetail(w) }
                    try? await Task.sleep(for: .seconds(2.5))
                    if let w = words.first { closeDetail(w) }
                    try? await Task.sleep(for: .seconds(2.5))
                }
            case "detail":
                let named = args.firstIndex(of: "-demoWord").flatMap { args[safe: $0 + 1] }
                if let w = words.first(where: { $0.text == named }) ?? words.first { openDetail(w) }
            case "dust":
                for _ in 0..<3 {
                    openDelete()
                    try? await Task.sleep(for: .seconds(1.3))
                    if let w = words.first { delete(w, keep: !args.contains("-seedDemo")) }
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
    static func run(_ context: ModelContext) async {
        let literary = (try? context.fetch(FetchDescriptor<WordCollection>()))?.first { $0.name == "Literary" }
            ?? { let c = WordCollection(name: "Literary"); context.insert(c); return c }()
        let words = ["lambent", "tacit", "belie", "susurrus", "crepuscular", "ineffable",
                     "sonorous", "ephemeral", "perspicacious", "halcyon", "limpid", "evanescent",
                     "pellucid", "obdurate", "sanguine", "laconic"]
        for (n, text) in words.enumerated() where Word.find(text, in: context) == nil {
            guard let senses = try? await Wiktionary.lookup(text) else { continue }
            let w = Word(text: text, senses: senses, createdAt: .now.addingTimeInterval(Double(-n)))
            context.insert(w)
            w.collections.append(literary)
        }
        try? context.save()
    }
}

enum ShowcaseSeed {
    static let words: [(String, String, String)] = [
        ("halcyon", "adjective", "Calm, peaceful and happy."),
        ("lambent", "adjective", "Softly glowing or flickering."),
        ("sanguine", "adjective", "Cheerfully hopeful, even when things look bad."),
        ("laconic", "adjective", "Using very few words."),
        ("sonorous", "adjective", "Deep, full and pleasing to hear."),
        ("ineffable", "adjective", "Too great to be put into words."),
        ("perspicacious", "adjective", "Quick to notice and understand things."),
        ("limpid", "adjective", "Clear and transparent."),
        ("ephemeral", "adjective", "Lasting a very short time."),
        ("obdurate", "adjective", "Stubbornly refusing to change."),
        ("crepuscular", "adjective", "Of or like twilight."),
        ("evanescent", "adjective", "Quickly fading from sight or memory."),
        ("pellucid", "adjective", "Clear and easy to understand."),
        ("susurrus", "noun", "A soft whispering or rustling sound."),
        ("belie", "verb", "To give a false idea of."),
        ("tacit", "adjective", "Understood without being said."),
    ]

    static func run(_ context: ModelContext) {
        let literary = (try? context.fetch(FetchDescriptor<WordCollection>()))?.first { $0.name == "Literary" }
            ?? { let c = WordCollection(name: "Literary"); context.insert(c); return c }()
        for (n, (text, pos, definition)) in words.enumerated() where Word.find(text, in: context) == nil {
            let w = Word(text: text, senses: [Sense(partOfSpeech: pos, definition: definition, examples: [])],
                         createdAt: .now.addingTimeInterval(Double(-n)))
            context.insert(w)
            w.collections.append(literary)
        }
        try? context.save()
    }
}

enum LanguageSeed {
    static func run(_ context: ModelContext) {
        let list: [(String, Language, String?, String)] = [
            ("lucid", .english, nil, "Easy to understand."), ("candor", .english, nil, "Open, honest speech."),
            ("loam", .english, nil, "Soft, rich soil."), ("luz", .spanish, "la", "Light"),
            ("casa", .spanish, "la", "House"), ("mar", .spanish, "el", "Sea"), ("빛", .korean, nil, "Light"),
        ]
        for (i, (text, language, article, definition)) in list.enumerated() {
            let sense = Sense(partOfSpeech: "Noun", definition: definition, examples: []).marked(language, article: article)
            context.insert(Word(text: text, senses: [sense], createdAt: .now.addingTimeInterval(-Double(i))))
        }
        try? context.save()
    }
}

enum ManySeed {
    static func run(_ context: ModelContext, count: Int) {
        let existing = (try? context.fetchCount(FetchDescriptor<Word>())) ?? 0
        guard existing < count else { return }
        let odd = ["naïveté", "Schadenfreude", "日本語", "the incomprehensibilities of a long bureaucratic process", "a"]
        for (i, text) in odd.enumerated() where i >= existing {
            _ = Word.findOrInsert(text, senses: [], in: context)
        }
        for i in max(existing, odd.count)..<count {
            _ = Word.findOrInsert("word \(i)", senses: [], in: context)
        }
        try? context.save()
    }
}

enum StackStressSeed {
    static let names = ["The Unbearable Lightness of Being: lines I keep coming back to", "Ωραίες λέξεις",
                        "日本語の美しい言葉", "😀 Fun words 🎉", "A", "Supercalifragilisticexpialidociousness",
                        "Travel", "Poetry", "Philosophy", "Speeches", "Novels", "Latin roots"]

    static func run(_ context: ModelContext) {
        let words = (try? context.fetch(FetchDescriptor<Word>())) ?? []
        let existing = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
        for (n, name) in names.enumerated() where !existing.contains(where: { $0.name == name }) {
            let c = WordCollection(name: name, order: 100 + n, color: CollectionColor.allCases[n % CollectionColor.allCases.count])
            context.insert(c)
            if name != "Travel" { c.words = Array(words.prefix(1 + n % max(1, words.count))) }
        }
        try? context.save()
    }
}

enum StressSeed {
    static let text = PerfProbe.on("-shortStress") ? "loamy" : "incomprehensibilities"

    static func run(_ context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Word>())) ?? []
        let word = Word.findOrInsert(text, senses: [], in: context).word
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

struct ArrivesOnAppear: ViewModifier {
    let delay: Double
    let enabled: Bool
    var rise: CGFloat = 10
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(Arrive(on: on || !enabled, delay: delay, reduceMotion: reduceMotion, rise: rise))
            .onAppear { on = true }
    }
}

private struct SucceedsOnAppear: ViewModifier {
    let enabled: Bool
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.success, trigger: shown) { _, now in now && enabled }
            .onAppear { shown = true }
    }
}

private struct RowReveal: ViewModifier {
    let p: CGFloat
    var reduce = false
    func body(content: Content) -> some View {
        content
            .opacity(p)
            .blur(radius: reduce ? 0 : 4 * (1 - p))
            .scaleEffect(reduce ? 1 : 0.96 + 0.04 * p)
    }
}

private struct HeartBurst: View {
    let iconX: CGFloat
    let travel: CGFloat
    let lead: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let iconScale: CGFloat = 0.24
    private static let flight = 1.15
    static func length(lead: Double) -> Double { lead + 0.05 + flight }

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
            .font(.system(size: 70, weight: .semibold))
            .foregroundStyle(.ink2)
            .keyframeAnimator(initialValue: Values(), trigger: go) { heart, v in
                heart
                    .scaleEffect(v.scale)
                    .blur(radius: v.blur)
                    .opacity(v.opacity)
                    .offset(x: v.x, y: v.y)
            } keyframes: { _ in
                let fly = !reduceMotion
                let liftOff = lead + 0.05
                let flight = Self.flight
                let appear = Spring(duration: 0.22, bounce: 0)
                KeyframeTrack(\.scale) {
                    LinearKeyframe(Self.iconScale, duration: 0.001)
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
                    CubicKeyframe(fly ? -iconX * 0.6 : 0, duration: flight)
                }
                KeyframeTrack(\.y) {
                    LinearKeyframe(0, duration: liftOff)
                    CubicKeyframe(fly ? -travel : 0, duration: flight,
                                  startVelocity: 0, endVelocity: fly ? -travel * 1.1 : 0)
                }
            }
            .offset(x: iconX)
            .onAppear { go = true }
    }
}

private struct HoldToDelete: View {
    let height: CGFloat
    let onDelete: () -> Void

    @State private var progress: CGFloat = 0
    @State private var pressing = false
    @State private var done = 0
    @State private var completed = false
    private static let hold = 0.8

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
        Label("Hold", systemImage: "trash.fill")
            .font(.body.weight(.semibold))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .frame(height: height)
    }
}

private extension AnyTransition {
    static func rowReveal(reduce: Bool) -> AnyTransition {
        .asymmetric(insertion: .modifier(active: RowReveal(p: 0, reduce: reduce), identity: RowReveal(p: 1, reduce: reduce)),
                    removal: .opacity)
    }

    static func cameBack(reduce: Bool) -> AnyTransition {
        let fade = AnyTransition.modifier(active: _OpacityEffect(opacity: 0), identity: _OpacityEffect(opacity: 1))
            .animation(.strongEaseOut(0.12))
        guard !reduce else { return fade }
        return AnyTransition.modifier(active: _ScaleEffect(scale: CGSize(width: 0.97, height: 0.97)),
                                      identity: _ScaleEffect(scale: CGSize(width: 1, height: 1)))
            .animation(.strongEaseOut(0.2))
            .combined(with: fade)
    }

    static var fadeInPlace: AnyTransition { vanishFading.animation(.strongEaseOut(0.2)) }

    static func thrown(from offset: CGFloat) -> AnyTransition {
        .modifier(active: _OffsetEffect(offset: CGSize(width: offset, height: 0)), identity: _OffsetEffect(offset: .zero))
    }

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

    static func rise(delay: Double = 0, reduce: Bool = false) -> AnyTransition {
        let grow = AnyTransition.modifier(active: _ScaleEffect(scale: CGSize(width: 0.94, height: 0.94)),
                                          identity: _ScaleEffect(scale: CGSize(width: 1, height: 1)))
        var veil = AnyTransition.modifier(active: Veil(amount: Veil.receded), identity: Veil(amount: 0))
        let rise = Animation.strongEaseOut(0.18).delay(delay)
        if delay > 0 { veil = veil.animation(rise) }
        if reduce { return veil }
        let focus = AnyTransition.modifier(active: _BlurEffect(radius: 4, opaque: false),
                                           identity: _BlurEffect(radius: 0, opaque: false))
        return grow.animation(rise)
            .combined(with: focus.animation(rise))
            .combined(with: veil)
    }
}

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

    func prewarm() {
        engine?.start(completionHandler: nil)
    }

    func start(duration: Double) {
        stop()
        guard engine != nil else { return }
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
        let ticks = Int(d / 0.12)
        for i in 0..<ticks {
            let f = Float(i) / Float(max(ticks - 1, 1))
            events.append(CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55 + 0.35 * f),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35 + 0.4 * f),
            ], relativeTime: Double(i) * 0.12))
        }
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

private final class CardFrame { var rect: CGRect = .zero }

@MainActor @Observable
private final class DeckMarks {
    var listKey: CGRect = .zero
    var heartIconMidX: CGFloat = 0
    var rowWidth: CGFloat = 0
    @ObservationIgnored var title: CGRect = .zero
    @ObservationIgnored var shuffle: CGRect = .zero
    @ObservationIgnored var study: CGRect = .zero
}

private struct ChromeFade: ViewModifier {
    let away: Double
    let lift: Double

    func body(content: Content) -> some View {
        content
            .opacity(1 - away)
            .blur(radius: Backdrop.blur * min(1, away / 0.4))
            .backdropFaded(lift)
    }
}

private struct StackHaptics: ViewModifier {
    let zoom: StackZoom
    let words: WordZoom

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.impact(weight: .medium), trigger: zoom.arms)
            .sensoryFeedback(.impact(weight: .medium), trigger: words.arms)
    }
}

private struct DeckPlace: Equatable {
    let total: Int
    let shown: Word?
}

@MainActor
private final class ScopedWords {
    private var scope: DeckScope?
    private var source: [Word] = []
    private var value: [Word] = []

    func words(in scope: DeckScope, from all: [Word], reuse: Bool) -> [Word] {
        if reuse, scope == self.scope, all.count == source.count, zip(all, source).allSatisfy({ $0 === $1 }) {
            return value
        }
        self.scope = scope
        source = all
        value = scope.words(from: all)
        return value
    }
}

private struct PageGhost: Identifiable {
    let id = UUID()
    let view: UIView
    let word: Word
    let screen: CGSize
    let cropTop: CGFloat
    let card: CGRect
    var landed = false
    var textGone = false
    var faceIn = false
    var gone = false
}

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

private struct PageGhostView: View, Animatable {
    let ghost: PageGhost
    var p: CGFloat

    var animatableData: CGFloat {
        get { p }
        set { p = newValue }
    }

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
            ZStack(alignment: .topLeading) {
                CardSurface()
                    .frame(width: screen.width, height: screen.height)
                CardLightPool(live: false)
                    .frame(width: card.width, height: card.height)
                    .scaleEffect(w / max(card.width, 1), anchor: .topLeading)
                    .opacity(p)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            SnapshotHost(view: ghost.view)
                .frame(width: screen.width, height: screen.height)
                .scaleEffect(scale, anchor: .topLeading)
                .offset(y: -ghost.cropTop * p * scale)
                .opacity(ghost.textGone ? 0 : 1)
            CardFace(word: ghost.word, surface: false)
                .frame(width: card.width, height: card.height)
                .scaleEffect(w / max(card.width, 1), anchor: .topLeading)
                .blur(radius: ghost.faceIn ? 0 : 10)
                .opacity(ghost.faceIn ? 1 : 0.001)
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .offset(x: x, y: y)
    }
}

private struct QuizSurface: View {
    let on: Bool
    let from: CGRect
    @State private var grown = false
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let screenCorner: CGFloat = 39
    static let grow = Animation.drawer(0.5)
    static let shrink = Animation.drawer(0.35)

    var body: some View {
        GeometryReader { g in
            let full = g.frame(in: .global)
            let r = grown || from.isEmpty ? full : from
            RoundedRectangle(cornerRadius: grown ? Self.screenCorner : 28, style: .continuous)
                .fill(Theme.card)
                .frame(width: r.width, height: r.height)
                .position(x: r.midX - full.minX, y: r.midY - full.minY)
                .opacity(shown ? 1 : 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { if on { shown = true; grown = true } }
        .onChange(of: on) { _, now in now ? open() : close() }
    }

    private func open() {
        if reduceMotion {
            grown = true
            withAnimation(.strongEaseOut(0.25)) { shown = true }
            return
        }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { shown = true }
        withAnimation(Self.grow) { grown = true }
    }

    private func close() {
        if reduceMotion {
            withAnimation(.strongEaseOut(0.2)) { shown = false } completion: { if !shown { grown = false } }
            return
        }
        withAnimation(Self.shrink) { grown = false } completion: {
            guard !grown else { return }
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { shown = false }
        }
    }
}

#if DEBUG
extension DeckView {
    fileprivate func demoLog(_ s: String) {
        print("QUIZRUN \(String(format: "%.1f", CACurrentMediaTime())) \(s)")
    }

    fileprivate func demoQuizState() -> String {
        guard let s = study else { return "study=nil loading=\(quizLoading.map { "\($0.phase)" } ?? "nil")" }
        let w = s.queue.indices.contains(index) ? s.queue[index] : nil
        let q = w.flatMap { quizFeed.question(for: $0) }
        return "mode=\(s.mode) index=\(index) queue=\(s.queue.count) total=\(s.total) reviewed=\(s.reviewed) word=\(w?.text ?? "-") q=\(q == nil ? "nil" : "ready") picked=\(quizPicked ?? "-") failed=\(quizFeed.failed) problem=\(quizFeed.problem ?? "-") lift=\(studyLift.map { "\($0.phase)" } ?? "nil") loading=\(quizLoading.map { "\($0.phase)" } ?? "nil")"
    }

    func demoQuizShots() async {
        guard ProcessInfo.processInfo.arguments.contains("-fakeAI") else { demoLog("needs -fakeAI"); return }
        let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
        let usable = all.filter { $0.words.filter { QuizMaker.usable($0.text) }.count >= 3 }
        guard let c = usable.min(by: { $0.words.count < $1.words.count }) else { demoLog("no collection"); return }
        scope = .collection(c)
        try? await Task.sleep(for: .milliseconds(500))
        zoomOutToStack()
        try? await Task.sleep(for: .seconds(1))
        openStudyLift(on: StackLead(.collection(c)))
        try? await Task.sleep(for: .milliseconds(900))
        demoLog("choose \(c.name) words=\(c.words.count)")
        chooseQuiz(.collection(c), all: true)
        try? await Task.sleep(for: .milliseconds(300))
        demoLog("SHOT waiting")
        try? await Task.sleep(for: .seconds(3))
        let start = CACurrentMediaTime()
        while study?.mode != .quiz, CACurrentMediaTime() - start < 90 {
            try? await Task.sleep(for: .milliseconds(250))
        }
        for step in 0..<10 {
            guard let s = study, !s.queue.isEmpty else { break }
            let waitStart = CACurrentMediaTime()
            while let s = study, !s.queue.isEmpty, s.queue.indices.contains(index),
                  quizFeed.question(for: s.queue[index]) == nil, CACurrentMediaTime() - waitStart < 120 {
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard let s = study, s.queue.indices.contains(index) else { continue }
            let word = s.queue[index]
            guard let q = quizFeed.question(for: word) else { demoLog("STUCK no question"); return }
            try? await Task.sleep(for: .seconds(1))
            if step < 2 { demoLog("SHOT question\(step)") ; try? await Task.sleep(for: .seconds(3)) }
            let right = step % 2 == 0
            let choice = right ? q.answer : (q.options.first { $0 != q.answer } ?? q.answer)
            answerQuiz(choice, word: word)
            try? await Task.sleep(for: .seconds(0.8))
            demoLog("SHOT \(right ? "right" : "wrong")\(step) slot=\(q.options.firstIndex(of: q.answer) ?? -1) pick=\(q.options.firstIndex(of: choice) ?? -1)")
            try? await Task.sleep(for: .seconds(3))
            advanceQuiz()
            try? await Task.sleep(for: .seconds(0.8))
            demoLog("after: \(demoQuizState())")
        }
        try? await Task.sleep(for: .seconds(1.5))
        demoLog("SHOT done")
        try? await Task.sleep(for: .seconds(3))
        demoLog("FINISHED")
    }

    func demoQuizRun() async {
        guard ProcessInfo.processInfo.arguments.contains("-fakeAI") else { demoLog("needs -fakeAI"); return }
        let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
        guard let c = all.max(by: { $0.words.count < $1.words.count }), !c.words.isEmpty else { demoLog("no collection"); return }
        scope = .collection(c)
        try? await Task.sleep(for: .milliseconds(500))
        zoomOutToStack()
        try? await Task.sleep(for: .seconds(1))
        openStudyLift(on: StackLead(.collection(c)))
        try? await Task.sleep(for: .milliseconds(900))
        demoLog("choose \(c.name) words=\(c.words.count)")
        chooseQuiz(.collection(c))
        let start = CACurrentMediaTime()
        while study?.mode != .quiz, CACurrentMediaTime() - start < 90 {
            try? await Task.sleep(for: .milliseconds(250))
        }
        demoLog("started after \(Int(CACurrentMediaTime() - start)) s: \(demoQuizState())")
        try? await Task.sleep(for: .seconds(1))
        for step in 0..<12 {
            guard let s = study, !s.queue.isEmpty else { demoLog("end: \(demoQuizState())"); return }
            let waitStart = CACurrentMediaTime()
            while let s = study, !s.queue.isEmpty, s.queue.indices.contains(index),
                  quizFeed.question(for: s.queue[index]) == nil, CACurrentMediaTime() - waitStart < 120 {
                try? await Task.sleep(for: .milliseconds(250))
            }
            demoLog("step \(step) waited \(Int(CACurrentMediaTime() - waitStart)) s: \(demoQuizState())")
            guard let s = study, s.queue.indices.contains(index) else { continue }
            let word = s.queue[index]
            guard let q = quizFeed.question(for: word) else { demoLog("STUCK no question"); return }
            let right = step % 2 == 0
            let choice = right ? q.answer : (q.options.first { $0 != q.answer } ?? q.answer)
            answerQuiz(choice, word: word)
            demoLog("answered \(right ? "right" : "wrong"): \(demoQuizState())")
            try? await Task.sleep(for: .seconds(1.6))
            advanceQuiz()
            try? await Task.sleep(for: .seconds(0.8))
            demoLog("after: \(demoQuizState())")
        }
    }
}
#endif

private struct FirstStartHost: ViewModifier {
    let due: Bool
    let zoom: StackZoom
    let wait: () async -> Void
    let landed: () -> Void

    func body(content: Content) -> some View {
        content
            .task(id: due) { await wait() }
            .modifier(ObservedChange(value: { zoom.shown }) { _, shown in if !shown { landed() } })
    }
}

@MainActor @Observable
final class DeckTurnState {
    var flying: [DeckView.FlyingCard] = []
    var underSide: SwipeDirection?
    var panelHold: Word?
}
