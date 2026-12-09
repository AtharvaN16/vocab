import SwiftUI
import SwiftData

struct SearchPick: Identifiable, Equatable {
    var text: String
    var note: String?
    var id: String { text }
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
    @FocusState private var focused: Bool
    @State private var lastSubmit = Date.distantPast
    @State private var explicitAsk = false
    @State private var dictation = Dictation()
    @State private var dictationBase = ""
    @State private var dictating = false
    @State private var longAsk = false
    @State private var closingNow = false
    @State private var focusTicket = 0
    @Environment(\.islandClosing) private var islandClosing
    private static var keyboardWarm = false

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
                if mode == .search { results.transition(.opacity.animation(.strongEaseOut(0.15))) }
            }
            .opacity(Double(1 - park))
            .allowsHitTesting(park < 0.5)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .bottom) {
            keyRow
                .padding(cornerInset)
                .opacity(Double(1 - park))
                .allowsHitTesting(park < 0.5)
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
        .task {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-demoAsk") { mode = .ask }
            if let i = args.firstIndex(of: "-demoQuery"), i + 1 < args.count { query = args[i + 1] }
            #endif
            await focusWhenSettled()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoModes") {
                for _ in 0..<6 {
                    try? await Task.sleep(for: .seconds(1.6))
                    select(mode == .search ? .ask : .search)
                }
            }
            #endif
        }
        .onChange(of: trimmed.count, initial: true) { _, n in
            longAsk = n > 40 || (longAsk && n > 30)
        }
        .onChange(of: dictation.transcript) { _, t in
            guard dictating else { return }
            query = dictationBase.isEmpty ? t : dictationBase + " " + t
        }
        .onChange(of: mode) { stopDictation() }
        .onChange(of: islandClosing) { _, closing in
            closingNow = closing
            if !closing, !parked { Task { await focusWhenSettled() } }
        }
        .onDisappear { stopDictation() }
        .onChange(of: pick) { _, p in
            if p == nil, !parked { focused = true }
        }
        .onChange(of: parked) { _, isParked in
            if isParked {
                stopDictation()
                focused = false
                if explicitAsk {
                    explicitAsk = false
                } else if !trimmed.isEmpty, trimmed != question {
                    remember(trimmed)
                    question = trimmed
                }
                clearBox()
            } else {
                focused = true
            }
        }
        .onChange(of: askRequest) { _, request in
            guard let request else { return }
            askRequest = nil
            select(.ask)
            ask(request)
        }
        .task(id: SuggestionKey(text: trimmed, mode: mode)) {
            let q = trimmed
            guard mode == .search, !q.isEmpty, !q.contains(" ") else {
                suggestions = []
                suggestionsFor = q
                return
            }
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let found = (try? await Wiktionary.suggestions(for: q)) ?? []
            guard !Task.isCancelled else { return }
            suggestions = found
            suggestionsFor = q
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
                    ForEach(SearchMode.allCases) { m in tab(m) }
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
        TextField("", text: $query, prompt: Text(mode.prompt).foregroundStyle(.ink4), axis: .vertical)
            .focused($focused)
            .font(.system(size: long ? 22 : 30, weight: .bold))
            .tracking(-0.2)
            .foregroundStyle(.ink)
            .lineLimit(1...6)
            .textInputAutocapitalization(mode == .search ? .never : .sentences)
            .autocorrectionDisabled(mode == .search)
            .submitLabel(mode == .search ? .search : .send)
            .onSubmit(submit)
            .onChange(of: query) { _, q in
                guard q.contains("\n") else { return }
                query = q.replacingOccurrences(of: "\n", with: "")
                submit()
            }
            .padding(.top, 30)
            .padding(.leading, 26)
            .padding(.trailing, mode == .ask ? 26 + 44 : 26)
            .transaction(value: long) { $0.animation = nil }
            .accessibilityLabel(mode.prompt)
    }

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

    private var savedMatches: [(text: String, place: String)] {
        let q = trimmed.lowercased()
        guard mode == .search, !q.isEmpty, !q.contains(" ") else { return [] }
        let hits = words.filter { $0.text.lowercased().hasPrefix(q) }
            .sorted { $0.text.count < $1.text.count }
            .prefix(Self.maxSaved)
        return hits.map { ($0.text, place(of: $0)) }
    }

    private func place(of word: Word) -> String {
        let named = word.collections.filter { !$0.isFavorites }.sorted { $0.order < $1.order }
        if let first = named.first { return first.name }
        if let fav = word.collections.first(where: \.isFavorites) { return fav.name }
        return "In deck"
    }

    private var dictionaryMatches: [String] {
        let q = trimmed.lowercased()
        guard !q.isEmpty, !q.contains(" ") else { return [] }
        let fresh = suggestionsFor == trimmed
        let saved = Set(words.map { $0.text.lowercased() })
        return Array(suggestions
            .filter { fresh || $0.lowercased().hasPrefix(q) }
            .filter { !saved.contains($0.lowercased()) }
            .prefix(Self.maxSuggestions))
    }

    private var noMatch: Bool {
        !trimmed.isEmpty && !trimmed.contains(" ") && suggestionsFor == trimmed
            && suggestions.isEmpty && savedMatches.isEmpty
    }

    private var phrase: Bool { mode == .search && trimmed.contains(" ") }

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
                if phrase {
                    Button {
                        let q = trimmed
                        select(.ask)
                        ask(q)
                    } label: {
                        HStack(spacing: 10) {
                            AISparkle(size: 16, tint: .ink4)
                            Text("Ask AI about this")
                                .font(.system(size: 17))
                                .foregroundStyle(.ink2)
                            Spacer(minLength: 0)
                        }
                        .frame(height: Self.rowHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle(pressedScale: 0.98))
                    .transition(.resultRow)
                }
                ForEach(saved, id: \.text) { s in
                    row(s.text, place: s.place).transition(.resultRow)
                }
                ForEach(dictionary, id: \.self) { w in
                    row(w, place: nil).transition(.resultRow)
                }
            }
            .animation(reduceMotion ? nil : .strongEaseOut(0.2), value: saved.map(\.text) + dictionary + (phrase ? [" "] : []))
            .padding(.horizontal, 26)
            .padding(.top, 22)
            .padding(.bottom, 28 + 44)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.never)
        .mask(BottomFade())
    }

    private func row(_ text: String, place: String?) -> some View {
        Button { place == nil ? open(text) : openWord(text) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(text)
                    .font(place == nil ? .system(size: 17) : .system(size: 18, weight: .semibold))
                    .foregroundStyle(.ink2)
                    .lineLimit(1)
                    .truncationMode(.middle)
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
        .zoomSource(place == nil ? nil : "search:" + text, in: zoom)
        .accessibilityLabel(place.map { "\(text), in \($0)" } ?? text)
    }

    private var sendReady: Bool { mode == .ask && !trimmed.isEmpty }

    private var keyRow: some View {
        let left = (sendReady && !dictation.isRecording) || parked
        return ZStack {
            dictationError(left: left)
                .animation(nil, value: left)
                .frame(maxWidth: .infinity, alignment: .leading)
            if left {
                sendButton
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .transition(.sendKey(reduceMotion: reduceMotion))
            }
            if reduceMotion {
                micButton
                    .frame(maxWidth: .infinity, alignment: left ? .leading : .trailing)
                    .id(left)
                    .transition(.opacity)
            } else {
                micButton
                    .frame(maxWidth: .infinity, alignment: left ? .leading : .trailing)
            }
        }
        .animation(park > 0.5 ? nil : reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.28), value: left)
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
                .foregroundStyle(Color.black)
                .frame(width: 44, height: 44)
                .background(Color.ink, in: Circle())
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
                .padding(.leading, left ? 44 + 12 : 0)
                .padding(.trailing, 44 + 12)
                .transition(.blurFade.animation(.strongEaseOut(0.15)))
        }
    }

    private func toggleDictation() {
        if dictation.isRecording { stopDictation(); return }
        dictationBase = trimmed
        dictating = true
        Task { await dictation.start() }
    }

    private func stopDictation() {
        dictating = false
        dictation.stop()
    }


    private func focusWhenSettled() async {
        focusTicket += 1
        let ticket = focusTicket
        let settled = geometry?.hasIsland == true ? 420 : 320
        let lead = reduceMotion ? 0 : Self.keyboardWarm ? settled : 450
        try? await Task.sleep(for: .milliseconds(lead))
        guard ticket == focusTicket, !closingNow, !parked else { return }
        focused = true
        Self.keyboardWarm = true
    }

    private func select(_ m: SearchMode) {
        if parked { parked = false }
        guard m != mode else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.2)) { mode = m }
    }

    private func submit() {
        guard Date.now.timeIntervalSince(lastSubmit) > 0.4 else { return }
        lastSubmit = .now
        let t = trimmed
        guard !t.isEmpty else { return }
        if mode == .ask { ask(t); return }
        let saved = savedMatches.map(\.text)
        let all = saved + dictionaryMatches
        let target = all.first { $0.lowercased() == t.lowercased() } ?? all.first ?? t
        saved.contains(target) ? openWord(target) : open(target)
    }

    private func open(_ word: String) {
        remember(word)
        focused = false
        clearBox()
        pick = SearchPick(text: word)
    }

    private func openWord(_ word: String) {
        guard let openSaved else { return open(word) }
        remember(word)
        focused = false
        openSaved(word)
    }

    private func ask(_ raw: String) {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        stopDictation()
        focused = false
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
        focused = false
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

private struct BottomFade: View {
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
                        MicWaveShape(progress: 0).stroke(style: Self.stroke).opacity(listening ? 0 : 1)
                        MicWaveShape(progress: 1).stroke(style: Self.stroke).opacity(listening ? 1 : 0)
                    }
                } else {
                    MicWaveShape(progress: listening ? 1 : 0,
                                 levels: Self.levels(at: context.date, loudness: CGFloat(dictation.level)))
                        .stroke(style: Self.stroke)
                }
            }
            .frame(width: Self.size, height: Self.size)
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

        for side: CGFloat in [-1, 1] {
            let mirror = { (p: CGPoint) in side < 0 ? p : CGPoint(x: 24 - p.x, y: p.y) }
            stroke(Self.outerCup.map(mirror), into: line(12 + side * 8, half(3.5, side < 0 ? 0 : 4)))
            stroke(Self.innerCup.map(mirror), into: line(12 + side * 4, half(6, side < 0 ? 1 : 3)))
        }
        stroke(Self.stem, into: line(12, center * 0.5))
        return path
    }
}
