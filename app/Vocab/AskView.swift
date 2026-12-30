import SwiftUI
import SwiftData

struct AskView: View {
    let word: Word?
    var subject: String? = nil
    var onPull: ((CGFloat) -> Void)? = nil
    var onPullEnd: ((_ translation: CGFloat, _ velocity: CGFloat) -> Void)? = nil
    var onClose: (() -> Void)? = nil
    var revealed = true
    var opening: String? = nil
    var onPick: ((SearchPick) -> Void)? = nil
    var warm = false
    var clearBackground = false
    var onThinking: ((Bool) -> Void)? = nil
    var onDictation: ((Dictation?) -> Void)? = nil
    var onSettled: ((Bool) -> Void)? = nil
    var onAddKey: (() -> Void)? = nil
    var onFocus: ((Bool) -> Void)? = nil
    var minimumWait = 0.0
    var underlap: CGFloat = 0
    var underEdge: CGFloat = 0
    var lesson = false
    var topic = ""

    @AppStorage("engine") private var engineRaw = Engine.automatic.rawValue
    @AppStorage(AIConfig.providerKey) private var aiProvider = Provider.openai.rawValue
    @AppStorage(AIConfig.revisionKey) private var aiRevision = 0

    @State private var question = ""
    @State private var asked: String?
    @State private var tokens: [RevealToken] = []
    @State private var revealEnd = Date.distantPast
    @State private var error: String?
    @State private var exiting = false
    @State private var keyboardHidesPresets = false
    @State private var sendingFromKeyboard = false
    @State private var tapped: String?
    @State private var contentOut = false
    @State private var followUpsLeaving = false
    @State private var waiting = false
    @State private var answering = false
    @State private var failure: AskFailure?
    @State private var revealing = false
    @State private var stale = false
    @State private var askCount = 0
    @State private var pillStates: [String: PillState] = [:]
    @State private var page = PageAnswer()
    @State private var pageBase = 0
    private var toaster: Toaster { .shared }
    @Environment(\.modelContext) private var context
    @State private var job: GenerateJob?
    @State private var landedCount = 0
    @Query private var deck: [Word]
    @State private var showSuggestions = false
    @State private var presetsIn = 0
    @State private var arrival: Task<Void, Never>?
    @State private var choreo: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var task: Task<Void, Never>?
    @FocusState private var focused: Bool

    @State private var atTop = true
    @State private var scrollSpot = ScrollPosition()
    @State private var composerEdge = ComposerEdge()
    @State private var composerFrame: CGRect = .zero
    @State private var fieldWidth: CGFloat = 0
    @State private var fieldSize: CGFloat = AskView.fieldSizes[0]
    @State private var fieldOverflows = false
    @State private var pulling: Bool?
    @State private var deckTexts = DeckTexts()

    private static let wordPresets = [
        "How would I use it in conversation?",
        "How is it different from its closest synonyms?",
        "Give me three sentences that use it well.",
        "Quiz me on it.",
    ]
    private static let openPresets = [
        "A word for someone who never gives up",
        "A more vivid way to say \u{201C}very tired\u{201D}",
        "Words for the smell after rain",
        "How do I sound confident without bragging?",
    ]
    private static let wordFollowUps = [
        "How would I use it in conversation?",
        "How is it different from its closest synonyms?",
        "Give me synonyms for it.",
        "Give me three sentences that use it well.",
        "Quiz me on it.",
        "Where does it come from?",
    ]
    private static let refinements = ["More literary", "One word only", "Less harsh", "More formal"]
    private static let subjectPresets = [
        "How would I use %@ in conversation?",
        "How is %@ different from its closest synonyms?",
        "Give me three sentences that use %@ well.",
        "Where does %@ come from?",
    ]
    private var presets: [String] {
        if word != nil { return Self.wordPresets }
        if subject != nil { return Self.subjectPresets.map { $0.replacingOccurrences(of: "%@", with: "it") } }
        return Self.openPresets
    }

    private var subjectTitle: String? { subject.map(WordKey.title(ofToken:)) }
    private var language: Language { word?.language ?? subject.map(WordKey.language(ofToken:)) ?? .english }
    private var pillLanguage: Language { page.origin == nil ? language : .english }

    private func spelledOut(_ q: String) -> String {
        guard let subject = subjectTitle,
              let i = presets.firstIndex(of: q), i < Self.subjectPresets.count else { return q }
        return Self.subjectPresets[i].replacingOccurrences(of: "%@", with: "\u{201C}\(subject)\u{201D}")
    }

    @State private var askedOpening: String?
    @State private var answerText = ""
    @State private var isFind = false
    @State private var candidates: [FindWordPrompt.Candidate] = []
    @State private var arrivalBase = 0

    private var followUps: [String] {
        if word != nil {
            let pool = Self.wordFollowUps
            let at = pool.firstIndex { $0 == asked } ?? -1
            return (1...3).map { pool[(at + $0 + pool.count) % pool.count] }
        }
        if isFind { return Self.refinements }
        if subject != nil { return presets.filter { spelledOut($0) != asked } }
        return []
    }

    @State private var dictation = Dictation()
    @State private var dictationBase = ""

    private var engine: Engine { Engine(rawValue: engineRaw) ?? .automatic }

    private var explainer: any Explainer {
        _ = (aiProvider, aiRevision)
        return Engine.resolve(engine)
    }

    private var modelName: String {
        let name = switch explainer {
        case is AppleExplainer: "Apple Intelligence"
        case let cloud as CloudExplainer: cloud.shortModel
        default: "Dictionary"
        }
        return engine == .automatic ? "\(name) (auto)" : name
    }

    private static let underFade: CGFloat = 40
    private static let failScheme = "vocab-ask"
    private static let space = "askPanel"
    private static let fogLead: CGFloat = 252
    private static let fogBlur: Float = 1.84
    private static let fogClear: CGFloat = 170
    private static let fogReach: CGFloat = 4
    private static let fieldSizes: [CGFloat] = [22, 20, 18]
    private static let fieldLines = 4
    #if DEBUG
    private static let composerCases = [
        "Hi",
        "Is it too formal for a text message?",
        "so I was wondering if I could use it when I talk to my manager about the project that is running late and everyone is a bit worried but I still think it will work out in the end",
        "Here’s the sentence from my essay:\n“Despite the setbacks, the committee remained sanguine about the proposal, though several members privately doubted the timeline.”\nDoes sanguine fit there, or is optimistic better?",
        "Is this usage right? https://www.merriam-webster.com/dictionary/sanguine#:~:text=confident%20and%20hopeful%20especially%20in%20a%20bad%20situation",
        "Is “sanguine” like आशावादी or متفائل? 🤔🙂 And lạc quan in Vietnamese, same nuance?",
        "I’m writing a cover letter for a policy research role and keep reaching for the same words. In the second paragraph I say the team stayed hopeful about a project that was behind schedule, then later that I feel positive about the organisation’s direction, and in the closing I say I’m optimistic about contributing. Could sanguine replace any of these without sounding stiff or like I swallowed a thesaurus, and which one would it suit best? Also, is there a risk the hiring manager reads it as the older meaning, ruddy or bloody, and is there a more natural word I should use in the other two places so the letter doesn’t repeat itself?",
    ]
    #endif

    private static let fieldLimit = 500
    private static let fieldFade: CGFloat = 14

    private static func lineCount(_ text: String, size: CGFloat, width: CGFloat) -> Int {
        let storage = NSTextStorage(string: text.hasSuffix("\n") ? text + " " : text,
                                    attributes: [.font: UIFont.systemFont(ofSize: size, weight: .semibold)])
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 5
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        var lines = 0
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, _, _ in lines += 1 }
        return lines
    }

    private static func fitted(_ text: String, width: CGFloat) -> (size: CGFloat, overflows: Bool) {
        guard width > 0, !text.isEmpty else { return (fieldSizes[0], false) }
        for size in fieldSizes where lineCount(text, size: size, width: width) <= fieldLines {
            return (size, false)
        }
        return (fieldSizes[fieldSizes.count - 1], true)
    }

    private var fogBlurRange: (start: Float, end: Float, limit: Float) {
        guard composerFrame.height > 0 else { return (0, 0, 0) }
        let top = Float(composerFrame.minY - Self.fogLead)
        return (top + 70, top + 310, Float(composerFrame.maxY + 80))
    }

    private func failureLine(_ failure: AskFailure) -> some View {
        let (lead, act, tail) = failure.copy(canAddKey: onAddKey != nil)
        var link = AttributedString(act ?? "")
        link.link = URL(string: "\(Self.failScheme)://\(failure == .noKey ? "key" : "retry")")
        let parts = [Text(verbatim: lead).foregroundStyle(.ink5)]
            + (act == nil ? [] : [Text(link).customAttribute(DashedRun()), Text(verbatim: tail).foregroundStyle(.ink5)])
        let line = parts.dropFirst().reduce(parts[0]) { Text("\($0)\($1)") }
        return line
            .font(.system(size: 20, weight: .medium))
            .tint(.inkAction)
            .textRenderer(InlineActions())
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == Self.failScheme else { return .systemAction }
                if url.host() == "key" { onAddKey?() } else if let asked { ask(asked) }
                return .handled
            })
            .accessibilityAction(named: act ?? "") { if failure == .noKey { onAddKey?() } else if let asked { ask(asked) } }
    }

    private var thinking: Bool { answering && !revealing && candidates.isEmpty && page.isEmpty && error == nil }

    private var canSend: Bool { !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var typing: Bool { canSend }

    private static func whole(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX.rounded(), y: r.minY.rounded(), width: r.width.rounded(), height: r.height.rounded())
    }

    var body: some View {
        let fog = fogBlurRange
        let space = Self.space
        let sigma = Self.fogBlur
        let reach = Self.fogReach
        return ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let asked {
                        VStack(alignment: .leading, spacing: 72) {
                        VStack(alignment: .leading, spacing: 28) {
                            Text(asked.capitalizedFirst)
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(asked)
                                .transition(.asymmetric(insertion: reduceMotion ? .opacity : .riseIn,
                                                        removal: .identity))

                            ZStack(alignment: .topLeading) {
                                if let failure {
                                    failureLine(failure)
                                        .transition(.blurFade)
                                } else if !page.isEmpty {
                                    PageAnswerView(page: page, base: pageBase, word: word?.text ?? subjectTitle ?? "",
                                                   actions: pageActions)
                                        .id(asked)
                                } else if isFind, !candidates.isEmpty {
                                    candidateList
                                } else if !tokens.isEmpty {
                                    StreamingAnswer(tokens: tokens, highlight: word?.text ?? subjectTitle ?? "", pills: pillContext)
                                        .id(asked)
                                        .transaction { $0.animation = nil }
                                } else if waiting && !clearBackground {
                                    ThinkingLines()
                                        .transition(.blurFade)
                                }
                            }
                        }
                        if showSuggestions, !followUps.isEmpty {
                            FollowUps(items: followUps, leaving: followUpsLeaving || typing, tapped: tapped) { ask($0) }
                        }
                        }
                        .opacity(contentOut ? 0 : 1)
                        .blur(radius: contentOut && !reduceMotion ? 10 : 0)
                        .padding(.horizontal, 12)
                    }

                    if asked == nil {
                        presetList.padding(.top, 8)
                    }
                }
                .padding(.horizontal, 24).padding(.top, 32).padding(.bottom, 48)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.spring(duration: 0.35, bounce: 0)) {
                    $0.opacity(focused ? 1 - Backdrop.fog : 1)
                        .blur(radius: focused ? Backdrop.blur : 0)
                }
                .visualEffect { content, proxy in
                    let frame = proxy.frame(in: .named(space))
                    return content.layerEffect(ShaderLibrary.askFog(.float(Float(frame.minY)),
                                                                    .float(fog.start), .float(fog.end), .float(fog.limit),
                                                                    .float(sigma)),
                                               maxSampleOffset: CGSize(width: reach, height: reach),
                                               isEnabled: fog.limit > 0 && Float(frame.maxY + reach) >= fog.start)
                }
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .scrollPosition($scrollSpot)
            .contentMargins(.top, underlap, for: .scrollContent)
            .contentMargins(.bottom, composerFrame.height + Self.fogClear, for: .scrollContent)
            .scrollDisabled(pulling == true)
            .onScrollGeometryChange(for: Bool.self) {
                $0.contentOffset.y + $0.contentInsets.top <= 1
            } action: { _, top in atTop = top }
            .mask {
                VStack(spacing: 0) {
                    if underlap > 0 {
                        ZStack {
                            UnderFade(edge: underEdge, fade: Self.underFade)
                            Color.black.opacity(atTop ? 1 : 0)
                        }
                        .frame(height: underEdge + Self.underFade)
                        .animation(.strongEaseOut(0.2), value: atTop)
                    }
                    Rectangle()
                }
            }
            .overlay(alignment: .top) {
                if underlap == 0 {
                    LinearGradient(colors: [Theme.page, Theme.page.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 40)
                        .opacity(atTop ? 0 : 1)
                        .animation(.strongEaseOut(0.2), value: atTop)
                        .allowsHitTesting(false)
                }
            }
            .padding(.top, -underlap)
            .overlay {
                if focused {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { focused = false }
                        .accessibilityHidden(true)
                }
            }
            .ignoresSafeArea(.container, edges: .bottom)
            composer
                .opacity(lesson ? 0 : 1)
                .allowsHitTesting(!lesson)
                .accessibilityHidden(lesson)
                .padding(.horizontal, 16)
                .contentShape(Rectangle())
                .background(alignment: .top) {
                    ComposerFog()
                        .padding(.top, -Self.fogLead)
                        .ignoresSafeArea(.container, edges: .bottom)
                        .allowsHitTesting(false)
                }
                .onGeometryChange(for: CGRect.self) { Self.whole($0.frame(in: .named(Self.space))) } action: { composerFrame = $0 }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { [box = composerEdge] in
                    box.y = $0
                }
        }
        .coordinateSpace(.named(Self.space))
        .background((clearBackground ? Color.clear : Theme.page).ignoresSafeArea(edges: .bottom))
        .onChange(of: thinking) { _, now in onThinking?(now) }
        .onChange(of: dictation.isRecording) { _, on in onDictation?(on ? dictation : nil) }
        .onChange(of: answering) { _, now in if !now { onSettled?(error == nil) } }
        .task(id: tokens.first?.born) {
            guard let born = tokens.first?.born else { revealing = false; return }
            let wait = born.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            if !Task.isCancelled { revealing = true }
        }
        .pageOverlay(item: job) { job in
            if job.tag.kind == .word {
                SearchWordStage(pick: SearchPick(text: job.tag.payload, language: pillLanguage), onAsk: nil,
                                onDone: {
                                    if pillStates[job.tag.id] == .generating { pillStates[job.tag.id] = nil }
                                    self.job = nil
                                },
                                onAdded: { _ in pillStates[job.tag.id] = .added },
                                onUndone: { pillStates[job.tag.id] = nil })
            } else {
                GenerateStage(job: job,
                              onLanded: {
                                  if pillStates[job.tag.id] != .added { saveExample(job.tag.payload) }
                                  pillStates[job.tag.id] = .added
                                  landedCount += 1
                              },
                              onDone: { self.job = nil })
            }
        }
        .simultaneousGesture(pullGesture, including: onPull == nil ? .none : job == nil ? .all : .subviews)
        .accessibilityAction(named: "Close Ask AI") { onClose?() }
        .onChange(of: dictation.transcript) { _, t in
            question = dictationBase.isEmpty ? t : dictationBase + " " + t
        }
        .sensoryFeedback(.impact(weight: .light), trigger: askCount)
        .sensoryFeedback(.success, trigger: landedCount)
        .onDisappear { task?.cancel(); choreo?.cancel(); arrival?.cancel(); dictation.stop() }
        .onChange(of: focused) { _, on in onFocus?(on) }
        .task(id: revealed) {
            #if DEBUG
            guard revealed, ProcessInfo.processInfo.arguments.contains("-composerCase") else { return }
            let i = UserDefaults.standard.string(forKey: "composerCase").flatMap { Int($0) } ?? 0
            try? await Task.sleep(for: .seconds(3))
            focused = true
            question = Self.composerCases[min(max(i, 0), Self.composerCases.count - 1)]
            #endif
        }
        .onChange(of: revealed, initial: true) { _, open in
            if open, stale { resetConversation() }
            if !open {
                stale = true
                if answering {
                    task?.cancel()
                    choreo?.cancel()
                    answering = false
                }
            }
            if open, subject == nil, let opening, opening != askedOpening {
                askedOpening = opening
                ask(opening, fresh: true)
                return
            }
            stagePresets(open)
            if !open, let job {
                if pillStates[job.tag.id] == .generating { pillStates[job.tag.id] = nil }
                self.job = nil
            }
        }
        .onChange(of: topic) { startOver() }
        .onChange(of: opening) { _, new in
            guard revealed, subject == nil, let new, new != askedOpening else { return }
            askedOpening = new
            ask(new, fresh: true)
        }
        .overlay(alignment: .topLeading) { if revealed || warm { FormingWarmup() } }
        .task(id: showSuggestions) {
            #if DEBUG
            guard showSuggestions, ProcessInfo.processInfo.arguments.contains("-demoScroll") else { return }
            for y in [220.0, 0, 220] {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation(.spring(duration: 0.9, bounce: 0)) { scrollSpot.scrollTo(y: y) }
            }
            #endif
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-cycleEngine") {
                for e in [Engine.templates, .automatic, .templates] {
                    try? await Task.sleep(for: .seconds(1.5))
                    withAnimation(.spring(duration: 0.4, bounce: 0)) { engineRaw = e.rawValue }
                }
            }
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-demo"), args[safe: i + 1]?.hasPrefix("ask") == true {
                ask(presets[min(presets.count - 1, UserDefaults.standard.string(forKey: "askPreset").flatMap { Int($0) } ?? 1)])
                if ProcessInfo.processInfo.arguments.contains("-followUp") {
                    try? await Task.sleep(for: .seconds(7))
                    ask(presets[2])
                }
            }
            #endif
        }
    }

    private var presetList: some View {
        VStack(spacing: 26) {
            if let subjectTitle { subjectHeading(subjectTitle) }
            if lesson { lessonHeading }
            ForEach(Array(presets.enumerated()), id: \.element) { i, p in
                let exit = exitMotion(for: i)
                let rise = Self.arrivalRise[min(i, 3)]
                Button { ask(p) } label: {
                    Text(p)
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.ink3)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(held: exiting && p == tapped))
                .opacity(i < presetsIn ? 1 : 0)
                .blur(radius: i < presetsIn || reduceMotion ? 0 : 6)
                .offset(y: i < presetsIn || reduceMotion ? 0 : rise)
                .allowsHitTesting(i < presetsIn)
                .opacity(exiting ? 0 : 1)
                .blur(radius: exiting ? exit.blur : 0)
                .scaleEffect(exiting ? exit.scale : 1)
                .offset(y: exiting ? exit.drift : 0)
                .animation(.strongEaseOut(exit.duration).delay(exit.delay), value: exiting)
                .opacity(keyboardHidesPresets ? 0 : 1)
                .blur(radius: keyboardHidesPresets && !reduceMotion ? 6 : 0)
                .offset(y: keyboardHidesPresets && !reduceMotion ? rise : 0)
                .animation(keyboardWave(for: i), value: keyboardHidesPresets)
                .opacity(lesson ? 0 : 1)
                .accessibilityHidden(lesson)
            }
        }
        .padding(.horizontal, 20)
        .allowsHitTesting(!exiting && !keyboardHidesPresets && !lesson)
        .onChange(of: focused, initial: true) { _, keyboardUp in
            if keyboardUp { keyboardHidesPresets = true } else if !sendingFromKeyboard { keyboardHidesPresets = false }
        }
    }

    private var lessonHeading: some View {
        Text("Pull down to go back to the deck.")
            .font(.system(size: 24, weight: .semibold))
            .foregroundStyle(.ink)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.bottom, 10)
            .opacity(presetsIn > 0 ? 1 : 0)
            .blur(radius: presetsIn > 0 || reduceMotion ? 0 : 6)
            .offset(y: presetsIn > 0 || reduceMotion ? 0 : Self.arrivalRise[0])
            .accessibilityAddTraits(.isHeader)
    }

    private func subjectHeading(_ subject: String) -> some View {
        Text("What would you like to know about \(Text(subject).foregroundStyle(.ink))?")
            .font(.system(size: 24, weight: .semibold))
            .foregroundStyle(.ink2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.bottom, 10)
            .opacity(presetsIn > 0 ? 1 : 0)
            .blur(radius: presetsIn > 0 || reduceMotion ? 0 : 6)
            .offset(y: presetsIn > 0 || reduceMotion ? 0 : Self.arrivalRise[0])
            .opacity(exiting ? 0 : 1)
            .blur(radius: exiting && !reduceMotion ? 5 : 0)
            .animation(.strongEaseOut(reduceMotion ? 0.25 : 0.35), value: exiting)
            .accessibilityAddTraits(.isHeader)
    }

    private static let arrivalStarts: [Double] = [0.26, 0.32, 0.37, 0.40]
    private static let arrivalSpring = 0.45
    private static let keyboardHideDelays: [Double] = [0, 0.035, 0.065, 0.085]

    private func keyboardWave(for i: Int) -> Animation {
        if reduceMotion { return .easeOut(duration: 0.2) }
        if keyboardHidesPresets {
            let fromBottom = presets.count - 1 - i
            return .spring(duration: 0.3, bounce: 0).delay(Self.keyboardHideDelays[min(max(fromBottom, 0), 3)])
        }
        let step = Self.arrivalStarts[min(i, 3)] - Self.arrivalStarts[0]
        return .spring(duration: 0.55, bounce: 0).delay(step)
    }
    private static let arrivalRise: [CGFloat] = [14, 11, 9, 8]

    private func stagePresets(_ open: Bool) {
        arrival?.cancel()
        if open {
            guard presetsIn < presets.count else { return }
            if reduceMotion {
                arrival = Task {
                    try? await Task.sleep(for: .seconds(0.15))
                    guard !Task.isCancelled else { return }
                    withAnimation(.strongEaseOut(0.25)) { presetsIn = presets.count }
                }
                return
            }
            let start = Date.now
            let from = presetsIn
            arrival = Task {
                for i in from..<presets.count {
                    let wait = Self.arrivalStarts[min(i, 3)] - Date.now.timeIntervalSince(start)
                    if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                    guard !Task.isCancelled else { return }
                    withAnimation(.spring(duration: Self.arrivalSpring, bounce: 0)) { presetsIn = i + 1 }
                }
            }
        } else {
            arrival = Task {
                try? await Task.sleep(for: .seconds(0.5))
                guard !Task.isCancelled else { return }
                var plain = Transaction()
                plain.disablesAnimations = true
                withTransaction(plain) { presetsIn = 0 }
                if stale { resetConversation() }
            }
        }
    }

    private func startOver() {
        task?.cancel()
        choreo?.cancel()
        arrival?.cancel()
        dictation.stop()
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) {
            job = nil
            answering = false
            revealing = false
            presetsIn = 0
            deckTexts = DeckTexts()
            dictationBase = ""
            focused = false
            atTop = true
            scrollSpot = ScrollPosition()
        }
        resetConversation()
        if revealed { stagePresets(true) }
    }

    private func resetConversation() {
        stale = false
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) {
            asked = nil
            tokens = []
            revealEnd = .distantPast
            candidates = []
            arrivalBase = 0
            isFind = false
            error = nil
            failure = nil
            waiting = false
            contentOut = false
            exiting = false
            keyboardHidesPresets = false
            sendingFromKeyboard = false
            tapped = nil
            followUpsLeaving = false
            showSuggestions = false
            answerText = ""
            askedOpening = nil
            question = ""
            pillStates = [:]
            page = PageAnswer()
            pageBase = 0
        }
    }

    private struct ExitMotion {
        var delay: Double, duration: Double, drift: CGFloat, blur: CGFloat, scale: CGFloat
    }

    private static let waveDelays: [Double] = [0, 0.08, 0.15, 0.20]

    private func exitMotion(for i: Int) -> ExitMotion {
        if reduceMotion { return ExitMotion(delay: 0, duration: 0.25, drift: 0, blur: 0, scale: 1) }
        guard let tapped, let t = presets.firstIndex(of: tapped) else {
            return ExitMotion(delay: Self.waveDelays[min(i, 3)], duration: 0.4, drift: -12, blur: 5, scale: 1)
        }
        if i == t {
            let last = Self.waveDelays[min(presets.count - 2, 3)]
            return ExitMotion(delay: last + 0.16, duration: 0.42, drift: 0, blur: 7, scale: 0.98)
        }
        let rank = presets.indices.filter { $0 != t }
            .sorted { (abs($0 - t), $0) < (abs($1 - t), $1) }
            .firstIndex(of: i) ?? 0
        return ExitMotion(delay: Self.waveDelays[min(rank, 3)], duration: 0.4,
                          drift: i < t ? -14 : 14, blur: 5, scale: 1)
    }

    private var candidateList: some View {
        let saved = Set(deck.map { $0.text.lowercased() })
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(candidates.enumerated()), id: \.element) { i, c in
                Button { onPick?(SearchPick(text: c.word, note: c.gloss)) } label: {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(c.word)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(.ink)
                            Text(c.gloss)
                                .font(.subheadline)
                                .foregroundStyle(.ink3)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        if saved.contains(c.word.lowercased()) {
                            Label("Saved", systemImage: "checkmark")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.ink3)
                        }
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .modifier(ArriveOnce(delay: Self.stagger(i - arrivalBase), reduceMotion: reduceMotion))
            }
        }
        .transition(.identity)
    }

    private static func stagger(_ i: Int) -> Double {
        [0, 0.05, 0.09, 0.12, 0.14, 0.15][max(0, min(i, 5))]
    }

    private func update(candidates new: [FindWordPrompt.Candidate]) {
        guard new.count > candidates.count else { return }
        arrivalBase = candidates.count
        if waiting { withAnimation(.strongEaseOut(0.25)) { waiting = false } }
        candidates = new
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("", text: $question,
                      prompt: Text("Ask anything…").foregroundStyle(.ink4),
                      axis: .vertical)
                .focused($focused)
                .font(.system(size: fieldSize, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(1...Self.fieldLines)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { fieldWidth = $0 }
                .mask {
                    VStack(spacing: 0) {
                        if fieldOverflows {
                            LinearGradient(stops: (0...8).map { i in
                                               let t = Double(i) / 8
                                               return .init(color: .black.opacity(t * t * (3 - 2 * t)), location: t)
                                           },
                                           startPoint: .top, endPoint: .bottom)
                                .frame(height: Self.fieldFade)
                        }
                        Rectangle()
                    }
                }
                .onChange(of: question, initial: true) { fitField() }
                .onChange(of: fieldWidth) { fitField() }
                .onSubmit { ask(question) }
                .disabled(lesson)
                .padding(.horizontal, 8)
                .padding(.top, 6)
                .frame(maxWidth: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .onTapGesture { if !lesson { focused = true } }

            HStack(spacing: 12) {

                Button {
                    if !dictation.isRecording { dictationBase = question.trimmingCharacters(in: .whitespaces) }
                    Task { await dictation.toggle() }
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(dictation.isRecording ? Theme.page : Color.ink)
                        .frame(width: 48, height: 48)
                        .background(dictation.isRecording ? Color.ink : Theme.control, in: Circle())
                        .animation(.strongEaseOut(0.15), value: dictation.isRecording)
                }
                .buttonStyle(PressStyle())
                .disabled(lesson)
                .accessibilityLabel(dictation.isRecording ? "Stop dictation" : "Dictate")

                Spacer(minLength: 0)

                Button { focused = false } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.ink4)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .animation(focused ? .strongEaseOut(0.35).delay(0.05) : .easeOut(duration: 0.2)) {
                    $0.opacity(focused ? 1 : 0)
                        .blur(radius: focused ? 0 : 4)
                }
                .opacity(dictation.error == nil ? 1 : 0)
                .blur(radius: dictation.error == nil ? 0 : 4)
                .animation(.strongEaseOut(0.15), value: dictation.error == nil)
                .allowsHitTesting(focused && dictation.error == nil)
                .accessibilityLabel("Hide keyboard")
                .accessibilityHidden(!focused || dictation.error != nil)

                Spacer(minLength: 0)

                Button { ask(question) } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(canSend ? Theme.aiKeyInk : Color.ink)
                        .frame(width: 48, height: 48)
                        .background(canSend ? Theme.aiKey : Theme.control, in: Circle())
                        .animation(.strongEaseOut(0.15), value: canSend)
                }
                .buttonStyle(PressStyle())
                .disabled(!canSend || lesson)
                .accessibilityLabel("Send")
            }
            .overlay {
                if let error = dictation.error {
                    Text(error)
                        .font(.footnote).foregroundStyle(.ink3)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 60)
                        .transition(.blurFade.animation(.strongEaseOut(0.15)))
                }
            }
        }
        .padding(.top, 14)
        .padding([.horizontal, .bottom], 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func fitField() {
        if question.count > Self.fieldLimit {
            question = String(question.prefix(Self.fieldLimit))
            return
        }
        let fit = Self.fitted(question, width: fieldWidth - 2)
        if fit.size != fieldSize { fieldSize = fit.size }
        if fit.overflows != fieldOverflows { fieldOverflows = fit.overflows }
    }

    private var pullGesture: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { v in
                if pulling == nil {
                    let t = v.translation
                    let downward = t.height > 0 && t.height > abs(t.width)
                    let inComposer = v.startLocation.y > composerEdge.y
                    pulling = downward && (atTop || inComposer)
                }
                if pulling == true { onPull?(v.translation.height) }
            }
            .onEnded { v in
                if pulling == true { onPullEnd?(v.translation.height, v.velocity.height) }
                pulling = nil
            }
    }

    private var pillContext: PillContext {
        let inDeck = deckTexts.texts(for: deck), language = pillLanguage
        return PillContext(
            state: { tag in
                pillStates[tag.id] ?? (tag.kind == .word && inDeck.contains(WordKey.key(tag.payload, language)) ? .added : .new)
            },
            onTap: { tapPill($0) })
    }

    private var pageActions: PageActions {
        let inDeck = deckTexts.texts(for: deck), language = pillLanguage
        return PageActions(
            isAdded: { key in
                pillStates[key] == .added || (key.hasPrefix("w:") && inDeck.contains(WordKey.key(String(key.dropFirst(2)), language)))
            },
            canAddExamples: word != nil,
            addWord: { addWord($0) },
            addExample: { text in
                pillStates[PageActions.exampleKey(text)] = .added
                saveExample(text)
            },
            openWord: { tapPill(PillTag(kind: .word, payload: $0)) },
            openExample: { tapPill(PillTag(kind: .example, payload: $0)) },
            language: language)
    }

    private func addWord(_ text: String) {
        let key = PageActions.wordKey(text)
        guard pillStates[key] != .added else { return }
        pillStates[key] = .added
        let language = pillLanguage
        Task {
            do {
                let entry = try await Wiktionary.resolve(text, in: language)
                let (added, inserted) = Word.findOrInsert(entry.headword, senses: entry.senses, in: context)
                if inserted { added.details = entry.details }
                try context.save()
                guard inserted else { return toaster.alreadyAdded(added) }
                toaster.added(added, in: context) { [context] in
                    context.delete(added)
                    pillStates[key] = nil
                }
            } catch {
                pillStates[key] = nil
                toaster.show(.failed("Couldn’t add", text))
            }
        }
    }

    private func saveExample(_ text: String) {
        guard let word else { return }
        var c = word.curate(tags: word.details?.senseTags)
        let new = WrittenExample(spoken: text, language: word.language)
        guard !c.examples.contains(where: { $0.text == new.text }) else { return }
        c.addExample(new.text, to: c.senses.first?.id, lines: new.lines)
        word.curated = c
        do {
            try context.save()
            toaster.show(.done("Example added"))
        } catch {
            pillStates[PageActions.exampleKey(text)] = nil
            toaster.show(.failed("Couldn’t add the example"))
        }
    }

    private func tapPill(_ tag: PillTag) {
        guard job == nil, (pillStates[tag.id] ?? .new) == .new else { return }
        pillStates[tag.id] = .generating
        let new = GenerateJob(tag: tag, hostWord: word?.text ?? "")
        job = new
    }

    private func ask(_ raw: String, fresh: Bool = false) {
        let label = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty, !lesson else { return }
        let q = spelledOut(label)
        askCount += 1
        arrival?.cancel()
        pillStates = [:]
        job = nil
        task?.cancel()
        choreo?.cancel()
        dictation.stop()
        sendingFromKeyboard = keyboardHidesPresets
        tapped = presets.contains(label) ? label : nil
        if asked != nil { followUpsLeaving = true }
        question = ""
        dictationBase = ""
        focused = false
        let previous: (question: String, answer: String)? =
            word == nil && !fresh && asked != nil && !answerText.isEmpty ? (asked!, answerText) : nil
        let find = word == nil && (FindWordPrompt.matches(q) || (previous != nil && isFind))

        let fromPresets = asked == nil
        let quick = fromPresets && (presetsIn == 0 || keyboardHidesPresets) && !fresh
        let exitTime = quick ? 0.2 : reduceMotion ? 0.25 : 0.85
        let floor = Date.now.addingTimeInterval(max(minimumWait, exitTime + (reduceMotion ? 0 : 0.65)))
        var entered = false

        choreo = Task {
            tapped = presets.contains(label) ? label : nil
            if fromPresets {
                exiting = true
            } else {
                withAnimation(.strongEaseOut(0.45)) { contentOut = true }
                followUpsLeaving = true
            }
            try? await Task.sleep(for: .seconds(exitTime))
            guard !Task.isCancelled else { return }

            var plain = Transaction()
            plain.disablesAnimations = true
            withTransaction(plain) {
                tokens = []
                candidates = []
                arrivalBase = 0
                page = PageAnswer()
                pageBase = 0
                isFind = find
                error = nil
                failure = nil
                showSuggestions = false
                followUpsLeaving = false
                waiting = false
            }
            withAnimation(reduceMotion ? .easeOut(duration: 0.35) : .spring(duration: 0.65, bounce: 0)) {
                asked = q
            }
            withTransaction(plain) { contentOut = false }
            entered = true

            try? await Task.sleep(for: .seconds(reduceMotion ? 0 : 0.65))
            guard !Task.isCancelled, tokens.isEmpty, candidates.isEmpty, page.isEmpty, error == nil else { return }
            withAnimation(.strongEaseOut(0.5)) { waiting = true }
        }

        let explainer = self.explainer
        let host = self.word
        let word = host?.text ?? "", facts = host?.facts ?? ""
        let senses = host?.senses ?? [], details = host?.details
        let language = self.language
        let about = subjectTitle.map(language.naming)
        let kind: PageKind = find ? .open : PageKind.of(q, aboutWord: host != nil || about != nil)
        let term = host?.text ?? subjectTitle ?? ""
        let saved = host?.origin
        let definitions = host?.shownSenses(tags: details?.senseTags).map(\.definition) ?? []
        answering = true
        task = Task {
            do {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-slowAI") { try await Task.sleep(for: .seconds(3)) }
                #endif
                let source: AsyncThrowingStream<String, Error>
                if find {
                    source = explainer.respond(instructions: FindWordPrompt.instructions,
                                               prompt: GeneralPrompt.user(question: q, previous: previous, about: about))
                } else if kind == .origin, let saved {
                    let text = "ORIGIN: \(saved.text)\nSAME ROOT: \(saved.relatives.joined(separator: ", "))"
                    source = AsyncThrowingStream { $0.yield(text); $0.finish() }
                } else if kind == .origin {
                    let trail = await OriginTrail.follow(details?.etymology, of: term, in: language)
                    source = explainer.respond(instructions: OriginPrompt.instructions(for: language),
                                               prompt: OriginPrompt.user(word: language.naming(term), definitions: definitions,
                                                                         etymology: details?.etymology, trail: trail))
                } else if host != nil, explainer is TemplateExplainer {
                    source = await TemplateAnswers.stream(explainer, word: word, facts: facts, senses: senses,
                                                          details: details, question: q, language: language)
                } else if host != nil {
                    source = explainer.respond(instructions: PagePrompt.instructions(kind, language: language),
                                               prompt: TutorPrompt.user(word: language.naming(word), facts: facts, question: q))
                } else {
                    source = explainer.respond(instructions: PagePrompt.instructions(kind, grounded: false, language: language),
                                               prompt: GeneralPrompt.user(question: q, previous: previous, about: about))
                }
                @MainActor func parsed(_ text: String, complete: Bool) -> PageAnswer {
                    guard find else { return PageAnswer.parse(text, complete: complete, kind: kind, word: term) }
                    let found = FindWordPrompt.parse(text, complete: complete)
                    guard !found.isEmpty else { return PageAnswer() }
                    let items = found.map { PageItem(kind: .word, head: $0.word.capitalizedFirst, text: $0.gloss) }
                    return PageAnswer(sections: [PageSection(label: "Words", items: items)])
                }
                for try await partial in source {
                    answerText = partial
                    if entered, Date.now >= floor { show(parsed(partial, complete: false)) }
                }
                var all = parsed(answerText, complete: true)
                if all.isEmpty, find {
                    all = PageAnswer.parse(answerText, complete: true, kind: .open, word: term)
                }
                await choreo?.value
                let wait = floor.timeIntervalSinceNow
                if wait > 0 { try await Task.sleep(for: .seconds(wait)) }
                show(all)
                if waiting { withAnimation(.strongEaseOut(0.3)) { waiting = false } }
                let fresh = max(0, all.units - pageBase)
                revealEnd = .now.addingTimeInterval(min(0.15, Double(fresh) * 0.03) + 0.45)
                try await Task.sleep(for: .seconds(max(0, revealEnd.timeIntervalSinceNow) + 0.15))
                showSuggestions = true
                answering = false
            } catch is CancellationError {
            } catch {
                await choreo?.value
                self.error = error.localizedDescription
                withAnimation(.strongEaseOut(0.3)) { failure = AskFailure(error) }
                waiting = false
                answering = false
            }
        }
    }

    private func show(_ next: PageAnswer) {
        guard !next.isEmpty, next != page else { return }
        if waiting { withAnimation(.strongEaseOut(0.25)) { waiting = false } }
        pageBase = page.units
        page = next
    }
}

private struct FollowUps: View {
    let items: [String]
    var leaving = false
    var tapped: String?
    let onTap: (String) -> Void
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let delays: [Double] = [0.05, 0.09, 0.12, 0.14]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Follow-up")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.ink4)
                .padding(.bottom, -2)
                .accessibilityAddTraits(.isHeader)
                .modifier(TrailMotion(shown: appeared, leaving: leaving, tapped: false, delay: 0, rise: 6, reduceMotion: reduceMotion))
            ForEach(Array(items.enumerated()), id: \.element) { i, p in
                let isTapped = p == tapped
                Button { onTap(p) } label: {
                    Text(p)
                        .font(.system(size: 18, weight: .medium))
                        .lineSpacing(1.5)
                        .foregroundStyle(leaving && isTapped ? Color.ink : Color.ink3)
                        .animation(.strongEaseOut(0.15), value: leaving && isTapped)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(held: leaving && isTapped, pressedScale: 0.98, anchor: .leading))
                .modifier(TrailMotion(shown: appeared, leaving: leaving, tapped: isTapped,
                                      delay: Self.delays[min(i, 3)], rise: 8, reduceMotion: reduceMotion))
            }
        }
        .allowsHitTesting(!leaving)
        .onAppear { appeared = true }
    }
}

private struct TrailMotion: ViewModifier {
    let shown: Bool
    let leaving: Bool
    let tapped: Bool
    let delay: Double
    let rise: CGFloat
    let reduceMotion: Bool
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 6)
            .offset(y: shown || reduceMotion ? 0 : rise)
            .animation(.strongEaseOut(reduceMotion ? 0.25 : 0.42).delay(reduceMotion ? 0 : delay), value: shown)
            .opacity(leaving ? 0 : 1)
            .blur(radius: leaving && !reduceMotion ? 6 : 0)
            .animation(leaveAnimation, value: leaving)
    }

    private var leaveAnimation: Animation {
        if reduceMotion { return .easeOut(duration: 0.25) }
        return tapped && leaving ? .strongEaseOut(0.3).delay(0.3) : .strongEaseOut(0.25)
    }
}

struct ThinkingLines: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let widths: [CGFloat] = [1, 0.9, 0.55]

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let phase = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
            VStack(alignment: .leading, spacing: 16) {
                ForEach(widths.indices, id: \.self) { i in
                    GeometryReader { geo in
                        Capsule()
                            .fill(Theme.control)
                            .overlay {
                                if !reduceMotion {
                                    LinearGradient(colors: [.clear, Color.ink.opacity(0.07), .clear],
                                                   startPoint: .leading, endPoint: .trailing)
                                        .frame(width: geo.size.width * 0.5)
                                        .offset(x: (phase * 2 - 0.5) * geo.size.width)
                                }
                            }
                            .clipShape(Capsule())
                            .frame(width: geo.size.width * widths[i])
                    }
                    .frame(height: 12)
                }
            }
            .padding(.top, 6)
        }
        .accessibilityLabel("Thinking")
    }
}

extension AnyTransition {
    static var blurFade: AnyTransition {
        .modifier(active: BlurFade(on: false), identity: BlurFade(on: true))
    }
}

enum AskFailure: Equatable {
    case offline, busy, noKey, other

    init(_ error: Error) {
        if let url = error as? URLError,
           [.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost,
            .cannotConnectToHost, .dataNotAllowed].contains(url.code) {
            self = .offline
        } else if case ExplainerError.rateLimited = error {
            self = .busy
        } else if case ExplainerError.noKey = error {
            self = .noKey
        } else {
            self = .other
        }
    }

    func copy(canAddKey: Bool) -> (String, String?, String) {
        switch self {
        case .offline: ("You’re offline. ", "Try again", ".")
        case .busy: ("Too many questions at once. ", "Try again", " in a moment.")
        case .noKey: canAddKey ? ("Ask needs an AI key. ", "Add one", ".") : ("Ask needs an AI key. Add one in the menu.", nil, "")
        case .other: ("Couldn’t answer that. ", "Try again", ".")
        }
    }
}

private struct UnderFade: View {
    let edge: CGFloat
    let fade: CGFloat
    private static let peak = 0.82

    var body: some View {
        let height = max(1, edge + fade)
        let head = Color.black.opacity(1 - Self.peak)
        LinearGradient(stops: [.init(color: head, location: 0), .init(color: head, location: edge / height)]
                       + (0...16).map { i in
                           let t = Double(i) / 16
                           let veil = EasedFade.veil(t) * Self.peak
                           return .init(color: .black.opacity(1 - veil), location: (edge + fade * t) / height)
                       },
                       startPoint: .top, endPoint: .bottom)
    }
}

private struct ComposerFog: View {
    private static let ramp: CGFloat = 240
    private static let rampPeak = 0.72

    var body: some View {
        GeometryReader { g in
            LinearGradient(stops: Self.stops(height: max(g.size.height, Self.ramp + 1)), startPoint: .top, endPoint: .bottom)
        }
    }

    private static func stops(height h: CGFloat) -> [Gradient.Stop] {
        let rise = (0...12).map { i -> Gradient.Stop in
            let t = Double(i) / 12
            return .init(color: Theme.page.opacity(rampPeak * t * t * (3 - 2 * t)), location: ramp * t / h)
        }
        let rest = h - ramp
        return rise + [
            .init(color: Theme.page.opacity(0.80), location: (ramp + rest * 0.27) / h),
            .init(color: Theme.page.opacity(0.90), location: (ramp + rest * 0.6) / h),
            .init(color: Theme.page.opacity(0.97), location: 1),
        ]
    }
}

private struct BlurFade: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        content.opacity(on ? 1 : 0).blur(radius: on ? 0 : 6)
    }
}

struct Arrive: ViewModifier {
    let on: Bool
    let delay: Double
    let reduceMotion: Bool
    var rise: CGFloat = 10
    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .blur(radius: on || reduceMotion ? 0 : 8)
            .offset(y: on || reduceMotion ? 0 : rise)
            .animation(.spring(duration: 0.6, bounce: 0).delay(reduceMotion ? 0 : delay), value: on)
    }
}

struct RiseIn: ViewModifier {
    let shown: Bool
    func body(content: Content) -> some View {
        content
            .animation(.strongEaseOut(0.45)) {
                $0.opacity(shown ? 1 : 0).blur(radius: shown ? 0 : 8)
            }
            .animation(.spring(duration: 0.65, bounce: 0.18)) {
                $0.offset(y: shown ? 0 : 24)
            }
    }
}

extension AnyTransition {
    static var riseIn: AnyTransition {
        .modifier(active: RiseIn(shown: false), identity: RiseIn(shown: true))
    }
}

struct RevealToken {
    let text: String
    let born: Date

    static func schedule(_ text: String, after start: Date, instant: Bool) -> [RevealToken] {
        var words: [String] = []
        var current = ""
        for ch in text {
            if !ch.isWhitespace, let last = current.last, last.isWhitespace {
                words.append(current)
                current = ""
            }
            current.append(ch)
        }
        if !current.isEmpty { words.append(current) }
        guard !words.isEmpty else { return [] }

        let begin = max(start, .now)
        let step = instant ? 0 : max(0.01, min(0.02, 3.5 / Double(words.count)))
        return words.enumerated().map { i, w in
            RevealToken(text: w, born: begin.addingTimeInterval(Double(i + 1) * step))
        }
    }
}

private struct SelectableWhen: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.textSelection(.enabled) } else { content }
    }
}

nonisolated struct BornAt: TextAttribute {
    let date: Date
}

struct StreamingAnswer: View {
    let tokens: [RevealToken]
    var highlight: String = ""
    var pills: PillContext? = nil
    nonisolated static let duration: TimeInterval = 0.5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settledAt = Date.distantPast

    private var end: Date { (tokens.last?.born ?? .distantPast).addingTimeInterval(Self.duration) }

    var body: some View {
        let parsed = AnswerFormat.parse(tokens, highlight: highlight)
        TimelineView(.animation(paused: settledAt >= end)) { ctx in
            let settled = Self.lastSettled(tokens, before: ctx.date.addingTimeInterval(-Self.duration))
            AnswerLines(parsed: parsed,
                        key: .init(count: tokens.count, last: tokens.last?.born, highlight: highlight, settled: settled))
                .equatable()
            .font(.system(size: 20, weight: .medium))
            .lineSpacing(4)
            .foregroundStyle(.ink2)
            .textRenderer(RevealRenderer(now: ctx.date, rise: reduceMotion ? 0 : 6))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                if let pills { PillOverlay(layouts: layouts, now: ctx.date, context: pills) }
            }
        }
        .modifier(SelectableWhen(on: settledAt >= end))
        .task(id: end) {
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
            settledAt = end
        }
    }

    private static func lastSettled(_ tokens: [RevealToken], before cutoff: Date) -> Date {
        var settled = Date.distantPast
        for t in tokens where t.born <= cutoff && t.born > settled { settled = t.born }
        return settled
    }
}

private struct AnswerLines: View, Equatable {
    struct Key: Equatable {
        let count: Int
        let last: Date?
        let highlight: String
        let settled: Date
    }

    let parsed: [AnswerFormat.Parsed]
    let key: Key

    static func == (a: Self, b: Self) -> Bool { a.key == b.key }

    var body: some View {
        let blocks = AnswerFormat.render(parsed, settledBefore: key.settled)
        VStack(alignment: .leading, spacing: 26) {
            ForEach(blocks.indices, id: \.self) { i in
                let b = blocks[i]
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let marker = b.marker { marker.frame(minWidth: 14, alignment: .leading) }
                    b.text
                }
                .padding(.top, b.isHeading && i > 0 ? 6 : 0)
            }
        }
    }
}

enum AnswerFormat {
    struct Block {
        var marker: Text?
        var text: Text
        var isHeading = false
    }

    struct Parsed {
        fileprivate var marker: String?
        fileprivate var markerBorn: Date?
        fileprivate var glyphs: [Glyph]
        var isHeading: Bool
    }

    fileprivate struct Glyph {
        var ch: Character
        var born: Date?
        var bold = false
        var italic = false
        var ink = false
        var pill: PillTag?
    }

    static func render(_ parsed: [Parsed], settledBefore cutoff: Date) -> [Block] {
        parsed.map { p in
            let glyphs = p.glyphs.map { g -> Glyph in
                var g = g
                if let b = g.born, b <= cutoff { g.born = nil }
                return g
            }
            let markerBorn = p.markerBorn.flatMap { $0 <= cutoff ? nil : $0 }
            return Block(marker: p.marker.map { styled(Text($0), born: markerBorn) },
                         text: join(glyphs), isHeading: p.isHeading)
        }
    }

    static func parse(_ tokens: [RevealToken], highlight: String) -> [Parsed] {
        var chars: [Character] = []
        var born: [Date?] = []
        for t in tokens {
            for ch in t.text { chars.append(ch); born.append(t.born) }
        }
        let pattern = highlightPattern(highlight)

        var blocks: [Parsed] = []
        var start = 0
        while start < chars.count {
            var end = start
            while end < chars.count, chars[end] != "\n" { end += 1 }
            if let block = block(chars, born, start..<end, pattern) { blocks.append(block) }
            start = end + 1
        }
        return blocks
    }

    private static func block(_ chars: [Character], _ born: [Date?], _ range: Range<Int>,
                              _ pattern: Regex<AnyRegexOutput>?) -> Parsed? {
        var i = range.lowerBound
        let end = range.upperBound
        func skipSpaces() { while i < end, chars[i] == " " || chars[i] == "\t" { i += 1 } }
        func closing(_ pair: String, from: Int) -> Int? {
            let p = Array(pair)
            var j = from
            while j + 1 < end { if chars[j] == p[0], chars[j + 1] == p[1] { return j }; j += 1 }
            return nil
        }
        skipSpaces()
        guard i < end else { return nil }
        let lineBorn = born[i]

        var marker: String?
        var heading = false
        if chars[i] == "#" {
            while i < end, chars[i] == "#" { i += 1 }
            heading = true
        } else if chars[i] == ">" {
            i += 1
        } else if "-*•+".contains(chars[i]), i + 1 < end, chars[i + 1] == " " {
            marker = "•"; i += 2
        } else {
            var j = i
            while j < end, chars[j].isNumber { j += 1 }
            if j > i, j + 1 < end, chars[j] == "." || chars[j] == ")", chars[j + 1] == " " {
                marker = String(chars[i...j]); i = j + 2
            }
        }
        skipSpaces()

        var glyphs: [Glyph] = []
        var bold = heading, italic = false
        while i < end {
            let c = chars[i]
            let next: Character? = i + 1 < end ? chars[i + 1] : nil
            let prev: Character? = i > range.lowerBound ? chars[i - 1] : nil
            if c == "[", next == "[", closing("]]", from: i + 2) == nil { break }
            if c == "[", next == "[", let close = closing("]]", from: i + 2) {
                let w = String(chars[(i + 2)..<close]).trimmingCharacters(in: .whitespaces)
                if !w.isEmpty {
                    glyphs.append(Glyph(ch: "\u{FFFC}", born: born[i],
                                        pill: PillTag(kind: .word, payload: w)))
                }
                i = close + 2; continue
            }
            if c == "{", next == "{", let close = closing("}}", from: i + 2), String(chars[(i + 2)..<close]) == "add" {
                glyphs.append(Glyph(ch: "\u{FFFC}", born: born[i], pill: PillTag(kind: .example, payload: "")))
                i = close + 2; continue
            }
            if (c == "*" || c == "_"), next == c {
                bold.toggle(); i += 2; continue
            }
            if c == "`" { i += 1; continue }
            if c == "*" {
                let opens = !italic && next.map { !$0.isWhitespace } == true
                let closes = italic && prev.map { !$0.isWhitespace } == true
                if opens || closes { italic.toggle(); i += 1; continue }
            }
            glyphs.append(Glyph(ch: c, born: born[i], bold: bold, italic: italic))
            i += 1
        }
        while let last = glyphs.last, last.ch.isWhitespace { glyphs.removeLast() }
        guard !glyphs.isEmpty else { return nil }

        if glyphs.contains(where: { $0.pill?.kind == .example }) {
            let sentence = String(glyphs.filter { $0.pill == nil }.map(\.ch)).trimmingCharacters(in: .whitespaces)
            for k in glyphs.indices where glyphs[k].pill?.kind == .example {
                glyphs[k].pill = PillTag(kind: .example, payload: sentence)
            }
        }

        if let pattern {
            let plain = String(glyphs.map(\.ch))
            for match in plain.ranges(of: pattern) {
                let a = plain.distance(from: plain.startIndex, to: match.lowerBound)
                let b = plain.distance(from: plain.startIndex, to: match.upperBound)
                for k in a..<b { glyphs[k].ink = true }
            }
        }

        return Parsed(marker: marker, markerBorn: lineBorn, glyphs: glyphs, isHeading: heading)
    }

    private static func join(_ glyphs: [Glyph]) -> Text {
        var out = Text("")
        var k = 0
        while k < glyphs.count {
            let g = glyphs[k]
            if let pill = g.pill {
                out = Text("\(out)\(styled(WordPill.placeholder(pill), born: g.born))")
                k += 1
                continue
            }
            var s = ""
            while k < glyphs.count, glyphs[k].pill == nil, glyphs[k].born == g.born, glyphs[k].bold == g.bold,
                  glyphs[k].italic == g.italic, glyphs[k].ink == g.ink {
                s.append(glyphs[k].ch); k += 1
            }
            var t = Text(s)
            if g.bold { t = t.fontWeight(.semibold) }
            if g.italic { t = t.italic() }
            if g.ink { t = t.foregroundStyle(.ink).fontWeight(.semibold) }
            out = Text("\(out)\(styled(t, born: g.born))")
        }
        return out
    }

    private static func styled(_ t: Text, born: Date?) -> Text {
        born.map { t.customAttribute(BornAt(date: $0)) } ?? t
    }

    private static func highlightPattern(_ word: String) -> Regex<AnyRegexOutput>? {
        var stem = word.lowercased().trimmingCharacters(in: .whitespaces)
        guard stem.count >= 3 else { return nil }
        if stem.count > 4, stem.hasSuffix("e") || stem.hasSuffix("y") { stem.removeLast() }
        let escaped = NSRegularExpression.escapedPattern(for: stem)
        return try? Regex("\\b\(escaped)\\w*").ignoresCase()
    }
}

private struct RevealRenderer: TextRenderer {
    let now: Date
    let rise: CGFloat

    var displayPadding: EdgeInsets { EdgeInsets(top: 6, leading: 0, bottom: rise + 6, trailing: 0) }

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        for line in layout {
            for run in line {
                guard let born = run[BornAt.self]?.date else {
                    ctx.draw(run)
                    continue
                }
                let t = min(1, max(0, now.timeIntervalSince(born) / StreamingAnswer.duration))
                guard t > 0 else { continue }
                let p = 1 - pow(1 - t, 3)
                var c = ctx
                c.opacity = p
                if rise > 0 {
                    c.translateBy(x: 0, y: (1 - p) * rise)
                    if p < 1 { c.addFilter(.blur(radius: (1 - p) * 5)) }
                }
                c.draw(run)
            }
        }
    }
}


struct ArriveOnce: ViewModifier {
    let delay: Double
    let reduceMotion: Bool
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 6)
            .offset(y: shown || reduceMotion ? 0 : 8)
            .task {
                if !reduceMotion, delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
                withAnimation(.strongEaseOut(reduceMotion ? 0.2 : 0.4)) { shown = true }
            }
    }
}

private final class ComposerEdge {
    var y: CGFloat = 0
}

private final class DeckTexts {
    private var words: [Word] = []
    private var texts: Set<String> = []
    private var built = false

    func texts(for deck: [Word]) -> Set<String> {
        if !built || deck.count != words.count || zip(deck, words).contains(where: { $0 !== $1 }) {
            words = deck
            texts = Set(deck.flatMap { [$0.key, $0.key.lowercased()] })
            built = true
        }
        return texts
    }
}

struct AskPanel: View, Equatable {
    let word: Word?
    var subject: String? = nil
    var opening: String? = nil
    let revealed: Bool
    let onPull: (CGFloat) -> Void
    let onPullEnd: (CGFloat, CGFloat) -> Void
    let onClose: () -> Void
    var onPick: ((SearchPick) -> Void)? = nil
    var warm = false
    var clearBackground = false
    var onThinking: ((Bool) -> Void)? = nil
    var onDictation: ((Dictation?) -> Void)? = nil
    var onSettled: ((Bool) -> Void)? = nil
    var onAddKey: (() -> Void)? = nil
    var onFocus: ((Bool) -> Void)? = nil
    var minimumWait = 0.0
    var underlap: CGFloat = 0
    var underEdge: CGFloat = 0
    var lesson = false
    var reused = false

    private var topic: String { word?.token ?? subject.map { "about:" + $0 } ?? "" }

    static func == (a: Self, b: Self) -> Bool {
        a.word == b.word && a.subject == b.subject && a.opening == b.opening && a.lesson == b.lesson
            && a.revealed == b.revealed && a.warm == b.warm && a.clearBackground == b.clearBackground
            && a.reused == b.reused
    }

    var body: some View {
        AskView(word: word, subject: subject, onPull: onPull, onPullEnd: onPullEnd, onClose: onClose,
                revealed: revealed, opening: opening, onPick: onPick, warm: warm,
                clearBackground: clearBackground, onThinking: onThinking, onDictation: onDictation,
                onSettled: onSettled, onAddKey: onAddKey,
                onFocus: onFocus, minimumWait: minimumWait, underlap: underlap, underEdge: underEdge,
                lesson: lesson, topic: topic)
            .id(reused ? "reused" : topic)
    }
}
