import SwiftUI
import SwiftData

struct SearchPick: Identifiable, Equatable {
    var text: String
    var note: String?
    var language: Language = .english
    var article: String?
    var english: String?
    var hint: String?
    var asked: Half?
    var missing = false
    var id: String { WordKey.token(text, language) }
    var title: String { Article.join(article, text) }
}

enum SearchMode: String, CaseIterable, Identifiable {
    case search, ask
    var id: String { rawValue }
    var title: String { self == .search ? "Search" : "Ask AI" }
    var prompt: String { self == .search ? "Search a word" : "Ask anything…" }
}

enum SearchTabStyle: String {
    case separate, pill, pillWide, pillCentered, text
}

struct SearchView: View {
    var onClose: () -> Void
    @Binding var pick: SearchPick?
    @Binding var question: String?
    @Binding var parked: Bool
    @Binding var askRequest: String?
    var openSaved: ((String) -> Void)? = nil
    var zoom: Namespace.ID? = nil

    @Query private var words: [Word]
    @AppStorage("recentSearches") private var recentRaw = ""
    @AppStorage("searchTabStyle") private var tabStyleRaw = SearchTabStyle.separate.rawValue
    @Environment(\.islandGeometry) private var geometry
    @Environment(\.islandPark) private var park
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabs

    @State private var mode: SearchMode = .search
    @State private var query = ""
    @State private var suggestions: [String] = []
    @State private var suggestionsFor = ""
    @State private var lacking: String?
    @FocusState private var focus: Half?
    @State private var lower = ""
    @State private var side: Half = .upper
    @State private var answer: HalfAnswer?
    @State private var miss: String?
    @State private var wanted: Wanted?
    @State private var entry: ForeignEntry?
    @State private var adds = 0
    @State private var ownedBefore = 0
    @State private var clearing: Task<Void, Never>?
    @Environment(\.modelContext) private var context
    @State private var lowerReady = false
    @State private var joining = false
    @State private var lastSubmit = Date.distantPast
    @State private var explicitAsk = false
    @State private var dictation = Dictation()
    @State private var dictationBase = ""
    @State private var dictating = false
    @State private var longAsk = false
    @State private var closingNow = false
    @State private var focusTicket = 0
    @Environment(\.islandClosing) private var islandClosing
    @Environment(Halves.self) private var halves

    private static let maxSuggestions = 3
    private static let maxSaved = 4
    private static let rowHeight: CGFloat = 38
    private let cornerInset: CGFloat = 20

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var recents: [String] { recentRaw.split(separator: "\n").map(String.init) }
    private var long: Bool { mode == .ask && longAsk }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Group {
                fieldScroller
                    .modifier(Ramp(t: halves.listing ? 1 : 0, from: 0, to: 0.16, falling: true))
                    .modifier(UpperPlace(split: halves.apart ? 1 : 0, shift: upperShift, stepped: reduceMotion))
                if mode == .search, !halves.apart { results.transition(rowsFade) }
            }
            .opacity(parked ? 0 : Double(1 - park))
            .animation(.strongEaseOut(0.18), value: parked)
            .allowsHitTesting(park < 0.5)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(alignment: .topLeading) { if halves.apart { upperTouch } }
        .overlay(alignment: .topLeading) { if halves.apart { upperHalf } }
        .overlay(alignment: .topLeading) { if lowerReady { lowerHalf } }
        .overlay(alignment: .bottom) {
            keyRow
                .padding(cornerInset)
                .opacity(parked ? 0 : Double(1 - park))
                .animation(.strongEaseOut(0.18), value: parked)
                .allowsHitTesting(park < 0.5)
        }
        .overlay {
            if halves.listing {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { halves.list(false, reduceMotion: reduceMotion) }
                    .padding(.bottom, -HalfLayout.labelRow)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topLeading) {
            if lowerReady, let geometry {
                Healed(halves: halves) { heal in
                    LanguageList(halves: halves, geometry: geometry, split: halves.apart ? 1 : 0,
                                 list: halves.listing ? 1 : 0, heal: heal, reduceMotion: reduceMotion, pick: choose)
                }
            }
        }
        .overlay {
            if parked {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { parked = false }
                    .accessibilityLabel("Back to search")
                    .accessibilityAddTraits(.isButton)
            }
        }
        .onAppear {
            halves.asking = mode == .ask
            halves.add = add
            if halves.split { lowerReady = true }
        }
        .onChange(of: focus) { _, half in
            guard let half, half != side, halves.apart else { return }
            stopDictation()
            side = half
            query = ""
            lower = ""
        }
        .onChange(of: typing) { old, new in
            startOver(old, new)
            forget()
            halves.list(false, reduceMotion: reduceMotion)
        }
        .sensoryFeedback(.success, trigger: adds)
        .task(id: typing) { await translate() }
        .task {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-demoAsk") { mode = .ask }
            if let i = args.firstIndex(of: "-demoQuery"), i + 1 < args.count { query = args[i + 1] }
            #endif
            await focusWhenSettled(settle: false)
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            lowerReady = true
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoModes") {
                for _ in 0..<6 {
                    try? await Task.sleep(for: .seconds(1.6))
                    HitchMonitor.shared.trace(0.6)
                    select(mode == .search ? .ask : .search)
                }
            }
            if ProcessInfo.processInfo.arguments.contains("-demoHalves") {
                for _ in 0..<6 {
                    try? await Task.sleep(for: .seconds(1.6))
                    HitchMonitor.shared.trace(0.6)
                    toggleHalves()
                }
            }
            #endif
        }
        .onChange(of: trimmed.count, initial: true) { _, n in
            longAsk = n > 40 || (longAsk && n > 30)
        }
        .onChange(of: dictation.transcript) { _, t in
            guard dictating else { return }
            let said = dictationBase.isEmpty ? t : dictationBase + " " + t
            if halves.apart, side == .lower { lower = said } else { query = said }
        }
        .onChange(of: dictation.error) { _, error in
            if let error, halves.apart { Toaster.shared.show(.failed(error)) }
        }
        .onChange(of: mode) { stopDictation() }
        .onChange(of: islandClosing) { _, closing in
            closingNow = closing
            if !closing, !parked { Task { await focusWhenSettled(settle: true) } }
        }
        .onDisappear {
            stopDictation()
            halves.keep = .empty
        }
        .onChange(of: pick) { old, p in
            if p == nil, old?.asked != nil, words.count > ownedBefore {
                query = ""
                lower = ""
            }
            if p == nil, !parked { focus = side }
        }
        .onChange(of: parked) { _, isParked in
            if isParked {
                stopDictation()
                focus = nil
                if explicitAsk {
                    explicitAsk = false
                } else if !trimmed.isEmpty, trimmed != question {
                    remember(trimmed)
                    question = trimmed
                }
                clearBox()
            } else if !islandClosing {
                focus = .upper
            }
        }
        .onChange(of: askRequest) { _, request in
            guard let request else { return }
            askRequest = nil
            if request.isEmpty {
                query = ""
                lower = ""
            }
            select(.ask)
            ask(request)
        }
        .task(id: SuggestionKey(text: trimmed, mode: mode, apart: halves.apart)) {
            let q = trimmed
            guard mode == .search, !q.isEmpty, !q.contains(" ") else {
                suggestions = []
                suggestionsFor = q
                return
            }
            guard !halves.apart else { return }
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            async let lacks = Wiktionary.lacks(q)
            let found = (try? await Wiktionary.suggestions(for: q)) ?? []
            guard !Task.isCancelled else { return }
            let kept = dictionaryMatches.filter(found.contains)
            suggestions = kept + found.filter { !kept.contains($0) }
            suggestionsFor = q
            if await lacks, !Task.isCancelled { lacking = q }
        }
    }

    private var header: some View {
        HStack(spacing: 2) {
            switch tabStyle {
            case .pillCentered:
                Color.clear.frame(width: 44, height: 44)
                pillTabs(wide: false).frame(maxWidth: .infinity)
            case .pillWide:
                pillTabs(wide: true).padding(.trailing, 6)
            case .pill:
                pillTabs(wide: false).frame(maxWidth: .infinity, alignment: .leading)
            case .separate:
                EqualWidthHStack(spacing: 4) {
                    ForEach(SearchMode.allCases) { m in
                        tab(m)
                            .modifier(Ramp(t: m == .ask && halves.apart ? 1 : 0, from: 0, to: 0.5, falling: true, blur: 6))
                            .allowsHitTesting(m == .search || !halves.apart)
                            .accessibilityHidden(m == .ask && halves.apart)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .text:
                HStack(spacing: 18) {
                    ForEach(SearchMode.allCases) { m in tab(m) }
                }
                .padding(.leading, tabStyle == .text ? 10 : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Color.clear
                .frame(width: IslandGeometry.headerHeight, height: IslandGeometry.headerHeight)
                .accessibilityHidden(true)
        }
        .modifier(Hushed(halves: halves))
        .frame(height: IslandGeometry.headerHeight)
        .padding(.top, geometry?.contentTop ?? 12)
        .padding(.horizontal, IslandGeometry.edgeInset)
    }

    private var tabStyle: SearchTabStyle { SearchTabStyle(rawValue: tabStyleRaw) ?? .separate }

    private func tab(_ m: SearchMode) -> some View {
        let on = m == mode
        let shape = RoundedRectangle(cornerRadius: IslandGeometry.bottomRadius - 12, style: .continuous)
        let text = tabStyle == .text
        return Button { select(m) } label: {
            HStack(spacing: 7) {
                if !text { tabIcon(m, on: on) }
                Text(m.title)
                    .font(.system(size: text ? 22 : 19, weight: .semibold))
                    .tracking(-0.2)
            }
                .foregroundStyle(on ? Color.ink : Color.ink5)
                .padding(.horizontal, text ? 0 : 16)
                .frame(maxWidth: text ? nil : .infinity)
                .frame(height: IslandGeometry.headerHeight)
                .background {
                    if on && !text {
                        shape.fill(Theme.row)
                            .matched("tab", in: tabs, !reduceMotion)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private func tabIcon(_ m: SearchMode, on: Bool) -> some View {
        switch m {
        case .search:
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .semibold))
        case .ask:
            AISparkle(size: 16, tint: on ? .ink : .ink5)
        }
    }

    private func pillTabs(wide: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(SearchMode.allCases) { m in
                let on = m == mode
                Button { select(m) } label: {
                    Text(m.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(on ? Color.ink : Color.ink4)
                        .padding(.horizontal, wide ? 0 : 18)
                        .frame(maxWidth: wide ? .infinity : nil)
                        .frame(height: IslandGeometry.headerHeight - 8)
                        .background {
                            if on {
                                Capsule().fill(Theme.cardControl)
                                    .matched("pill", in: tabs, !reduceMotion)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle(pressedScale: 0.97))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.row, in: Capsule())
    }

    private var field: some View {
        TextField("", text: $query, axis: .vertical)
            .focused($focus, equals: .upper)
            .font(.system(size: long ? 22 : halves.apart ? fit(query) : 30, weight: .bold))
            .tracking(-0.2)
            .foregroundStyle(.ink)
            .lineLimit(halves.apart ? 1...3 : 1...6)
            .textInputAutocapitalization(mode == .search ? .never : .sentences)
            .autocorrectionDisabled(mode == .search)
            .submitLabel(mode == .search ? .search : .send)
            .onSubmit(submit)
            .onChange(of: query) { _, q in
                guard q.contains("\n") else { return }
                query = q.replacingOccurrences(of: "\n", with: "")
                submit()
            }
            .background(alignment: .topLeading) {
                if query.isEmpty {
                    Text(mode.prompt)
                        .font(.system(size: 30, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(.ink4)
                        .fixedSize()
                        .offset(y: halves.apart && !reduceMotion ? -upperShift : 0)
                        .modifier(Ramp(t: halves.apart ? 1 : 0, from: 0, to: 0.28, falling: true))
                        .accessibilityHidden(true)
                }
            }
            .padding(.top, 30)
            .padding(.leading, 26)
            .padding(.trailing, mode == .ask ? 26 + 44 : 26)
            .transaction(value: long) { $0.animation = nil }
            .accessibilityLabel(halves.apart ? "English word" : mode.prompt)
    }

    private var upperShift: CGFloat { (geometry?.boxTop ?? 68) + HalfLayout.textTop - (geometry?.contentTop ?? 12) - IslandGeometry.headerHeight - 30 }

    private var typed: String { side == .lower && halves.apart ? lower : query }
    private var typing: TypingKey {
        TypingKey(text: typed.trimmingCharacters(in: .whitespacesAndNewlines), side: side,
                  language: halves.language, apart: halves.apart)
    }

    private func fit(_ text: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: 30, weight: .bold)
        let width = (text as NSString).size(withAttributes: [.font: font, .kern: -0.2]).width
        let room = (geometry?.open.width ?? 359) - 2 * Self.textInset - 4
        return width > room ? max(20, 30 * room / width) : 30
    }

    private var upperTouch: some View {
        Color.clear
            .frame(height: halfHeight)
            .contentShape(Rectangle())
            .onTapGesture { focus = .upper }
            .padding(.top, geometry?.boxTop ?? 68)
            .accessibilityHidden(true)
    }

    private var halfHeight: CGFloat { geometry.map { HalfLayout(geometry: $0, split: 1).half } ?? 140 }

    private var upperHalf: some View {
        ZStack(alignment: .topLeading) {
            HalfLabel(language: .english)
                .foregroundStyle(.ink3)
                .padding(.leading, Self.textInset)
                .accessibilityHidden(true)
            if side == .lower { reply(answer?.english, label: "English") }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: halfHeight, alignment: .topLeading)
        .modifier(Ramp(t: halves.listing ? 1 : 0, from: 0, to: 0.7, falling: true))
        .padding(.top, geometry?.boxTop ?? 68)
        .transition(.modifier(active: UpperArrival(halves: halves, split: 0), identity: UpperArrival(halves: halves, split: 1)))
        .allowsHitTesting(answer != nil && side == .lower)
    }

    @ViewBuilder private var lowerHalf: some View {
        if let geometry {
            let list: CGFloat = halves.listing ? 1 : 0
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { focus = .lower }
                    .accessibilityHidden(true)
                TextField("", text: $lower, axis: .vertical)
                    .focused($focus, equals: .lower)
                    .font(.system(size: fit(lower), weight: .bold))
                    .tracking(-0.2)
                    .foregroundStyle(.ink)
                    .lineLimit(1...3)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit(lookUp)
                    .onChange(of: lower) { _, t in
                        guard t.contains("\n") else { return }
                        lower = t.replacingOccurrences(of: "\n", with: "")
                        lookUp()
                    }
                    .padding(.horizontal, Self.textInset)
                    .padding(.top, HalfLayout.textTop)
                    .accessibilityLabel("\(halves.language.name) word")
                    .allowsHitTesting(answer == nil)
                if side == .upper { reply(answer?.foreign.title, label: halves.language.name) }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: halfHeight, alignment: .topLeading)
            .modifier(Ramp(t: list, from: 0, to: 0.16, falling: true))
            .modifier(HealedModifier(halves: halves) { SplitFade(split: halves.apart ? 1 : 0, heal: $0) })
            .modifier(HealedModifier(halves: halves) {
                LowerPlace(geometry: geometry, split: halves.apart ? 1 : 0, list: list, heal: $0, stepped: reduceMotion)
            })
            .allowsHitTesting(halves.apart && !halves.listing)
            .accessibilityHidden(!halves.apart || halves.listing)
        }
    }

    private func reply(_ text: String?, label: String) -> some View {
        ZStack(alignment: .topLeading) {
            if let text {
                Button(action: lookUp) {
                    Text(text)
                        .font(.system(size: fit(text), weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(.ink)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, Self.textInset)
                        .padding(.top, HalfLayout.textTop)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(pressedScale: 0.97, anchor: .leading))
                .accessibilityLabel("\(label): \(text)")
                .zoomSource(kept.map { "search:" + $0.token }, in: zoom)
                .accessibilityHint(halves.keep == .saved ? "Opens the word" : "Opens the card")
                .id(text)
                .transition(.asymmetric(insertion: HalfFade.soft(reduceMotion).animation(.strongEaseOut(0.25)),
                                        removal: .opacity.animation(.strongEaseOut(0.12))))
            } else if let miss {
                Text(miss)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.ink4)
                    .frame(height: Self.rowHeight)
                    .padding(.leading, Self.textInset)
                    .padding(.top, HalfLayout.textTop - 1)
                    .transition(.opacity.animation(.strongEaseOut(0.15)))
            }
        }
    }

    private func toggleHalves() {
        stopDictation()
        halves.list(false, reduceMotion: reduceMotion)
        let on = !halves.split
        gather()
        focus = .upper
        guard on, !lowerReady else { return part(on) }
        lowerReady = true
        Task { part(on) }
    }

    private var rowsFade: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.strongEaseOut(0.18).delay(joining ? 0.12 : 0)),
                    removal: .opacity.animation(.strongEaseOut(0.1)))
    }

    private func part(_ on: Bool) {
        joining = !on
        halves.move(apart: on, reduceMotion: reduceMotion) {
            halves.split = on
            guard !on else { return }
            clearing?.cancel()
            forget()
        }
    }

    private func forget() {
        wanted = nil
        answer = nil
        entry = nil
        miss = nil
        halves.keep = .empty
    }

    private func gather() {
        guard side == .lower else { return }
        query = answer?.search ?? ""
        lower = ""
        side = .upper
    }

    private func choose(_ language: Language) {
        if language != halves.language {
            gather()
            halves.language = language
            focus = .upper
        }
        halves.list(false, reduceMotion: reduceMotion)
    }

    private func translate() async {
        let key = typing
        guard key.apart, !key.text.isEmpty else { return }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        do {
            let found = key.side == .upper
                ? try await Wiktionary.answer(english: key.text, in: key.language)
                : try await Wiktionary.answer(foreign: key.text, in: key.language)
            guard !Task.isCancelled, key == typing else { return }
            guard let found else {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled, key == typing else { return }
                miss = "No dictionary match"
                if Engine.forClosestWord() != nil { halves.keep = .ask }
                return
            }
            answer = found
            if wanted == .card { return lookUp() }
            let looked = try? await Wiktionary.resolve(found.foreign.word, in: found.language)
            guard !Task.isCancelled, key == typing else { return }
            entry = ForeignEntry(looked, word: found.foreign.word, language: found.language,
                                 article: found.foreign.article, english: found.english)
            guard let entry else { return }
            halves.keep = kept == nil ? .ready : .saved
            if wanted == .add { add() }
        } catch {
            guard !Task.isCancelled, key == typing else { return }
            miss = AskFailure(error) == .offline ? "No connection" : "The dictionary did not answer"
        }
    }

    private var kept: Word? {
        guard let entry else { return nil }
        let mine = WordKey.key(entry.headword, entry.language)
        return words.first { $0.key == mine && $0.means(entry.lead.definition) }
    }

    private func lookUp() {
        stopDictation()
        halves.list(false, reduceMotion: reduceMotion)
        guard halves.apart, pick == nil else { return }
        if halves.keep == .saved, let kept { return openWord(kept.token) }
        guard let answer else {
            wanted = typing.text.isEmpty || miss != nil ? nil : .card
            return
        }
        wanted = nil
        remember(answer.foreign.title)
        focus = nil
        let opened = SearchPick(text: answer.foreign.word, language: answer.language,
                                article: answer.foreign.article, english: answer.english)
        pick = opened
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard pick == opened else { return }
            query = ""
            lower = ""
        }
    }

    private func add() {
        stopDictation()
        halves.list(false, reduceMotion: reduceMotion)
        if halves.keep == .saved { return lookUp() }
        if halves.keep == .ask { return askClosest() }
        guard halves.apart, pick == nil, halves.keep == .empty || halves.keep == .ready else { return }
        guard let entry, let answer else {
            wanted = typing.text.isEmpty || miss != nil ? nil : .add
            return
        }
        wanted = nil
        guard let (word, undo) = Word.keep(entry, in: context) else {
            halves.keep = .saved
            return
        }
        try? context.save()
        remember(answer.foreign.title)
        adds += 1
        halves.keep = .added
        clearing?.cancel()
        clearing = Task {
            try? await Task.sleep(for: .seconds(Self.addedHold))
            guard !Task.isCancelled else { return }
            query = ""
            lower = ""
        }
        announce(word, undo: undo)
    }

    private func askClosest() {
        guard halves.apart, pick == nil, !typing.text.isEmpty else { return }
        ownedBefore = words.count
        focus = nil
        pick = SearchPick(text: typing.text, language: halves.language, asked: side)
    }

    private func announce(_ word: Word, undo: @escaping () -> Void) {
        Toaster.shared.added(word, after: Self.addedHold, in: context, undo: undo)
    }

    private func startOver(_ old: TypingKey, _ new: TypingKey) {
        guard halves.keep == .added else { return }
        clearing?.cancel()
        guard old.side == new.side, new.text.count > old.text.count, new.text.hasPrefix(old.text) else { return }
        let rest = new.text.dropFirst(old.text.count).trimmingCharacters(in: .whitespaces)
        if side == .lower { lower = rest } else { query = rest }
    }

    private static let addedHold = 1.0

    private static let textInset: CGFloat = 26

    private var fieldScroller: some View {
        let ask = mode == .ask
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    field
                    Color.clear.frame(height: 0).id(Self.fieldEnd)
                }
            }
            .onChange(of: query) {
                guard mode == .ask else { return }
                proxy.scrollTo(Self.fieldEnd, anchor: .bottom)
            }
        }
        .scrollDisabled(!ask)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .contentMargins(.bottom, ask ? cornerInset + 44 + Self.fieldBottomFade : 0, for: .scrollContent)
        .fixedSize(horizontal: false, vertical: !ask)
        .mask(FieldFade(top: ask ? Self.fieldTopFade : 0, bottom: ask ? Self.fieldBottomFade : 0,
                        clear: ask ? cornerInset + 44 : 0))
        .transaction(value: mode) { $0.animation = nil }
    }

    private static let fieldEnd = "fieldEnd"
    private static let fieldTopFade: CGFloat = 30
    private static let fieldBottomFade: CGFloat = 28

    private struct SavedHit: Identifiable {
        let id: String
        let text: String
        let title: String
        let language: Language
        let place: String
    }

    private var savedMatches: [SavedHit] {
        let q = Wiktionary.folded(trimmed)
        guard mode == .search, !q.isEmpty, !q.contains(" ") else { return [] }
        let hits = words.filter { Wiktionary.folded($0.text).hasPrefix(q) }
            .sorted { $0.text.count < $1.text.count }
            .prefix(Self.maxSaved)
        return hits.map { SavedHit(id: $0.token, text: $0.text, title: $0.title, language: $0.language, place: place(of: $0)) }
    }

    private func place(of word: Word) -> String {
        let named = word.collections.filter { !$0.isFavorites }.sorted { $0.order < $1.order }
        if let first = named.first { return first.name }
        if let fav = word.collections.first(where: \.isFavorites) { return fav.name }
        return word.language.isForeign ? word.language.deckName : "In deck"
    }

    private var dictionaryMatches: [String] {
        let q = trimmed.lowercased()
        guard !q.isEmpty, !q.contains(" ") else { return [] }
        let fresh = suggestionsFor == trimmed
        let saved = Set(words.map(\.key))
        return Array(suggestions
            .filter { fresh || $0.lowercased().hasPrefix(q) }
            .filter { !saved.contains($0.lowercased()) }
            .prefix(Self.maxSuggestions))
    }

    private var noMatch: Bool {
        !trimmed.isEmpty && !trimmed.contains(" ") && suggestionsFor == trimmed
            && suggestions.isEmpty && savedMatches.isEmpty
    }

    private var results: some View {
        let dictionary = dictionaryMatches, saved = savedMatches
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if noMatch {
                    Text("No dictionary match")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.ink4)
                        .frame(height: Self.rowHeight, alignment: .leading)
                        .transition(.resultRow)
                }
                ForEach(saved) { s in
                    row(s.title, saved: s).transition(.resultRow)
                }
                ForEach(dictionary, id: \.self) { w in
                    row(w, saved: nil).transition(.resultRow)
                }
            }
            .animation(reduceMotion ? nil : .strongEaseOut(0.2), value: saved.map(\.id) + dictionary)
            .padding(.horizontal, 26)
            .padding(.top, 22)
            .padding(.bottom, 28 + 44)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.never)
        .mask(BottomFade())
    }

    private func row(_ text: String, saved: SavedHit?) -> some View {
        let place = saved?.place
        return Button { if let saved { openWord(saved.id) } else { open(text) } } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(text)
                    .font(place == nil ? .system(size: 17) : .system(size: 18, weight: .semibold))
                    .foregroundStyle(.ink2)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let saved, saved.language.isForeign {
                    FlagMark(language: saved.language, size: 18)
                        .alignmentGuide(.firstTextBaseline) { $0.height * 0.84 }
                        .padding(.leading, -4)
                }
                Spacer(minLength: 0)
                if let place {
                    Text(place)
                        .font(.system(size: 14))
                        .foregroundStyle(.ink4)
                        .lineLimit(1)
                        .frame(maxWidth: 110, alignment: .trailing)
                }
            }
            .frame(height: Self.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(pressedScale: 0.98))
        .zoomSource(saved.map { "search:" + $0.id }, in: zoom)
        .accessibilityLabel(place.map { "\(text), in \($0)" } ?? text)
    }

    private var sendReady: Bool { mode == .ask && !trimmed.isEmpty }

    private var keyRow: some View {
        let left = (sendReady && !dictation.isRecording) || parked
        return ZStack {
            if !halves.apart {
                dictationError(left: left)
                    .animation(nil, value: left)
                    .padding(.leading, mode == .search ? 44 + 12 : 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            translateKey
                .modifier(KeyDrop(apart: halves.apart, geometry: geometry, outward: -1, reduceMotion: reduceMotion))
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.strongEaseOut(0.15)) {
                    $0.modifier(SoftIn(shown: mode == .search, blur: reduceMotion ? 0 : 8))
                }
                .allowsHitTesting(mode == .search)
                .accessibilityHidden(mode != .search)
            if left {
                sendButton
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .transition(.sendKey(reduceMotion: reduceMotion))
            }
            if reduceMotion {
                micButton
                    .offset(x: left ? -Self.micShift : 0)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .id(left)
                    .transition(.opacity)
                    .modifier(KeyDrop(apart: halves.apart, geometry: geometry, outward: 1, reduceMotion: true))
            } else {
                micButton
                    .offset(x: left ? -Self.micShift : 0)
                    .modifier(KeyDrop(apart: halves.apart, geometry: geometry, outward: 1, reduceMotion: false))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .modifier(Hushed(halves: halves))
        .animation(park > 0.5 ? nil : reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.28), value: left)
    }

    private static let micShift: CGFloat = 44 + 12

    private var translateKey: some View {
        let on = halves.split
        return Button(action: toggleHalves) {
            Text(verbatim: "あ")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(on ? Color.black : Color.ink)
                .frame(width: HalfLayout.key, height: HalfLayout.key)
                .background(on ? Color.ink : Theme.control, in: Circle())
                .transaction { $0.animation = nil }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Translate")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var micButton: some View {
        let on = dictation.isRecording
        return Button(action: toggleDictation) {
            MicWaveGlyph(dictation: dictation, reduceMotion: reduceMotion)
                .foregroundStyle(on ? Color.black : Color.ink)
                .frame(width: 44, height: 44)
                .background(on ? Color.ink : Theme.control, in: Circle())
                .animation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3), value: on)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(on ? "Stop dictation" : "Dictate")
    }

    private var sendButton: some View {
        Button { ask(trimmed) } label: {
            Image(systemName: "arrow.up")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.aiKeyInk)
                .frame(width: 44, height: 44)
                .background(Theme.aiKey, in: Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Ask")
    }

    @ViewBuilder private func dictationError(left: Bool) -> some View {
        if let error = dictation.error {
            Text(error)
                .font(.footnote)
                .foregroundStyle(.ink4)
                .lineLimit(2)
                .padding(.trailing, left ? 44 + 12 + Self.micShift : 44 + 12)
                .transition(.blurFade.animation(.strongEaseOut(0.15)))
        }
    }

    private func toggleDictation() {
        if dictation.isRecording { stopDictation(); return }
        halves.list(false, reduceMotion: reduceMotion)
        dictationBase = typing.text
        dictating = true
        let language = halves.apart && side == .lower ? halves.language : .english
        Task { await dictation.start(in: language, punctuated: !halves.apart) }
    }

    private func stopDictation() {
        dictating = false
        dictation.stop()
    }


    private func focusWhenSettled(settle: Bool) async {
        focusTicket += 1
        let ticket = focusTicket
        let settled = geometry?.hasIsland == true ? 420 : 320
        let faded = 250
        let wait = settle ? (reduceMotion ? faded : settled) : KeyboardWarmth.warm ? 0 : (reduceMotion ? faded : 450)
        if wait > 0 { try? await Task.sleep(for: .milliseconds(wait)) }
        guard ticket == focusTicket, !closingNow, !parked else { return }
        focus = side
    }

    private func select(_ m: SearchMode) {
        if parked { parked = false }
        guard m != mode else { return }
        halves.list(false, reduceMotion: reduceMotion)
        if side == .lower {
            gather()
            focus = .upper
        }
        if halves.split {
            halves.move(apart: m == .search, reduceMotion: reduceMotion) { halves.asking = m == .ask }
        } else {
            halves.asking = m == .ask
        }
        joining = false
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.2)) { mode = m }
    }

    private func submit() {
        if halves.apart { return lookUp() }
        guard Date.now.timeIntervalSince(lastSubmit) > 0.4 else { return }
        lastSubmit = .now
        let t = trimmed
        guard !t.isEmpty else { return }
        if mode == .ask { ask(t); return }
        let saved = savedMatches, dictionary = dictionaryMatches
        func same(_ s: String) -> Bool { s.lowercased() == t.lowercased() }
        if let hit = saved.first(where: { same($0.text) && !$0.language.isForeign }) { return openWord(hit.id) }
        if let hit = dictionary.first(where: same) { return open(hit) }
        if let hit = saved.first(where: { same($0.text) }) ?? saved.first { return openWord(hit.id) }
        open(dictionary.first ?? t)
    }

    private func open(_ word: String) {
        remember(word)
        focus = nil
        clearBox()
        pick = SearchPick(text: word, missing: word == lacking)
    }

    private func openWord(_ token: String) {
        guard let openSaved else { return open(WordKey.title(ofToken: token)) }
        remember(WordKey.title(ofToken: token))
        focus = nil
        openSaved(token)
    }

    private func ask(_ raw: String) {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        stopDictation()
        focus = nil
        if !q.isEmpty {
            remember(q)
            question = q
            clearBox()
            if !parked { explicitAsk = true }
        }
        parked = true
    }

    private func clearBox() {
        query = ""
        Task { @MainActor in query = "" }
    }

    private func close() {
        focus = nil
        onClose()
    }

    private func remember(_ entry: String) {
        let list = [entry] + recents.filter { $0.lowercased() != entry.lowercased() }
        recentRaw = list.prefix(30).joined(separator: "\n")
    }
}

private struct SuggestionKey: Equatable {
    var text: String
    var mode: SearchMode
    var apart: Bool
}

private enum Wanted { case card, add }

private struct TypingKey: Equatable {
    var text: String
    var side: Half
    var language: Language
    var apart: Bool
}

private struct KeyDrop: ViewModifier {
    let apart: Bool
    let geometry: IslandGeometry?
    let outward: CGFloat
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let placed = content.offset(x: apart ? 8 * outward : 0, y: apart ? geometry.map(HalfLayout.keyDrop) ?? 0 : 0)
        if reduceMotion {
            placed.id(apart).transition(.opacity)
        } else {
            placed
        }
    }
}

private struct SoftIn: ViewModifier {
    let shown: Bool
    let blur: CGFloat

    func body(content: Content) -> some View {
        content.opacity(shown ? 1 : 0).blur(radius: shown ? 0 : blur)
    }
}

private enum HalfFade {
    static func soft(_ reduceMotion: Bool) -> AnyTransition {
        .modifier(active: SoftIn(shown: false, blur: reduceMotion ? 0 : 8), identity: SoftIn(shown: true, blur: 0))
    }
}

private struct FieldFade: View {
    var top: CGFloat
    var bottom: CGFloat
    var clear: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(stops: Self.stops(rising: true), startPoint: .top, endPoint: .bottom)
                .frame(height: top)
            Color.black
            LinearGradient(stops: Self.stops(rising: false), startPoint: .top, endPoint: .bottom)
                .frame(height: bottom)
            Color.clear.frame(height: clear)
        }
    }

    private static func stops(rising: Bool) -> [Gradient.Stop] {
        (0...10).map { k in
            let t = Double(k) / 10, x = rising ? t : 1 - t
            return Gradient.Stop(color: .black.opacity(pow(x * x * (3 - 2 * x), 1.6)), location: t)
        }
    }
}

struct BottomFade: View {
    var body: some View {
        VStack(spacing: 0) {
            Color.black
            LinearGradient(stops: (0...8).map { k in
                let t = Double(k) / 8, s = 1 - t
                return Gradient.Stop(color: .black.opacity(s * s * (3 - 2 * s)), location: t)
            }, startPoint: .top, endPoint: .bottom)
            .frame(height: 28)
        }
    }
}

private extension View {
    @ViewBuilder func zoomSource(_ id: String?, in ns: Namespace.ID?) -> some View {
        if let id, let ns { matchedTransitionSource(id: id, in: ns) } else { self }
    }

    @ViewBuilder func matched(_ id: String, in ns: Namespace.ID, _ on: Bool) -> some View {
        if on { matchedGeometryEffect(id: id, in: ns) } else { self }
    }
}

private struct EqualWidthHStack: Layout {
    var spacing: CGFloat

    private func cell(_ subviews: Subviews) -> CGSize {
        subviews.reduce(.zero) { size, view in
            let ideal = view.sizeThatFits(.unspecified)
            return CGSize(width: max(size.width, ideal.width), height: max(size.height, ideal.height))
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let c = cell(subviews)
        let n = CGFloat(subviews.count)
        return CGSize(width: c.width * n + spacing * max(0, n - 1), height: c.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let c = cell(subviews)
        for (i, view) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(i) * (c.width + spacing)
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(c))
        }
    }
}

private extension AnyTransition {
    static var resultRow: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.strongEaseOut(0.15)),
                    removal: .opacity.animation(.strongEaseOut(0.12)))
    }
}

private struct SendKeyIn: ViewModifier {
    let shown: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 4)
            .scaleEffect(shown || reduceMotion ? 1 : 0.95)
    }
}

private extension AnyTransition {
    static func sendKey(reduceMotion: Bool) -> AnyTransition {
        let pop: AnyTransition = .modifier(active: SendKeyIn(shown: false, reduceMotion: reduceMotion),
                                           identity: SendKeyIn(shown: true, reduceMotion: reduceMotion))
        return .asymmetric(
            insertion: pop.animation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3).delay(0.06)),
            removal: pop.animation(reduceMotion ? .easeOut(duration: 0.12) : .strongEaseOut(0.12)))
    }
}

private struct MicWaveGlyph: View {
    var dictation: Dictation
    var reduceMotion: Bool

    var body: some View {
        let listening = dictation.isRecording
        TimelineView(.animation(paused: !listening || reduceMotion)) { context in
            Group {
                if reduceMotion {
                    ZStack {
                        Self.glyph(MicWaveShape(progress: 0)).opacity(listening ? 0 : 1)
                        Self.glyph(MicWaveShape(progress: 1)).opacity(listening ? 1 : 0)
                    }
                } else {
                    Self.glyph(MicWaveShape(progress: listening ? 1 : 0,
                                            levels: Self.levels(at: context.date, loudness: CGFloat(dictation.level))))
                }
            }
            .frame(width: Self.size, height: Self.size)
        }
    }

    private static func glyph(_ shape: MicWaveShape) -> some View {
        var capsule = shape
        capsule.capsuleOnly = true
        return ZStack {
            shape.stroke(style: stroke)
            capsule.fill()
        }
    }

    private static func levels(at date: Date, loudness: CGFloat) -> [CGFloat] {
        let time = date.timeIntervalSinceReferenceDate
        return zip(speeds, phases).map { speed, phase in
            let jitter = 0.8 + 0.2 * CGFloat(sin(time * speed + phase))
            return 0.3 + 0.7 * min(1, loudness * jitter)
        }
    }

    private static let speeds: [Double] = [5.1, 6.3, 4.4, 5.7, 6.9]
    private static let phases: [Double] = [0, 1.3, 2.1, 0.7, 2.8]
    private static let size: CGFloat = 22
    private static let stroke = StrokeStyle(lineWidth: 2.2 * size / MicWaveShape.grid,
                                            lineCap: .round, lineJoin: .round)
}

nonisolated private struct MicWaveShape: Shape {
    var progress: CGFloat
    var levels: [CGFloat] = [1, 1, 1, 1, 1]
    var capsuleOnly = false
    static let grid: CGFloat = 24

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    private static let outerCup = [CGPoint(x: 5.5, y: 10.5), CGPoint(x: 5.5, y: 12.45),
                                   CGPoint(x: 6.225, y: 14.2), CGPoint(x: 7.4, y: 15.46)]
    private static let innerCup = [CGPoint(x: 7.4, y: 15.46), CGPoint(x: 8.575, y: 16.725),
                                   CGPoint(x: 10.2, y: 17.5), CGPoint(x: 12, y: 17.5)]
    private static let stem = [CGPoint(x: 12, y: 17.5), CGPoint(x: 12, y: 18.83),
                               CGPoint(x: 12, y: 20.17), CGPoint(x: 12, y: 21.5)]

    func path(in rect: CGRect) -> Path {
        let t = progress
        let k = rect.width / Self.grid
        func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * k, y: rect.minY + y * k) }
        func mix(_ a: CGPoint, _ b: CGPoint) -> CGPoint { place(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t) }
        func half(_ base: CGFloat, _ bar: Int) -> CGFloat { base * (1 + (levels[bar] - 1) * t) }
        func line(_ x: CGFloat, _ h: CGFloat) -> [CGPoint] {
            (0...3).map { CGPoint(x: x, y: 12 - h + 2 * h * CGFloat($0) / 3) }
        }

        var path = Path()
        func stroke(_ from: [CGPoint], into to: [CGPoint]) {
            path.move(to: mix(from[0], to[0]))
            path.addCurve(to: mix(from[3], to[3]), control1: mix(from[1], to[1]), control2: mix(from[2], to[2]))
        }

        let center = half(8.5, 2)
        let width = max(0.01, 7 * (1 - t))
        let top = 2.5 + (12 - center - 2.5) * t
        let bottom = 13.5 + (12 + center - 13.5) * t
        path.addRoundedRect(in: CGRect(origin: place(12 - width / 2, top),
                                       size: CGSize(width: width * k, height: (bottom - top) * k)),
                            cornerSize: CGSize(width: width / 2 * k, height: width / 2 * k))
        if capsuleOnly { return path }

        for side: CGFloat in [-1, 1] {
            let mirror = { (p: CGPoint) in side < 0 ? p : CGPoint(x: 24 - p.x, y: p.y) }
            stroke(Self.outerCup.map(mirror), into: line(12 + side * 8, half(3.5, side < 0 ? 0 : 4)))
            stroke(Self.innerCup.map(mirror), into: line(12 + side * 4, half(6, side < 0 ? 1 : 3)))
        }
        stroke(Self.stem, into: line(12, center * 0.5))
        return path
    }
}
