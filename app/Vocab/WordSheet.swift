import SwiftUI
import SwiftData

struct WordSheet: View {
    let pick: SearchPick
    var onAsk: ((String) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Query private var saved: [Word]
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    @State private var senses: [Sense] = []
    @State private var details: WordDetails?
    @State private var headword: String
    @State private var loading = true
    @State private var error: String?
    @State private var adds = 0

    private var isSaved: Bool { saved.contains { $0.key == WordKey.key(headword, pick.language) } }

    init(pick: SearchPick, onAsk: ((String) -> Void)? = nil) {
        self.pick = pick
        self.onAsk = onAsk
        _headword = State(initialValue: pick.text)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center, spacing: 14) {
                        Text(headword)
                            .font(Theme.wordFont)
                            .lineLimit(2)
                            .minimumScaleFactor(0.5)
                            .contentTransition(.opacity)
                        Button { Speaker.say(headword, in: pick.language) } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .frame(width: 44, height: 44)
                                .background(Theme.control, in: Circle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Pronounce \(headword)")
                        Spacer(minLength: 0)
                    }

                    if let note = pick.note {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            AISparkle(size: 15, muted: true)
                                .alignmentGuide(.firstTextBaseline) { $0.height * 0.88 }
                            Text(note)
                        }
                        .font(.callout)
                        .foregroundStyle(.ink3)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if loading {
                        ProgressView().frame(maxWidth: .infinity, alignment: .leading)
                    } else if let error {
                        Text(error).font(.callout).foregroundStyle(.ink3)
                    }
                    ForEach(Array(senses.prefix(3).enumerated()), id: \.offset) { _, s in SenseView(sense: s) }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .animation(.strongEaseOut(0.2), value: loading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .sheetEdgeFade { SheetHeader() }

            actions
                .padding(.horizontal, 16)
                .padding(.top, 8)
        }
        .sensoryFeedback(.success, trigger: adds)
        .task(id: pick.id) { await load() }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if pick.note == nil, let onAsk {
                Button {
                    dismiss()
                    onAsk("How do I use “\(headword)” well, and what are its closest alternatives?")
                } label: {
                    Label { Text("Ask about it") } icon: { AISparkle(size: 20) }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.control, in: Capsule())
                }
                .buttonStyle(PressStyle())
            }

            if isSaved {
                Label("Saved", systemImage: "checkmark")
                    .font(.headline)
                    .foregroundStyle(.ink3)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Theme.control, in: Capsule())
                    .transition(.opacity)
            } else {
                Menu {
                    Button("Just add") { add(to: nil) }
                    ForEach(collections) { c in
                        Button("Add to \(c.name)") { add(to: c) }
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(senses.isEmpty ? Color.ink4 : Theme.page)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(senses.isEmpty ? Theme.control : Color.ink, in: Capsule())
                } primaryAction: {
                    add(to: nil)
                }
                .disabled(senses.isEmpty)
            }
        }
        .animation(.strongEaseOut(0.2), value: isSaved)
    }

    private func load() async {
        loading = true
        error = nil
        do {
            let entry = try await Wiktionary.resolve(pick.text, in: pick.language)
            withAnimation(.strongEaseOut(0.2)) { headword = entry.headword }
            senses = entry.senses
            details = entry.details
        } catch Wiktionary.LookupError.notFound {
            self.error = LookUp.missing
        } catch {
            self.error = LookUp.message(for: error)
        }
        loading = false
    }

    private func add(to collection: WordCollection?) {
        guard !senses.isEmpty, !isSaved else { return }
        let (word, inserted) = Word.findOrInsert(headword, senses: senses, in: context)
        guard inserted else { return }
        word.details = details
        if let collection { word.collections.append(collection) }
        try? context.save()
        adds += 1
        Toaster.shared.added(word, to: collection?.name, in: context) { [context] in context.delete(word) }
    }
}

struct SearchWordStage: View {
    let pick: SearchPick
    var onAsk: ((SearchPick) -> Void)?
    let onDone: () -> Void
    var onOpen: ((Word) -> Void)?
    var onAdded: (Word) -> Void = { _ in }
    var onUndone: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Environment(\.pageCover) private var pageCover
    @Environment(\.pageCoverAmount) private var pageCoverAmount
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var saved: [Word]
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    @State private var senses: [Sense] = []
    @State private var details: WordDetails?
    @State private var headword: String
    @State private var searched: String?
    @State private var choices: [Sense] = []
    @State private var message: String?
    @State private var page = 0.0
    @State private var track = PageTrack()
    @State private var pull: Pull?
    @State private var base = 0.0
    @State private var slack: CGFloat = 0
    @GestureState private var held = false
    @State private var listOpen = false
    @State private var owned: Word?
    @State private var opens = false
    @State private var adds = 0
    @State private var flips = 0
    @State private var rootPick: SearchPick?
    @State private var article: String?
    @State private var entry: ForeignEntry?
    @State private var faceLanguage: Language
    @State private var titleIn = 1.0

    @State private var start = Date.now
    @State private var landedAt: Date?
    @State private var settled = false
    @State private var open = false
    @State private var risen = false
    @State private var landed = false
    @State private var paper = false
    @State private var split = false
    @State private var meaningIn = 0.0
    @State private var footIn = 0.0
    @State private var bloom = 0
    @State private var added = false
    @State private var chosen: Choice?
    @State private var closing = false
    @State private var drag: CGFloat = 0
    @State private var reach = Reach()
    @State private var tilt = Bool.random() ? 7.0 : -7.0

    @State private var step: LookUpStep?
    @State private var sentence = LookUp.offer
    @State private var sentenceIn = 0.0
    @State private var sentenceOut = 0.0
    @State private var lookingIn = 0.0
    @State private var lookedAt = Date.now
    @State private var linesIn: Double?
    @State private var closest: String?
    @State private var search: Task<Void, Never>?
    @State private var key = LeftKey.cancel
    @State private var cancelIn = 1.0
    @State private var lookUpIn = 0.0
    @State private var askIn = 0.0

    private static let minimumWait = 1.6
    private static let sheetTime = 0.6
    private static let lookTime = 0.7
    private static let keyTime = 0.35
    private static let noticeDelay = 0.5
    private static let titleOut = 0.15
    private static let fogLift = Animation.easeInOut(duration: 0.7)
    private static let labelTop: CGFloat = 42
    private static let mostChoices = 3
    private static let waiting = Fit(top: 100, gap: 90, scale: 0.52)
    private static let found = Fit(top: 90, gap: 58, scale: 0.72)
    private static let pageWidth = 130.0
    private static let openShare: CGFloat = 0.64
    private static let inset: CGFloat = 8
    private static let button: CGFloat = 52
    private static let lift = (Theme.sheetCardGrey - Theme.cardGrey) / (1 - Theme.cardGrey)
    private static let bloomSize: CGFloat = 544
    private static let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)

    init(pick: SearchPick, onAsk: ((SearchPick) -> Void)?, onDone: @escaping () -> Void,
         onOpen: ((Word) -> Void)? = nil, onAdded: @escaping (Word) -> Void = { _ in },
         onUndone: @escaping () -> Void = {}) {
        self.pick = pick
        self.onAsk = onAsk
        self.onDone = onDone
        self.onOpen = onOpen
        self.onAdded = onAdded
        self.onUndone = onUndone
        _headword = State(initialValue: pick.text)
        _article = State(initialValue: pick.article)
        _faceLanguage = State(initialValue: pick.asked == .upper ? .english : pick.language)
        guard pick.missing else { return }
        _step = State(initialValue: .offered)
        _key = State(initialValue: .lookUp)
        _cancelIn = State(initialValue: 0)
        _lookUpIn = State(initialValue: 1)
        _sentenceIn = State(initialValue: 1)
        _landed = State(initialValue: true)
        _landedAt = State(initialValue: .distantPast)
        _paper = State(initialValue: true)
        _settled = State(initialValue: true)
    }

    private var asks: Bool { onAsk != nil && !choices.isEmpty }

    private var spokenFoot: String? {
        (pick.asked != nil && entry != nil && landed) || closest != nil ? "Closest to \(pick.text)" : nil
    }

    private var spoken: String? {
        switch step {
        case .offered, .failed: landed ? sentence : nil
        case .looking: LookUp.looking
        case .found, nil: meaning
        }
    }

    private var named: String { Article.join(article, headword) }

    private var meaning: String? {
        guard landed else { return nil }
        return choices.indices.contains(index) ? choices[index].definition : message
    }

    private var index: Int {
        choices.isEmpty ? 0 : Int(page.rounded().wrapped(in: Double(choices.count)))
    }

    private var pages: Bool { landed && choices.count > 1 }

    var body: some View {
        GeometryReader { geo in
            let bottom = geo.safeAreaInsets.bottom
            let room = geo.size.height + bottom - Self.inset * 2
            let pad = max(Self.inset, bottom - Self.inset)
            let width = geo.size.width - Self.inset * 2
            let cardHeight = (width - 32) * 1.4
            let now = landed || reduceMotion ? Self.found : Self.waiting
            let height = min(now.top + cardHeight * now.scale + now.gap + Self.button + pad, room)
            ZStack(alignment: .bottom) {
                StandInFog()
                    .opacity(open && !closing ? fogAmount : 0)
                    .animation(closing ? Self.fogLift : nil, value: closing)
                    .allowsHitTesting(!closing)
                    .contentShape(Rectangle())
                    .onTapGesture { stepBack() }
                    .accessibilityHidden(true)
                sheet(width: width, height: height, pad: pad, now: now)
                    .padding(.bottom, Self.inset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .sensoryFeedback(.success, trigger: adds)
        .sensoryFeedback(.selection, trigger: flips)
        .onChange(of: held) { _, now in
            if !now, pull != nil { letGo() }
        }
        .pageOverlay(item: rootPick) { pick in
            SearchWordStage(pick: pick, onAsk: nil, onDone: { rootPick = nil }, onOpen: onOpen.map { open in { word in
                close()
                open(word)
            } })
        }
        .onAppear(perform: appear)
        .task { await load() }
    }

    private func sheet(width: CGFloat, height: CGFloat, pad: CGFloat, now: Fit) -> some View {
        let cardWidth = width - 32
        let cardHeight = cardWidth * 1.4
        let center = now.top + cardHeight * now.scale / 2
        let fullCenter = Self.found.top + cardHeight * Self.found.scale / 2
        let foot = now.top + cardHeight * now.scale
        let below = height + 12 - now.top
        reach.travel = height + 48
        let shown = open && !closing
        return ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                bloomLight
                    .offset(y: (reduceMotion ? center : fullCenter) - Self.bloomSize / 2)
                card(width: cardWidth, height: cardHeight, scale: now.scale)
                    .rotationEffect(.degrees(risen || reduceMotion ? 0 : tilt))
                    .offset(y: center - cardHeight / 2 + (risen || reduceMotion ? 0 : below))
                    .opacity(reduceMotion && !risen ? 0 : 1)
                searching
                    .overlay {
                        if pages { title.fixedSize() }
                    }
                    .padding(.top, Self.labelTop)
            }
            .frame(width: width, height: height, alignment: .top)
            .clipped()
            .allowsHitTesting(!added)
            Self.shape
                .fill(Theme.sheet)
                .opacity(listOpen ? 0.6 : 0)
                .contentShape(Self.shape)
                .onTapGesture { shutList() }
                .allowsHitTesting(listOpen)
                .accessibilityHidden(true)
            Capsule()
                .fill(.tertiary)
                .frame(width: 36, height: 5)
                .padding(.top, 9.5)
                .accessibilityHidden(true)
            buttons(row: width - 32, room: height - pad - Self.button - 24)
                .padding(.horizontal, 16)
                .padding(.bottom, pad)
                .frame(width: width, height: height, alignment: .bottom)
        }
        .frame(width: width, height: height)
        .background(Theme.sheet, in: Self.shape)
        .offset(y: (shown || reduceMotion ? 0 : height + 48) + drag)
        .opacity(reduceMotion && !shown ? 0 : 1)
        .gesture(dragging(card: now.top...foot))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { stepBack() }
    }

    private func card(width: CGFloat, height: CGFloat, scale: CGFloat) -> some View {
        let face = ZStack {
            Theme.cardShape.fill(.white.opacity(0.045))
                .opacity(paper ? 0 : 1)
            ZStack {
                Theme.cardShape.fill(Theme.control)
                    .shadow(color: .black.opacity(0.45), radius: 3.5, y: 2)
                    .shadow(color: .black.opacity(0.35), radius: 28, y: 14)
                ZStack {
                    CardSurface()
                    Color.white.opacity(Self.lift)
                }
                .clipShape(Theme.cardShape)
            }
            .opacity(paper ? 1 : 0)
            Theme.cardShape.strokeBorder(.white.opacity(0.1), lineWidth: 1.5 / scale)
            CardFace(title: named, nameIn: titleIn, definition: meaning, definitionIn: linesIn == nil ? meaningIn : 1, surface: false,
                     linksRoot: !closing && !added && !pick.language.isForeign,
                     definitions: landed ? choices.map(\.definition) : [], definitionInk: .inkBody, page: page, track: track,
                     language: faceLanguage, linesIn: linesIn)
                .accessibilityHidden(true)
                .environment(\.openURL, OpenURLAction { url in
                    guard let word = RootWord.word(from: url) else { return .systemAction }
                    openRoot(word)
                    return .handled
                })
            if step != nil { lookUpText }
        }
        .overlay(alignment: .bottom) { foot }
        .frame(width: width, height: height)
        .contentShape(Theme.cardShape)
        .onTapGesture(perform: next)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([named, spoken, spokenFoot].compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint(cycles ? "Shows definition \((index + 1) % choices.count + 1) of \(choices.count)" : "")
        .accessibilityAddTraits(cycles ? .isButton : [])
        .accessibilityActions {
            if let root = shownRoot {
                Button("Look up \(root)") { openRoot(root) }
            }
        }
        .scaleEffect(scale)
        return TimelineView(.animation(paused: !swaying)) { ctx in
            face.rotationEffect(.degrees(sway(at: ctx.date)))
        }
    }

    private var lookUpText: some View {
        ZStack {
            CardFace(title: pick.title, nameIn: 0, definition: sentence, definitionIn: sentenceIn, surface: false, definitionInk: .inkBody)
                .opacity(1 - sentenceOut)
                .blur(radius: reduceMotion ? 0 : 4 * sentenceOut)
            TimelineView(.animation(paused: step != .looking || reduceMotion)) { ctx in
                Rectangle().fill(AIPacing.shimmer(since: ctx.date.timeIntervalSince(lookedAt),
                                                  base: Theme.aiShimmer, peak: Theme.aiShimmerPeak))
            }
            .mask { CardFace(title: pick.title, nameIn: 0, definition: LookUp.looking, surface: false, definitionInk: .white) }
            .opacity(lookingIn)
            .blur(radius: reduceMotion ? 0 : 4 * (1 - lookingIn))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var shownRoot: String? {
        guard let meaning, !closing, !added, !pick.language.isForeign else { return nil }
        let text = meaning.capitalizedFirst
        return RootWord.find(in: text, headword: headword).map { text[$0].lowercased() }
    }

    private func openRoot(_ word: String) {
        guard rootPick == nil, !closing else { return }
        flips += 1
        rootPick = SearchPick(text: word)
    }

    private var cycles: Bool { pages && !closing && !added && !listOpen }

    private var swaying: Bool { !reduceMotion && !closing && !settled }

    private func sway(at now: Date) -> Double {
        guard !reduceMotion else { return 0 }
        let t = now.timeIntervalSince(start)
        var live = smoothstep(0.55, 1.2, t)
        if let landedAt { live *= 1 - UnitCurve.strongEaseOut.value(at: min(1, max(0, now.timeIntervalSince(landedAt) / 0.5))) }
        return 1.1 * live * sin(2 * .pi * (t - 0.55) / 2.6)
    }

    @ViewBuilder private var foot: some View {
        if pick.asked != nil { closestLine } else { formLine }
    }

    private var closestLine: some View {
        Text(entry == nil ? "" : "closest to \(pick.text)")
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(.ink3)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: CardFace.flagSize)
            .padding(.leading, CardFace.flagInset + CardFace.flagSize + 12)
            .padding(.trailing, 28)
            .padding(.bottom, CardFace.flagInset)
            .opacity(footIn)
            .allowsHitTesting(false)
    }

    private var formLine: some View {
        HStack(spacing: 12) {
            if pages {
                SectionDots(titles: choices.indices.map { "Definition \($0 + 1)" }, current: index, quiet: .ink4) { _ in }
                    .padding(.leading, -7)
            }
            if let from = closest.map({ "closest to \($0)" }) ?? searched.map({ "from \($0)" }) {
                Text(from)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.ink3)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: pages ? .trailing : .center)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 22)
        .padding(.horizontal, 32)
        .padding(.bottom, 16)
        .opacity(footIn)
        .allowsHitTesting(false)
    }

    private var title: some View {
        Button(action: next) {
            Text("\(choices.count) definitions")
                .font(.headline)
                .foregroundStyle(.ink3)
                .frame(height: 44)
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .opacity(meaningIn)
        .blur(radius: reduceMotion ? 0 : 4 * (1 - meaningIn))
        .offset(y: reduceMotion ? 0 : 6 * (1 - meaningIn))
        .accessibilityHint("Shows the next definition")
    }

    private var searching: some View {
        TimelineView(.animation(paused: landed || reduceMotion)) { ctx in
            Text("Searching")
                .font(.headline)
                .foregroundStyle(AIPacing.shimmer(since: ctx.date.timeIntervalSince(start),
                                                  base: Theme.aiShimmer, peak: Theme.aiShimmerPeak))
        }
        .opacity(landed ? 0 : 1)
        .blur(radius: landed && !reduceMotion ? 4 : 0)
        .offset(y: landed && !reduceMotion ? -6 : 0)
        .animation(.strongEaseOut(0.25), value: landed)
        .accessibilityHidden(landed)
    }

    private var bloomLight: some View {
        RadialGradient(stops: [.init(color: .white, location: 0),
                               .init(color: .white.opacity(0.42), location: 0.3),
                               .init(color: .white.opacity(0), location: 0.66)],
                       center: .center, startRadius: 0, endRadius: Self.bloomSize / 2)
            .frame(width: Self.bloomSize, height: Self.bloomSize)
            .keyframeAnimator(initialValue: BloomLight(), trigger: bloom) { content, v in
                content.opacity(v.opacity).scaleEffect(v.scale)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0.14, duration: 0.14, timingCurve: .strongEaseOut)
                    LinearKeyframe(0, duration: 0.7, timingCurve: .strongEaseOut)
                }
                KeyframeTrack(\.scale) {
                    LinearKeyframe(1.2, duration: 0.8, timingCurve: .strongEaseOut)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func buttons(row: CGFloat, room: CGFloat) -> some View {
        let half = (row - 10) / 2
        let wide = max(half, row * Self.openShare)
        return HStack(spacing: 10) {
            Button(action: leading) {
                ZStack {
                    label(cancelIn) { Text("Cancel") }
                    label(lookUpIn) {
                        Label { Text("Look up") } icon: { Image(systemName: "magnifyingglass").fontWeight(Theme.glyphWeight) }
                    }
                    if onAsk != nil {
                        label(askIn) { Label { Text("Ask AI") } icon: { AISparkle(size: 20) } }
                    }
                }
                .font(.headline)
                .lineLimit(1)
                .foregroundStyle(.ink)
                .frame(maxWidth: .infinity)
                .frame(height: Self.button)
                .background(Theme.control, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))
            .accessibilityLabel(key.rawValue)
            .overlay {
                Capsule().fill(Theme.sheet)
                    .opacity(listOpen ? 0.6 : 0)
                    .allowsHitTesting(false)
            }
            .frame(width: listOpen && !reduceMotion ? row - 10 - wide : half)
            .allowsHitTesting(chosen == nil && !listOpen && (key == .cancel || settled))
            Group {
                if owned != nil, onOpen != nil {
                    Button(action: openOwned) {
                        capsule("Open", ink: Theme.page, fill: .ink) { Image(systemName: "arrow.up.forward") }
                    }
                    .buttonStyle(PressStyle(pressedScale: 0.97))
                    .accessibilityHint("Opens the word you saved")
                    .frame(width: half)
                } else if owned != nil {
                    capsule("Saved", ink: .ink3, fill: Color.ink.opacity(0.16)) { Image(systemName: "checkmark") }
                        .frame(width: half)
                } else {
                    AddKey(width: half, openWidth: wide, room: room, ready: addReady, added: added,
                           names: collections.map(\.name), open: $listOpen) { i in
                        add(to: i.map { collections[$0] })
                    }
                }
            }
            .allowsHitTesting(chosen == nil && (split || (step != nil && landed && owned != nil)))
        }
    }

    private func label(_ shown: Double, @ViewBuilder _ content: () -> some View) -> some View {
        content()
            .opacity(shown)
            .blur(radius: step == nil || reduceMotion ? 0 : 3 * (1 - shown))
    }

    private func change(to new: LeftKey, leave: Animation, enter: Animation) {
        guard new != key else { return }
        withAnimation(leave) { show(key, 0) }
        withAnimation(enter) { show(new, 1) }
        key = new
    }

    private func show(_ key: LeftKey, _ amount: Double) {
        switch key {
        case .cancel: cancelIn = amount
        case .lookUp: lookUpIn = amount
        case .ask: askIn = amount
        }
    }

    private var addReady: Bool { split && !senses.isEmpty }

    private func capsule(_ title: String, ink: Color, fill: Color, @ViewBuilder icon: () -> some View) -> some View {
        HStack(spacing: 8) {
            icon()
            Text(title)
        }
        .font(.headline)
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity)
        .frame(height: Self.button)
        .background(fill, in: Capsule())
        .contentShape(Capsule())
    }

    private var fogAmount: Double { 1 - min(1, max(0, drag) / reach.travel) }

    private func dragging(card: ClosedRange<CGFloat>) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($held) { _, on, _ in on = true }
            .onChanged { v in
                guard !closing else { return }
                if pull == nil { begin(v, card: card) }
                var still = Transaction()
                still.disablesAnimations = true
                switch pull {
                case .page:
                    withTransaction(still) { page = base - (v.translation.width - slack) / Self.pageWidth }
                case .sheet:
                    let y = v.translation.height
                    withTransaction(still) {
                        drag = y > 0 ? y : -2 * sqrt(-y)
                        pageCoverAmount?(fogAmount)
                    }
                case .none, .list: break
                }
            }
            .onEnded { v in
                let was = pull
                pull = nil
                guard !closing else { return }
                switch was {
                case .page: settlePage(v)
                case .sheet: settleSheet(v)
                case .none, .list: break
                }
            }
    }

    private func begin(_ v: DragGesture.Value, card: ClosedRange<CGFloat>) {
        if listOpen {
            pull = .list
            shutList()
        } else if cycles, card.contains(v.startLocation.y), abs(v.translation.width) > abs(v.translation.height) {
            pull = .page
            base = track.page
            slack = v.translation.width
        } else {
            pull = .sheet
        }
    }

    private func settlePage(_ v: DragGesture.Value) {
        let here = base.rounded()
        let moved = -(v.translation.width - slack + v.velocity.width * 0.18) / Self.pageWidth
        let goal = if abs(moved) <= 0.3 { here }
            else if moved > 0 { (base + 0.3).rounded(.down) + 1 }
            else { (base - 0.3).rounded(.up) - 1 }
        turn(to: goal, from: here, speed: -v.velocity.width / Self.pageWidth)
    }

    private func settleSheet(_ v: DragGesture.Value) {
        if v.translation.height > 110 || v.predictedEndTranslation.height > 260 {
            close(speed: max(0, v.velocity.height))
        } else {
            withAnimation(.spring(duration: 0.3, bounce: 0)) {
                drag = 0
                pageCoverAmount?(1)
            }
        }
    }

    private func letGo() {
        pull = nil
        guard !closing else { return }
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            page = page.rounded()
            drag = 0
            pageCoverAmount?(1)
        }
    }

    private func turn(to goal: Double, from here: Double, speed: Double? = nil) {
        if goal != here { flips += 1 }
        let left = goal - page
        let motion: Animation = if reduceMotion { .strongEaseOut(0.2) }
            else if let speed, abs(left) > 0.01 {
                .interpolatingSpring(Spring(duration: 0.3, bounce: 0), initialVelocity: min(15, max(-15, speed / left)))
            } else { .drawer(0.3) }
        withAnimation(motion) { page = goal }
    }

    private func next() {
        guard cycles else { return }
        let here = page.rounded()
        turn(to: here + 1, from: here)
    }

    private func shutList() {
        withAnimation(AddKey.toggle(false, reduceMotion: reduceMotion)) { listOpen = false }
    }

    private func stepBack() {
        if listOpen { shutList() } else { close() }
    }

    private func appear() {
        start = .now
        #if DEBUG
        HitchMonitor.shared.trace(3.5)
        #endif
        withAnimation(reduceMotion ? .strongEaseOut(0.3) : .drawerOpen) {
            open = true
            pageCover?(.standard)
        }
        withAnimation(reduceMotion ? .strongEaseOut(0.3).delay(0.1) : .spring(duration: 0.75, bounce: 0.12).delay(0.14)) {
            risen = true
        }
    }

    private func load() async {
        guard !pick.missing else { return owned = mine(pick.text) }
        if let side = pick.asked {
            await loadClosest(foreign: side == .lower)
        } else if pick.language.isForeign {
            await loadForeign()
        } else {
            await loadEnglish()
        }
        await land()
    }

    private func loadForeign() async {
        do {
            let found = try await Wiktionary.known(pick.text, in: pick.language)
            guard let entry = ForeignEntry(found, word: pick.text, language: pick.language,
                                           article: pick.article, english: pick.english, hint: pick.hint) else {
                message = found == nil ? LookUp.missing : LookUp.none
                return
            }
            show(entry)
        } catch {
            message = LookUp.message(for: error)
        }
    }

    private func loadClosest(foreign: Bool) async {
        do {
            guard let explainer = Engine.forClosestWord() else { throw ExplainerError.unavailable("No AI") }
            let found = try await ClosestWord.find(pick.text, foreign: foreign, in: pick.language, ask: explainer) {
                try await Wiktionary.known($0, in: pick.language)
            }
            await rest()
            guard !Task.isCancelled, !closing else { return }
            guard let found else {
                message = ClosestWord.none
                return
            }
            withAnimation(.strongEaseOut(Self.titleOut)) { titleIn = 0 }
            try? await Task.sleep(for: .seconds(Self.titleOut))
            guard !Task.isCancelled, !closing else { return }
            faceLanguage = pick.language
            show(found)
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.strongEaseOut(0.45)) { titleIn = 1 }
        } catch {
            message = ClosestWord.message(for: error)
        }
    }

    private func show(_ entry: ForeignEntry) {
        self.entry = entry
        headword = entry.headword
        article = entry.article
        details = entry.details
        senses = entry.senses
        choices = [entry.lead]
        let mine = WordKey.key(entry.headword, pick.language)
        owned = saved.first { $0.key == mine && $0.means(entry.lead.definition) }
    }

    private func loadEnglish() async {
        do {
            let entry = try await Wiktionary.resolve(pick.text, in: pick.language)
            show(entry)
            owned = mine(entry.headword)
            if choices.isEmpty { step = .offered }
        } catch Wiktionary.LookupError.notFound {
            step = .offered
            owned = mine(pick.text)
        } catch {
            sentence = LookUp.message(for: error)
            step = .failed
        }
    }

    private func show(_ entry: WordLookup) {
        searched = entry.searched
        details = entry.details
        headword = entry.headword
        senses = entry.senses
        choices = ranked(entry)
    }

    private func ranked(_ entry: WordLookup) -> [Sense] {
        SenseRanker.different(entry.senses, tags: entry.details?.senseTags, headword: entry.headword, limit: Self.mostChoices)
    }

    private func mine(_ headword: String) -> Word? {
        saved.first { $0.key == WordKey.key(headword, pick.language) }
    }

    private func lookUp() {
        let confirmed = step == .offered
        guard confirmed || step == .failed, !closing else { return }
        step = .looking
        lookedAt = .now
        withAnimation(.strongEaseOut(0.16)) { sentenceOut = 1 }
        withAnimation(.strongEaseOut(0.28).delay(0.08)) { lookingIn = 1 }
        change(to: .cancel, leave: .strongEaseOut(0.16), enter: .strongEaseOut(0.28).delay(0.08))
        search = Task {
            let reply = await reply(confirmed: confirmed)
            let left = Self.lookTime - Date.now.timeIntervalSince(lookedAt)
            if left > 0 { try? await Task.sleep(for: .seconds(left)) }
            guard !Task.isCancelled, !closing else { return }
            switch reply {
            case .success(let found?): await arrive(found)
            case .success(nil): fail(LookUp.none, again: false)
            case .failure(let error): fail(LookUp.message(for: error), again: true)
            }
        }
    }

    private func reply(confirmed: Bool) async -> Result<WordLookup?, Error> {
        do {
            if !confirmed, let found = try await Wiktionary.known(pick.text, in: pick.language), !ranked(found).isEmpty {
                return .success(found)
            }
            return .success(try await LookUp.find(pick.text, ask: Engine.forClosestWord(), guesses: LookUp.guesses(for: pick.text)) {
                guard let found = try await Wiktionary.known($0, in: pick.language), !ranked(found).isEmpty else { return nil }
                return found
            })
        } catch {
            return .failure(error)
        }
    }

    private func arrive(_ found: WordLookup) async {
        let renamed = !LookUp.same(found.headword, pick.text)
        withAnimation(.strongEaseOut(0.16)) { lookingIn = 0 }
        if renamed {
            withAnimation(.strongEaseOut(Self.titleOut)) { titleIn = 0 }
            try? await Task.sleep(for: .seconds(Self.titleOut))
            guard !Task.isCancelled, !closing else { return }
        }
        show(found)
        closest = renamed && found.searched.map { LookUp.same($0, pick.text) } != true ? pick.text : nil
        step = .found
        settled = false
        linesIn = reduceMotion ? nil : 0
        try? await Task.sleep(for: .milliseconds(20))
        guard !Task.isCancelled, !closing else { return }
        if renamed { withAnimation(.strongEaseOut(0.45)) { titleIn = 1 } }
        if !reduceMotion { withAnimation(.linear(duration: LinesIn.length)) { linesIn = LinesIn.length } }
        withAnimation(.strongEaseOut(0.4).delay(0.2)) { meaningIn = 1 }
        withAnimation(.strongEaseOut(0.3).delay(0.26)) { footIn = 1 }
        withAnimation(.strongEaseOut(0.35).delay(0.2)) {
            split = true
            owned = mine(found.headword)
        }
        change(to: asks ? .ask : .cancel, leave: .strongEaseOut(0.16).delay(0.17), enter: .strongEaseOut(0.35).delay(0.2))
        AccessibilityNotification.Announcement([named, meaning, spokenFoot].compactMap { $0 }.joined(separator: ". ")).post()
        try? await Task.sleep(for: .seconds(LinesIn.length))
        settled = true
        linesIn = nil
    }

    private func fail(_ text: String, again: Bool) {
        sentence = text
        step = .failed
        withAnimation(.strongEaseOut(0.16)) { lookingIn = 0 }
        withAnimation(.strongEaseOut(0.28).delay(0.08)) { sentenceOut = 0 }
        if again { change(to: .lookUp, leave: .strongEaseOut(0.16), enter: .strongEaseOut(0.28).delay(0.08)) }
        AccessibilityNotification.Announcement(text).post()
    }

    private func rest() async {
        let left = Self.minimumWait - Date.now.timeIntervalSince(start)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
    }

    private func landQuietly() async {
        let left = Self.sheetTime - Date.now.timeIntervalSince(start)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
        guard !Task.isCancelled, !closing else { return }
        landedAt = .now
        withAnimation(.spring(duration: 0.5, bounce: 0)) { landed = true }
        withAnimation(.strongEaseOut(0.45)) { paper = true }
        withAnimation(.strongEaseOut(0.4).delay(0.12)) {
            if step == nil { meaningIn = 1 } else { sentenceIn = 1 }
        }
        if step != nil { change(to: .lookUp, leave: .strongEaseOut(0.16), enter: .strongEaseOut(0.28).delay(0.08)) }
        try? await Task.sleep(for: .seconds(0.6))
        settled = true
    }

    private func land() async {
        guard !choices.isEmpty else { return await landQuietly() }
        await rest()
        guard !Task.isCancelled, !closing else { return }
        landedAt = .now
        withAnimation(.spring(duration: 0.5, bounce: 0.1)) { landed = true }
        withAnimation(.strongEaseOut(0.45)) { paper = true }
        if !reduceMotion { bloom += 1 }
        withAnimation(.strongEaseOut(0.4).delay(0.2)) { meaningIn = 1 }
        withAnimation(.strongEaseOut(0.3).delay(0.26)) { footIn = 1 }
        withAnimation(.strongEaseOut(0.35).delay(0.2)) { split = true }
        if asks { change(to: .ask, leave: .strongEaseOut(0.35).delay(0.2), enter: .strongEaseOut(0.35).delay(0.2)) }
        try? await Task.sleep(for: .seconds(0.6))
        settled = true
    }

    private func leading() {
        if key == .lookUp { return lookUp() }
        if step == .looking, Date.now.timeIntervalSince(lookedAt) < Self.keyTime { return }
        if key == .ask, let onAsk {
            chosen = .ask
            onAsk(SearchPick(text: headword, language: pick.language, article: article))
        }
        close()
    }

    private func close(speed: CGFloat = 0) {
        guard !closing else { return }
        search?.cancel()
        if listOpen { shutList() }
        #if DEBUG
        HitchMonitor.shared.trace(1.2)
        #endif
        let left = max(1, reach.travel - drag)
        let motion: Animation = reduceMotion ? .strongEaseOut(0.25)
            : speed > 0 ? .interpolatingSpring(Spring(duration: 0.4, bounce: 0), initialVelocity: speed / left)
            : .drawerClose
        withAnimation(motion) {
            closing = true
            drag = 0
        }
        withAnimation(Self.fogLift) { pageCover?(nil) }
        Task {
            try? await Task.sleep(for: .seconds(0.4))
            onDone()
            if opens, let owned { onOpen?(owned) }
        }
    }

    private func openOwned() {
        guard !closing else { return }
        opens = true
        close()
    }

    private func add(to collection: WordCollection?) {
        guard !senses.isEmpty, !closing, !added else { return }
        let leading = choices.indices.contains(index) && index > 0 ? choices[index] : nil
        guard let (word, undo) = entry.map({ Word.keep($0, in: context) })
            ?? Word.save(headword, senses: senses, details: details, leading: leading, in: context) else { return }
        let before = word.collections
        if let collection, !before.contains(where: { $0 === collection }) { word.collections.append(collection) }
        try? context.save()
        adds += 1
        onAdded(word)
        Toaster.shared.added(word, to: collection?.name, after: Self.noticeDelay, in: context) { [onUndone] in
            word.collections = before
            undo()
            onUndone()
        }
        withAnimation(reduceMotion ? .strongEaseOut(0.2) : .spring(duration: 0.3, bounce: 0)) { added = true }
        withAnimation(AddKey.toggle(false, reduceMotion: reduceMotion).delay(0.1)) { listOpen = false }
        chosen = .add
        Task {
            try? await Task.sleep(for: .seconds(0.5))
            close()
        }
    }
}

private enum Choice { case ask, add }

private enum LookUpStep { case offered, looking, found, failed }

private enum LeftKey: String { case cancel = "Cancel", lookUp = "Look up", ask = "Ask AI" }

private enum Pull { case page, sheet, list }

private struct Fit {
    let top: CGFloat
    let gap: CGFloat
    let scale: CGFloat
}

private final class Reach {
    var travel: CGFloat = 600
}

private struct BloomLight {
    var opacity = 0.0
    var scale: CGFloat = 0.5
}

private func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let u = min(1, max(0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)
}
