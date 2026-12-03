import SwiftUI
import SwiftData

struct SearchPick: Identifiable, Equatable {
    var text: String
    var note: String?
    var id: String { text }
}

struct SearchView: View {
    var onClose: () -> Void
    @Binding var pick: SearchPick?
    @Binding var question: String?
    @Binding var parked: Bool
    @Binding var askRequest: String?

    @AppStorage("recentSearches") private var recentRaw = ""
    @Environment(\.sheetParkProgress) private var parkProgress
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.sheetBottomPadding) private var sheetBottomPadding
    private let cornerInset: CGFloat = 10

    @State private var query = ""
    @State private var suggestions: [String] = []
    @State private var suggestionsFor = ""
    @FocusState private var focused: Bool
    @State private var lastSubmit = Date.distantPast
    @State private var explicitAsk = false
    @State private var showHistory = false
    @State private var confirmClear = false

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var recents: [String] { recentRaw.split(separator: "\n").map(String.init) }

    var body: some View {
        ZStack(alignment: .top) {
            if showHistory {
                history.transition(.blurFade)
            } else {
                VStack(spacing: 0) { header; typing }.transition(.blurFade)
            }
        }
        .frame(maxHeight: .infinity)
        .animation(.smooth(duration: 0.3), value: showHistory)
        .preference(key: SheetPanDisabledKey.self, value: showHistory)
        .confirmationDialog("Delete all search history?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Delete all", role: .destructive) { recentRaw = "" }
        }
        .opacity(1 - parkProgress)
        .onAppear { focused = true }
        .onChange(of: pick) { _, p in
            if p == nil, !parked, !showHistory { focused = true }
        }
        .overlay(alignment: .topLeading) { FormingWarmup() }
        .onChange(of: parked) { _, isParked in
            if isParked {
                focused = false
                if explicitAsk {
                    explicitAsk = false
                } else if !trimmed.isEmpty, trimmed != question {
                    remember(trimmed)
                    question = trimmed
                }
                clearBox()
            }
        }
        .onChange(of: askRequest) { _, request in
            guard let request else { return }
            askRequest = nil
            ask(request)
        }
        .task(id: trimmed) {
            let q = trimmed
            guard !q.isEmpty, !q.contains(" ") else {
                suggestions = []
                suggestionsFor = q
                return
            }
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let found = (try? await Wiktionary.suggestions(for: q)) ?? []
            guard !Task.isCancelled else { return }
            suggestions = Array(found.prefix(Self.maxSuggestions))
            suggestionsFor = q
        }
    }

    @ViewBuilder private var header: some View {
        if showHistory {
            SheetHeader(leading: .back, title: "History", onLeading: closeHistory)
        } else {
            SheetHeader(leading: .close, onLeading: close) {
                SheetIconButton(systemImage: "clock", label: "Search history") {
                    focused = false
                    showHistory = true
                }
            }
        }
    }

    private var history: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    if recents.isEmpty {
                        Text("Words and questions you search show up here.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.ink4)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 32)
                            .transition(.opacity.animation(.strongEaseOut(0.2)))
                    }
                    ForEach(recents, id: \.self) { r in
                        historyRow(r)
                            .transition(.asymmetric(insertion: .identity, removal: .blurFade))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .sheetEdgeFade { header }

            if !recents.isEmpty {
                Button { confirmClear = true } label: {
                    Text("Delete all")
                        .font(.headline)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.red.opacity(0.14), in: Theme.actionShape)
                        .contentShape(Theme.actionShape)
                }
                .buttonStyle(PressStyle())
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .padding(.bottom, 14 - sheetBottomPadding)
                .transition(.blurFade)
            }
        }
        .animation(.smooth(duration: 0.3), value: recents)
    }

    private func historyRow(_ r: String) -> some View {
        let isQuestion = r.contains(" ") || r.hasSuffix("?")
        return HStack(spacing: 4) {
            Button {
                showHistory = false
                isQuestion ? ask(r) : open(r)
            } label: {
                Text(r)
                    .font(.headline).foregroundStyle(.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())

            Button { forget(r) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.ink3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Remove \(r) from history")
        }
        .padding(.leading, 8)
    }

    private func forget(_ entry: String) {
        recentRaw = recents.filter { $0 != entry }.joined(separator: "\n")
    }

    private func closeHistory() {
        showHistory = false
        focused = true
    }

    private var typing: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 26) {
                        field
                        list
                    }
                    .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0),
                               value: trimmed.isEmpty)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
                .scrollDismissesKeyboard(.never)
                .scrollBounceBehavior(.basedOnSize)
                .sheetEdgeFade()
            }
            controls
                .padding(.horizontal, cornerInset)
                .padding(.bottom, cornerInset - sheetBottomPadding)
        }
    }

    private var field: some View {
        TextField("", text: $query,
                  prompt: Text("Search a word").foregroundStyle(.ink4),
                  axis: .vertical)
            .focused($focused)
            .font(.system(size: 26, weight: .bold))
            .multilineTextAlignment(.center)
            .lineLimit(1...6)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .onSubmit(submit)
            .onChange(of: query) { _, q in
                guard q.contains("\n") else { return }
                query = q.replacingOccurrences(of: "\n", with: "")
                submit()
            }
            .accessibilityLabel("Search a word")
    }

    private var noMatch: Bool {
        !trimmed.isEmpty && !trimmed.contains(" ") && suggestionsFor == trimmed && suggestions.isEmpty
    }

    private static let maxSuggestions = 4

    private var list: some View {
        ZStack(alignment: .top) {
            if !trimmed.isEmpty {
                VStack(spacing: 18) {
                    ForEach(0..<Self.maxSuggestions, id: \.self) { _ in row("Placeholder") {} }
                }
                .hidden()
                .accessibilityHidden(true)
            }
            shownList
        }
    }

    @ViewBuilder
    private var shownList: some View {
        VStack(spacing: 18) {
            if trimmed.isEmpty {
                Text("Type a word. For anything else, ask AI.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.ink4)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .transition(.hint)
            } else if noMatch {
                Text("No dictionary match")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.ink4)
                    .transition(.hint)
            } else {
                ForEach(suggestions.indices, id: \.self) { i in
                    let s = suggestions[i]
                    row(s, lead: i == 0) { open(s) }
                        .transition(.suggestion)
                }
            }
        }
    }

    private func row(_ title: String, lead: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(lead ? AnyShapeStyle(Color.ink) : AnyShapeStyle(Color.ink3))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var controls: some View {
        HStack {
            Spacer(minLength: 0)
            Button { ask(trimmed) } label: {
                Label { Text("Ask AI") } icon: { AISparkle(size: 18) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(Theme.control, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
    }

    private func submit() {
        guard Date.now.timeIntervalSince(lastSubmit) > 0.4 else { return }
        lastSubmit = .now
        let t = trimmed
        guard !t.isEmpty else { return }
        open(suggestions.first { $0.lowercased() == t.lowercased() } ?? suggestions.first ?? t)
    }

    private func open(_ word: String) {
        remember(word)
        focused = false
        clearBox()
        pick = SearchPick(text: word)
    }

    private func ask(_ raw: String) {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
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

private extension AnyTransition {
    static var suggestion: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.strongEaseOut(0.15)),
                    removal: .opacity.animation(.strongEaseOut(0.12)))
    }

    static var hint: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.strongEaseOut(0.2)),
                    removal: .opacity.animation(.strongEaseOut(0.1)))
    }
}
