import SwiftUI
import SwiftData

struct MenuView: View {
    @Binding var selected: DeckScope?
    var startOnCollections = false

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]
    @Query private var allWords: [Word]

    @AppStorage("engine") private var engineRaw = Engine.automatic.rawValue
    @AppStorage(AIConfig.providerKey) private var aiProvider = Provider.openai.rawValue
    @AppStorage(AIConfig.revisionKey) private var aiRevision = 0
    @AppStorage("appearance") private var appearanceRaw = Appearance.system.rawValue
    @AppStorage("accent") private var accentRaw = Accent.ink.rawValue
    @AppStorage(WordPageNav.aiKey) private var aiPlacementRaw = AIPlacement.header.rawValue
    @AppStorage(WordPageNav.toneKey) private var toneRaw = CurrentTone.ink.rawValue
    @AppStorage(AskOpenStyle.key) private var askOpenRaw = AskOpenStyle.settle.rawValue
    @AppStorage(AskRestGlow.key) private var askRestRaw = AskRestGlow.stays.rawValue
    @AppStorage(AskFieldGlow.key) private var askFieldRaw = AskFieldGlow.off.rawValue

    private enum Page { case menu, collections, editCollections, models }
    @State private var catalog = ModelCatalog()
    @State private var modelQuery = ""
    @State private var page = Page.menu
    @AppStorage("speechAccent") private var speechAccentRaw = SpeechAccent.american.rawValue
    @State private var picks = 0
    @State private var holds = 0
    @Namespace private var segment

    var body: some View {
        ZStack(alignment: .top) {
            switch page {
            case .menu: menu.transition(.blurFade)
            case .collections: collectionsPage.transition(.blurFade)
            case .editCollections:
                CollectionEditor { page = .collections }.transition(.blurFade)
            case .models: modelsPage.transition(.blurFade)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(.smooth(duration: 0.3), value: page)
        .sensoryFeedback(.selection, trigger: picks)
        .sensoryFeedback(.impact(weight: .medium), trigger: holds)
        .onAppear { if startOnCollections { page = .collections } }
        .task { WordCollection.ensureDefaults(in: context) }
    }

    static let rowShape = AddToCollectionView.rowShape
    static let tileShape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    private var menu: some View {
        sheetPage {
            Button { page = .collections } label: {
                MenuRow(title: "Collections", count: collections.count) {
                    SectionMotif(kind: .collections, size: 36).frame(width: 24, height: 24)
                } trailing: { chevron }
                .background(Theme.row, in: Self.rowShape)
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))

            section("Appearance") { appearancePicker }

            section("Accent", footer: "Colours the Search button on the home screen, the Study button in a collection and the bookmark when you pull a card down.") { accentPicker }

            section("Pronunciation") { speechAccentPicker }

            section("Word page", footer: "Hold the Next button on a word's page to jump to any section.") {
                VStack(alignment: .leading, spacing: 14) {
                    labelled("Ask AI button") {
                        segmented(AIPlacement.allCases.map { ($0.rawValue, $0.title) }, $aiPlacementRaw, id: "aiPlace")
                    }
                    labelled("Current section when held") {
                        segmented(CurrentTone.allCases.map { ($0.rawValue, $0.title) }, $toneRaw, id: "tone")
                    }
                }
            }

            section("Ask AI") {
                VStack(alignment: .leading, spacing: 14) {
                    labelled("Opening light") {
                        segmented(AskOpenStyle.allCases.map { ($0.rawValue, $0.title) }, $askOpenRaw, id: "askOpen")
                    }
                    labelled("Resting glow") {
                        segmented(AskRestGlow.allCases.map { ($0.rawValue, $0.title) }, $askRestRaw, id: "askRest")
                    }
                    if askRestRaw == AskRestGlow.exits.rawValue {
                        labelled("Field glow") {
                            segmented(AskFieldGlow.allCases.map { ($0.rawValue, $0.title) }, $askFieldRaw, id: "askField")
                        }
                    }
                }
            }

            section("AI", footer: aiFooter) {
                ForEach(Engine.allCases) { engineRow($0) }
            }

            section("Your API key", footer: keyFooter) {
                APIKeySection(catalog: catalog) { modelQuery = ""; page = .models }
            }

            section("Dictionary", footer: "Until then, search looks words up live on Wiktionary. Saved words always work offline.") {
                MenuRow(systemImage: "arrow.down.circle", title: "Offline dictionary") {
                    Text("Not in PoC").font(.body).foregroundStyle(.ink4)
                }
                .background(Theme.row, in: Self.rowShape)
                .opacity(0.6)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Not available yet")
            }

            Text("Definitions from Wiktionary, available under CC BY-SA 4.0.")
                .font(.footnote).foregroundStyle(.ink4)
                .padding(.horizontal, 16)
        } header: {
            SheetHeader()
        }
    }

    private var collectionsPage: some View {
        sheetPage(spacing: 8) {
            HStack(spacing: 8) {
                tile(motif: .allWords, title: "All words", count: allWords.count) {
                    show(.all)
                }
                if let favorites = collections.first(where: \.isFavorites) {
                    tile(motif: .favorites, title: favorites.name, count: favorites.words.count) {
                        show(.collection(favorites))
                    }
                }
            }
            .padding(.bottom, 12)
            ForEach(collections.filter { !$0.isFavorites }) { c in
                let empty = c.words.isEmpty
                HoldButton(onTap: { if !empty { show(.collection(c)) } }, onHold: editFromHold) {
                    MenuRow(title: c.name, count: c.words.count) {
                        CollectionMark(color: c.color)
                    } trailing: { chevron.opacity(empty ? 0 : 1) }
                    .opacity(empty ? Self.emptyOpacity : 1)
                    .background(Theme.row, in: Self.rowShape)
                }
                .accessibilityLabel("\(c.name), \(c.words.count) words")
                .accessibilityAction(named: "Edit collections", editFromHold)
            }
        } header: {
            SheetHeader(leading: .back, title: "Collections", onLeading: { page = .menu }) {
                SheetIconButton(systemImage: "pencil", label: "Edit collections") { page = .editCollections }
            }
        }
    }

    private var modelsPage: some View {
        let provider = Provider(rawValue: aiProvider) ?? .openai
        let query = modelQuery.trimmingCharacters(in: .whitespaces).lowercased()
        let shown = query.isEmpty ? catalog.models : catalog.models.filter { $0.lowercased().contains(query) }
        return sheetPage(spacing: 8) {
            HStack(spacing: 12) {
                MenuSymbol(name: "magnifyingglass").frame(width: 24)
                TextField("Search \(catalog.models.count) models", text: $modelQuery)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .font(.body)
                    .foregroundStyle(.ink)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
            .background(Theme.row, in: Self.rowShape)
            .padding(.bottom, 12)

            LazyVStack(spacing: 8) {
                ForEach(shown, id: \.self) { m in
                    let on = m == catalog.model
                    Button {
                        picks += 1
                        catalog.choose(m, for: provider)
                        page = .menu
                    } label: {
                        HStack(spacing: 12) {
                            Text(m).font(.body).foregroundStyle(.ink)
                                .lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 8)
                            check(on)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                        .background(Theme.row, in: Self.rowShape)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle(pressedScale: 0.97))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            if shown.isEmpty {
                Text("No models match “\(modelQuery)”.")
                    .font(.footnote).foregroundStyle(.ink3)
                    .padding(.horizontal, 16)
            }
        } header: {
            SheetHeader(leading: .back, title: "Model", subtitle: provider.title, onLeading: { page = .menu })
        }
    }

    private func check(_ on: Bool) -> some View {
        Image(systemName: on ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(on ? AnyShapeStyle(Color.ink) : AnyShapeStyle(Color.ink4))
            .contentTransition(.identity)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.subheadline.weight(.semibold)).foregroundStyle(.ink4)
    }

    private static let emptyOpacity = 0.4

    private func tile(motif: SectionMotif.Kind, title: String, count: Int,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                SectionMotif(kind: motif, size: 32)
                Spacer(minLength: 12)
                Text(title).font(.headline).foregroundStyle(.ink)
                    .lineLimit(2).minimumScaleFactor(0.8)
                Text("\(count) \(count == 1 ? "word" : "words")")
                    .font(.subheadline).foregroundStyle(.ink3)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            .opacity(count == 0 ? Self.emptyOpacity : 1)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(Theme.row, in: Self.tileShape)
            .contentShape(Self.tileShape)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(count == 0)
    }

    private func editFromHold() {
        holds += 1
        page = .editCollections
    }

    private func show(_ scope: DeckScope) {
        selected = scope
        dismiss()
    }

    private func sheetPage<Content: View, Header: View>(spacing: CGFloat = 28,
                                                   @ViewBuilder _ content: () -> Content,
                                                   @ViewBuilder header: () -> Header) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) { content() }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .sheetEdgeFade(header: header)
    }

    private func section<Content: View>(_ title: String, footer: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Theme.labelFont).foregroundStyle(.ink3)
                .padding(.horizontal, 16)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 8) { content() }
            if let footer {
                Text(footer)
                    .font(.footnote).foregroundStyle(.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
            }
        }
    }

    private var appearancePicker: some View {
        HStack(spacing: 0) {
            ForEach(Appearance.allCases) { a in
                let on = appearanceRaw == a.rawValue
                Button {
                    guard !on else { return }
                    picks += 1
                    withAnimation(.snappy(duration: 0.3)) { appearanceRaw = a.rawValue }
                } label: {
                    Text(a.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(on ? .ink : .ink3)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background {
                            if on {
                                Capsule()
                                    .fill(Theme.sheet)
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
                                    .matchedGeometryEffect(id: "thumb", in: segment)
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

    private func labelled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.footnote.weight(.medium)).foregroundStyle(.ink3)
                .padding(.horizontal, 16)
            content()
        }
    }

    private func segmented(_ options: [(value: String, title: String)], _ selection: Binding<String>, id: String) -> some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let on = selection.wrappedValue == option.value
                Button {
                    guard !on else { return }
                    picks += 1
                    withAnimation(.snappy(duration: 0.3)) { selection.wrappedValue = option.value }
                } label: {
                    Text(option.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? .ink : .ink3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background {
                            if on {
                                Capsule()
                                    .fill(Theme.sheet)
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
                                    .matchedGeometryEffect(id: id, in: segment)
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

    private var speechAccentPicker: some View {
        HStack(spacing: 0) {
            ForEach(SpeechAccent.allCases, id: \.self) { a in
                let on = speechAccentRaw == a.rawValue
                Button {
                    guard !on else { return }
                    picks += 1
                    withAnimation(.snappy(duration: 0.3)) { speechAccentRaw = a.rawValue }
                    Speaker.say("pronunciation")
                } label: {
                    Text(a.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? .ink : .ink3)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background {
                            if on {
                                Capsule()
                                    .fill(Theme.sheet)
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
                                    .matchedGeometryEffect(id: "accentThumb", in: segment)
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

    private var accentPicker: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: 14) {
                ForEach(Accent.allCases) { a in
                    let on = accentRaw == a.rawValue
                    Button {
                        guard !on else { return }
                        picks += 1
                        withAnimation(.snappy(duration: 0.3)) { accentRaw = a.rawValue }
                    } label: {
                        Circle()
                            .fill(a.fill)
                            .frame(width: 44, height: 44)
                            .overlay { Circle().strokeBorder(Color.ink.opacity(0.14), lineWidth: 1) }
                            .overlay {
                                if on {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(a.glyph)
                                        .transition(.blurReplace)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(a.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Text((Accent(rawValue: accentRaw) ?? .ink).title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.ink3)
                .contentTransition(.opacity)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 8)
        .background(Theme.row, in: Self.rowShape)
    }

    private func engineRow(_ e: Engine) -> some View {
        let on = engineRaw == e.rawValue
        return Button {
            guard !on else { return }
            picks += 1
            engineRaw = e.rawValue
        } label: {
            MenuRow(systemImage: e.symbol, title: e.shortTitle, subtitle: subtitle(e)) {
                check(on)
            }
            .background(Theme.row, in: Self.rowShape)
            .transaction { $0.animation = nil }
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func subtitle(_ e: Engine) -> String {
        switch e {
        case .automatic: "The best one available"
        case .apple: AppleExplainer.isAvailable ? "Apple Intelligence · Available" : "Apple Intelligence · Unavailable"
        case .cloud:
            if let mine = AIConfig.userExplainer, aiRevision >= 0 { "\(mine.provider.title) · \(mine.shortModel)" } else { "Add a key below" }
        case .templates: "Dictionary text, no AI"
        }
    }

    private var aiFooter: String {
        var text = "Automatic uses your API key when you’ve added one, then Apple’s on-device model, then plain dictionary text."
        #if DEBUG
        if AIConfig.bundledGroq != nil { text += " Debug builds fall back to the Groq key in app/.env." }
        #endif
        return text
    }

    private var keyFooter: String {
        let p = Provider(rawValue: aiProvider) ?? .openai
        return "Saved in this iPhone’s Keychain and sent only to \(p.title). Get a key at \(p.keyPage)."
    }
}

private struct HoldButton<Label: View>: View {
    let onTap: () -> Void
    let onHold: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var pressing = false

    var body: some View {
        label()
            .scaleEffect(pressing ? 0.97 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: pressing)
            .onTapGesture(perform: onTap)
            .onLongPressGesture(minimumDuration: 0.4, maximumDistance: 12, perform: onHold) {
                pressing = $0
            }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, onTap)
    }
}

struct CountedName: View {
    let name: String
    let count: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        layout {
            Text(name).font(.headline).foregroundStyle(.ink)
                .lineLimit(large ? 3 : 1)
            if let count {
                Text(count.formatted()).font(.body).foregroundStyle(.ink3)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }
}

private struct MenuRow<Icon: View, Trailing: View>: View {
    let title: String
    var subtitle: String?
    var count: Int?
    @ViewBuilder var icon: () -> Icon
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            icon().frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                CountedName(name: title, count: count)
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.ink3)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 60)
        .padding(.vertical, subtitle == nil ? 0 : 6)
        .contentShape(Rectangle())
    }
}

private extension MenuRow where Icon == MenuSymbol {
    init(systemImage: String, title: String, subtitle: String? = nil, count: Int? = nil,
         @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, subtitle: subtitle, count: count,
                  icon: { MenuSymbol(name: systemImage) }, trailing: trailing)
    }
}

@Observable
private final class ModelCatalog {
    enum Status: Equatable { case idle, loading, ready, failed(String) }
    var models: [String] = []
    var model = ""
    var status = Status.idle

    func choose(_ m: String, for provider: Provider) {
        model = m
        UserDefaults.standard.set(m, forKey: AIConfig.modelKey(provider))
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: AIConfig.revisionKey) + 1, forKey: AIConfig.revisionKey)
    }
}

private struct APIKeySection: View {
    let catalog: ModelCatalog
    let onBrowse: () -> Void
    @AppStorage(AIConfig.providerKey) private var providerRaw = Provider.openai.rawValue
    @AppStorage(AIConfig.revisionKey) private var revision = 0
    @State private var key = ""

    private var provider: Provider { Provider(rawValue: providerRaw) ?? .openai }
    private var searchable: Bool { provider == .openrouter || catalog.models.count > 20 }
    private var pickable: Bool { catalog.status == .ready && !catalog.models.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MenuRow(systemImage: "server.rack", title: "Provider") {
                trailing(provider.title, menu: true)
            }
            .background(Theme.row, in: MenuView.rowShape)
            .overlay {
                Menu {
                    Picker("Provider", selection: $providerRaw) {
                        ForEach(Provider.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                } label: {
                    Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                }
                .tint(.primary)
            }
            .accessibilityLabel("Provider, \(provider.title)")

            HStack(spacing: 12) {
                MenuSymbol(name: "key").frame(width: 24)
                SecureField("\(provider.title) API key", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.body)
                    .foregroundStyle(.ink)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
            .background(Theme.row, in: MenuView.rowShape)

            modelRow

            if case .failed(let message) = catalog.status {
                Text(message)
                    .font(.footnote).foregroundStyle(.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
            }
        }
        .onAppear { key = KeyStore.key(for: provider) }
        .onChange(of: providerRaw) {
            catalog.models = []
            catalog.status = .idle
            key = KeyStore.key(for: provider)
            revision += 1
        }
        .onChange(of: key) {
            guard key != KeyStore.key(for: provider) else { return }
            KeyStore.set(key, for: provider)
            catalog.models = []
            catalog.status = .idle
            revision += 1
        }
        .task(id: "\(providerRaw)|\(key)") { await loadModels() }
    }

    @ViewBuilder private var modelRow: some View {
        let row = MenuRow(systemImage: "cpu", title: "Model") {
            trailing(modelLabel, menu: pickable, chevron: searchable ? "chevron.right" : "chevron.up.chevron.down")
        }
        .background(Theme.row, in: MenuView.rowShape)
        if pickable, searchable {
            Button(action: onBrowse) { row }
                .buttonStyle(PressStyle(pressedScale: 0.97))
                .accessibilityLabel("Model, \(modelLabel)")
        } else {
            row
                .overlay {
                    if pickable {
                        Menu {
                            Picker("Model", selection: Binding(get: { catalog.model }, set: { catalog.choose($0, for: provider) })) {
                                ForEach(catalog.models, id: \.self) { Text($0).tag($0) }
                            }
                        } label: {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                        }
                        .tint(.primary)
                    }
                }
                .accessibilityLabel("Model, \(modelLabel)")
        }
    }

    private var modelLabel: String {
        switch catalog.status {
        case .idle: key.trimmingCharacters(in: .whitespaces).isEmpty ? "Add a key first" : ""
        case .loading: "Loading…"
        case .failed: "Couldn’t load"
        case .ready: catalog.models.isEmpty ? "None found" : catalog.model
        }
    }

    private func trailing(_ text: String, menu: Bool, chevron: String = "chevron.up.chevron.down") -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(.body).foregroundStyle(.ink3)
                .lineLimit(1).truncationMode(.middle)
            if menu {
                Image(systemName: chevron)
                    .font(.caption.weight(.semibold)).foregroundStyle(.ink3)
            }
        }
    }

    private func loadModels() async {
        let p = provider
        let typed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { catalog.status = .idle; catalog.models = []; return }
        if catalog.status == .ready, !catalog.models.isEmpty { return }
        do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
        catalog.status = .loading
        do {
            let list = try await AIConfig.models(p, key: typed)
            guard !Task.isCancelled else { return }
            catalog.models = list
            let saved = UserDefaults.standard.string(forKey: AIConfig.modelKey(p)) ?? ""
            let pick = list.contains(saved) ? saved : (p.preferred(in: list) ?? saved)
            if !pick.isEmpty { catalog.choose(pick, for: p) }
            catalog.status = .ready
        } catch {
            guard !Task.isCancelled else { return }
            catalog.status = .failed(error.localizedDescription)
        }
    }
}

private struct MenuSymbol: View {
    let name: String
    var body: some View {
        Image(systemName: name).font(.body).foregroundStyle(.ink3)
    }
}

private extension Engine {
    var shortTitle: String {
        switch self {
        case .automatic: "Automatic"
        case .apple: "On-device"
        case .cloud: "Your API key"
        case .templates: "Templates"
        }
    }

    var symbol: String {
        switch self {
        case .automatic: "sparkles"
        case .apple: "iphone"
        case .cloud: "key"
        case .templates: "text.book.closed"
        }
    }
}
