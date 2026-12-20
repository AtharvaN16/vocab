import SwiftUI
import SwiftData

struct MenuView: View {
    @Binding var selected: DeckScope?
    var startOnCollections = false
    var startOnEditCollections = false
    var notify: (String) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]
    @Query private var allWords: [Word]

    @AppStorage("engine") private var engineRaw = Engine.automatic.rawValue
    @AppStorage(AIConfig.providerKey) private var aiProvider = Provider.openai.rawValue
    @AppStorage(AIConfig.revisionKey) private var aiRevision = 0

    private enum Page { case menu, collections, editCollections, models }
    @State private var catalog = ModelCatalog()
    @State private var modelQuery = ""
    @State private var page = Page.menu
    @AppStorage("speechAccent") private var speechAccentRaw = SpeechAccent.american.rawValue
    @AppStorage(WordPageStyle.key) private var wordPageRaw = WordPageStyle.standard
    @AppStorage(EdgePillTone.key) private var edgePillToneRaw = EdgePillTone.standard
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
        .animation(.spring(duration: 0.3, bounce: 0), value: page)
        .sensoryFeedback(.selection, trigger: picks)
        .sensoryFeedback(.impact(weight: .medium), trigger: holds)
        .onAppear {
            if startOnEditCollections { page = .editCollections } else if startOnCollections { page = .collections }
        }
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

            section("Pronunciation") { speechAccentPicker }

            #if DEBUG
            section("Word page") {
                segmented([(WordPageStyle.row.rawValue, "Row"), (WordPageStyle.stackEdge.rawValue, "Stack + Edge")],
                          $wordPageRaw, id: "wordPageThumb")
                segmented([(EdgePillTone.grey.rawValue, "Grey pill"), (EdgePillTone.black.rawValue, "Black pill")],
                          $edgePillToneRaw, id: "edgePillToneThumb")
            }
            #endif

            section("AI", footer: aiFooter) {
                ForEach(Engine.allCases) { engineRow($0) }
            }

            section("Your API key", footer: keyFooter, alert: keyAlert) {
                APIKeySection(catalog: catalog) { modelQuery = ""; page = .models }
            }

            section("Your words", footer: "Saved as a file you can keep in Files or iCloud Drive.") {
                BackupRows(rowShape: Self.rowShape, notify: notify)
            }

            #if DEBUG
            section("Dictionary", footer: "Until then, search looks words up live on Wiktionary. Saved words always work offline.") {
                MenuRow(systemImage: "arrow.down.circle.fill", title: "Offline dictionary", disabled: true) {
                    Text("Not in PoC").font(.body).foregroundStyle(.ink5)
                }
                .background(Theme.row, in: Self.rowShape)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Not available yet")
            }
            #endif

            section("About", footer: SupportLinks.version) {
                aboutLink("Privacy Policy", systemImage: "hand.raised.fill", url: SupportLinks.privacyPolicy)
                aboutLink("Terms of Use", systemImage: "doc.text.fill", url: SupportLinks.terms)
                aboutLink("Support", systemImage: "questionmark.circle.fill", url: SupportLinks.support)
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

    private func aboutLink(_ title: String, systemImage: String, url: URL) -> some View {
        Link(destination: url) {
            MenuRow(systemImage: systemImage, title: title) {
                Image(systemName: "arrow.up.right")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.ink4)
            }
            .background(Theme.row, in: Self.rowShape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .accessibilityHint("Opens in Safari")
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

    private func section<Content: View>(_ title: String, footer: String? = nil, alert: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Theme.labelFont).foregroundStyle(.ink3)
                .padding(.horizontal, 16)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 8) { content() }
            if let footer {
                ZStack(alignment: .topLeading) {
                    Text(footer)
                        .opacity(alert == nil ? 1 : 0)
                        .blur(radius: alert == nil ? 0 : 2)
                    Text(alert ?? " ")
                        .opacity(alert == nil ? 0 : 1)
                        .blur(radius: alert == nil ? 2 : 0)
                        .accessibilityHidden(alert == nil)
                }
                .font(.footnote).foregroundStyle(.ink3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.top, 2)
                .animation(.strongEaseOut(0.25), value: alert)
            }
        }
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

    private func engineRow(_ e: Engine) -> some View {
        let on = engineRaw == e.rawValue
        return Button {
            guard !on else { return }
            picks += 1
            engineRaw = e.rawValue
        } label: {
            MenuRow(systemImage: e.symbol, title: e.shortTitle, subtitle: on ? subtitle(e) : nil) {
                check(on)
            }
            .background(Theme.row, in: Self.rowShape)
            .transaction { $0.animation = nil }
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(on ? "" : subtitle(e))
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

    private var keyAlert: String? {
        if case .failed(let message) = catalog.status { message } else { nil }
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
    var tone: Color = .ink
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        layout {
            Text(name).font(.headline).foregroundStyle(tone)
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
    var disabled = false
    @ViewBuilder var icon: () -> Icon
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            icon().frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                CountedName(name: title, count: count, tone: disabled ? .ink4 : .ink)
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
    init(systemImage: String, title: String, subtitle: String? = nil, count: Int? = nil, disabled: Bool = false,
         @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, subtitle: subtitle, count: count, disabled: disabled,
                  icon: { MenuSymbol(name: systemImage, tone: disabled ? .ink4 : .ink3) }, trailing: trailing)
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
        let row = MenuRow(systemImage: "cpu.fill", title: "Model") {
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
    var tone: Color = .ink3
    var body: some View {
        Image(systemName: name).font(.body).foregroundStyle(tone)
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
        case .cloud: "key.fill"
        case .templates: "text.book.closed.fill"
        }
    }
}

private struct BackupRows: View {
    var rowShape: RoundedRectangle
    var notify: (String) -> Void

    @Environment(\.modelContext) private var context
    @State private var document: BackupDocument?
    @State private var exportCount = 0
    @State private var exporting = false
    @State private var importing = false

    var body: some View {
        Button { export() } label: {
            MenuRow(systemImage: "square.and.arrow.up.fill", title: "Back up words") { EmptyView() }
                .background(Theme.row, in: rowShape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: BackupCodec.fileName(for: .now)) { result in
            switch result {
            case .success: notify(exportCount == 1 ? "Backed up 1 word" : "Backed up \(exportCount) words")
            case .failure: notify("Couldn't save the backup.")
            }
        }

        Button { importing = true } label: {
            MenuRow(systemImage: "square.and.arrow.down.fill", title: "Restore from backup") { EmptyView() }
                .background(Theme.row, in: rowShape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): restore(from: url)
            case .failure: notify("Couldn't open that file.")
            }
        }
    }

    private func export() {
        let order = AllWordsOrder.shared
        do {
            let backup = try BackupCodec.snapshot(context, allWords: AllWordsBackup(sort: order.sort.rawValue,
                                                                                   order: order.order))
            document = BackupDocument(data: try BackupCodec.encode(backup))
            exportCount = backup.words.count
            exporting = true
        } catch {
            notify("Couldn't back up your words.")
        }
    }

    private func restore(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let backup = try BackupCodec.decode(try Data(contentsOf: url))
            let result = try BackupImporter.apply(backup, to: context)
            if let all = result.allWords {
                AllWordsOrder.shared.order = all.order
                AllWordsOrder.shared.sort = WordSort(rawValue: all.sort) ?? .newest
            }
            notify(result.added == 0 && result.updated == 0 ? "Nothing new in this backup"
                   : "Restored \(result.added) new, \(result.updated) updated")
        } catch let error as BackupError {
            notify(error.errorDescription ?? "Couldn't read that file.")
        } catch {
            notify("Couldn't read that file.")
        }
    }
}
