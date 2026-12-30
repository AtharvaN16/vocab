import SwiftUI

@MainActor @Observable
final class DescribeSession: Identifiable {
    enum Step { case writing, finding, cards, leaving }
    enum Label { case find, found, save }

    nonisolated let id = UUID()
    let line: DescribeLine
    let grid: DescribeGrid
    let wait = DescribeWait()

    var text = ""
    var menu = false
    private(set) var step = Step.writing
    private(set) var focus = false
    private(set) var opened = 0.0
    private(set) var arrow = 1.0
    private(set) var lifted: CGFloat = 0
    private(set) var grown = 0.0
    private(set) var dimmed = 0.0
    private(set) var lit = false
    private(set) var from = 0.88
    private(set) var sentence = 1.0
    private(set) var said: [Label: Double] = [.find: 1]
    private(set) var counted = 0.0
    private(set) var slid = 0.0
    private(set) var white = 1.0
    private(set) var keyUp = true
    private(set) var keyboard: CGFloat = 0
    private(set) var noKeyboard = false
    private(set) var ground = 0.0
    private(set) var title = 0.0
    private(set) var fog = 0.0
    private(set) var sides = 0.0
    private(set) var sidesIn = 0.0
    private(set) var hint = 0.0
    private(set) var more = false
    private(set) var asking = 0.0
    private(set) var foot = 1.0
    private(set) var gone = 1.0
    private(set) var shrunk = 0.0
    private(set) var tray = 0.0
    private(set) var named = 0.0
    private(set) var tile: CGRect?
    var made: StackTile?

    @ObservationIgnored var calm = false
    @ObservationIgnored var find: (DescribeRequest, @escaping (Int) -> Void) async throws -> [DescribedWord] = { _, _ in [] }
    @ObservationIgnored var cover: (Backdrop.Depth?) -> Void = { _ in }
    @ObservationIgnored var warn: (String) -> Void = { _ in }
    @ObservationIgnored var done: () -> Void = {}
    @ObservationIgnored private var search: Task<Void, Never>?
    @ObservationIgnored private var words: [DescribedWord] = []
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private let home: CGFloat

    static let shrink = Animation.spring(duration: 0.5, bounce: 0)
    static let keyboardMove = Animation.spring(duration: 0.344, bounce: 0)
    static let ideaInk = 0.30
    static let leastWait = 0.6

    init(line: DescribeLine, grid: DescribeGrid) {
        self.line = line
        self.grid = grid
        home = line.frame.isEmpty ? 0 : line.frame.minY - grid.layout.line
        lifted = home
    }

    var keyY: CGFloat {
        let layout = grid.layout
        guard keyUp else { return layout.keyY }
        if keyboard > 0 { return layout.size.height - keyboard - 44 }
        return noKeyboard ? layout.keyY : layout.size.height + 2 * DescribeLayout.key
    }

    var ready: String? {
        let words = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return words.contains(where: \.isLetter) ? words : nil
    }

    var count: Int { step == .finding ? wait.shown : grid.shelf.ids.count }

    func begin(calm: Bool) {
        self.calm = calm
        grid.calm = calm
        line.away = true
        line.hold()
        after(DescribeGrid.frame) { my in
            my.line.settle()
            my.write()
            withAnimation(.strongEaseOut(0.3)) { my.cover(.dim) }
            withAnimation(.strongEaseOut(0.15)) { my.arrow = 0 }
            withAnimation(.spring(duration: 0.5, bounce: 0)) { my.lifted = 0 }
        }
    }

    private func write() {
        step = .writing
        focus = true
        withAnimation(.linear(duration: 0.2)) { opened = 1 }
        withAnimation(.strongEaseOut(0.24)) { sentence = 1 }
        if keyboard > 0 { withAnimation(.spring(duration: 0.44, bounce: 0)) { keyUp = true } }
        after(0.7) { my in
            guard my.step == .writing, my.keyboard == 0 else { return }
            withAnimation(Self.keyboardMove) { my.noKeyboard = true }
        }
    }

    func keyboard(_ height: CGFloat) {
        guard height != keyboard else { return }
        withAnimation(Self.keyboardMove) {
            keyboard = height
            if step == .writing, height > 0 { keyUp = true }
        }
    }

    func send() {
        guard step == .writing, opened > 0 else { return }
        let own = ready, description = own ?? line.idea
        turn += 1
        text = description
        from = own == nil ? Self.ideaInk : 0.88
        dimmed = 0
        lit = true
        step = .finding
        focus = false
        noKeyboard = false
        wait.reset()
        wait.full = { [weak self] in self?.found() }
        after(DescribeGrid.frame) { my in
            withAnimation(.easeInOut(duration: 0.34)) { my.dimmed = 1 }
        }
        withAnimation(.spring(duration: 0.44, bounce: 0)) { keyUp = false }
        withAnimation(.easeInOut(duration: 0.26)) { white = 0 }
        withAnimation(.spring(duration: 0.36, bounce: 0)) { grown = 1 }
        after(0.34) { $0.wait.begin() }
        look(for: description)
    }

    func heardFirst() {
        guard step == .finding else { return }
        slid = 0
        say(.found)
    }

    private func look(for description: String) {
        let request = DescribeRequest(description: description, seen: grid.seen(for: description))
        let mine = turn, began = CACurrentMediaTime()
        search?.cancel()
        search = Task { [weak self, find] in
            do {
                let words = try await find(request) { heard in
                    guard let self, self.turn == mine else { return }
                    self.wait.hear(heard)
                }
                guard let self, self.turn == mine, !Task.isCancelled else { return }
                guard !words.isEmpty else { return await self.fall(DescribeWords.none, since: began, mine) }
                self.words = words
                self.wait.finish(words.count)
            } catch {
                await self?.fall(ClosestWord.message(for: error), since: began, mine)
            }
        }
    }

    private func fall(_ message: String, since began: Double, _ mine: Int) async {
        let rest = Self.leastWait - (CACurrentMediaTime() - began)
        if rest > 0 { try? await Task.sleep(for: .seconds(rest)) }
        guard turn == mine, step == .finding, !Task.isCancelled else { return }
        warn(message)
        rewrite()
    }

    private func rewrite() {
        turn += 1
        wait.stop()
        say(.find)
        from = 0.88
        withAnimation(.easeInOut(duration: 0.2)) {
            white = 1
            dimmed = 0
        }
        withAnimation(.spring(duration: 0.3, bounce: 0)) { grown = 0 }
        write()
        after(0.22) { $0.lit = false }
    }

    private func found() {
        after(0.08) { $0.reveal() }
    }

    private func reveal() {
        turn += 1
        let words = words, again = !grid.runs.isEmpty
        step = .cards
        grid.open = true
        grid.deal(words, for: text)
        say(.save)
        withAnimation(.easeInOut(duration: 0.28)) { slid = 1 }
        withAnimation(.easeInOut(duration: 0.26)) { white = 1 }
        withAnimation(.strongEaseOut(0.24)) {
            sentence = 0
            fog = 0
        }
        withAnimation(.easeInOut(duration: 0.24)) { ground = 1 }
        withAnimation(.easeInOut(duration: 0.3).delay(0.14)) { title = 1 }
        after(0.4) { my in
            my.cover(nil)
            my.lit = false
            my.grown = 0
            my.dimmed = 0
        }
        after(0.5) { my in
            my.grid.crosses(true)
            my.showSides(true)
        }
        after(1.05) { my in
            withAnimation(.linear(duration: 0.35)) { my.hint = 1 }
        }
        if !again { after(1.2) { $0.grid.pull() } }
    }

    private func showSides(_ on: Bool) {
        withAnimation(on ? .strongEaseOut(0.12) : .strongEaseOut(0.14).delay(calm ? 0 : 0.04)) { sidesIn = on ? 1 : 0 }
        withAnimation(calm ? nil : .spring(duration: on ? 0.46 : 0.3, bounce: 0)) { sides = on ? 1 : 0 }
    }

    private func say(_ next: Label) {
        guard said[next] != 1 else { return }
        withAnimation(.linear(duration: 0.12)) {
            for label in said.keys where label != next { said[label] = 0 }
            if next == .find { counted = 0 }
        }
        withAnimation(.linear(duration: 0.16).delay(0.12)) {
            said[next] = 1
            if next != .find { counted = 1 }
        }
    }

    func edit() {
        guard step == .cards, let run = grid.run else { return }
        turn += 1
        search?.cancel()
        text = run.description
        lit = false
        grown = 0
        from = 0.88
        grid.open = false
        cover(nil)
        showSides(false)
        say(.find)
        ask(false)
        withAnimation(.strongEaseOut(0.2)) {
            title = 0
            hint = 0
        }
        withAnimation(.strongEaseOut(0.3)) { fog = 1 }
        write()
    }

    func findMore() {
        guard step == .cards, !more, let run = grid.run, grid.canFindMore else { return }
        ask(true)
        let request = DescribeRequest(description: run.description, count: DescribeRequest.more, seen: run.seen)
        let mine = turn, began = CACurrentMediaTime()
        search = Task { [weak self, find] in
            var words: [DescribedWord] = [], problem: String?
            do { words = try await find(request) { _ in } } catch { problem = ClosestWord.message(for: error) }
            let rest = Self.leastWait - (CACurrentMediaTime() - began)
            if rest > 0 { try? await Task.sleep(for: .seconds(rest)) }
            guard let self, self.turn == mine, !Task.isCancelled else { return }
            self.ask(false)
            if let problem { return self.warn(problem) }
            guard !words.isEmpty else {
                self.grid.exhaust()
                return self.warn("No more words")
            }
            self.grid.add(words)
            self.grid.crosses(true)
        }
    }

    private func ask(_ on: Bool) {
        more = on
        withAnimation(.linear(duration: 0.28)) { asking = on ? 1 : 0 }
    }

    func tapAway() {
        if step == .writing, ready == nil || !grid.runs.isEmpty && text == grid.run?.description { close() }
    }

    func close() {
        switch step {
        case .leaving: return
        case .cards: vanish()
        case .writing, .finding: grid.runs.isEmpty ? goHome() : goBack()
        }
    }

    private func halt() {
        turn += 1
        search?.cancel()
        search = nil
        wait.stop()
        focus = false
    }

    private func goBack() {
        halt()
        step = .cards
        grid.open = true
        say(.save)
        withAnimation(.easeInOut(duration: 0.28)) { slid = 1 }
        withAnimation(.spring(duration: 0.44, bounce: 0)) { keyUp = false }
        withAnimation(.easeInOut(duration: 0.26)) { white = 1 }
        withAnimation(.strongEaseOut(0.24)) {
            sentence = 0
            fog = 0
        }
        withAnimation(.easeInOut(duration: 0.24)) { title = 1 }
        withAnimation(.linear(duration: 0.3)) { hint = 1 }
        showSides(true)
        after(0.3) { my in
            my.lit = false
            my.grown = 0
        }
    }

    private func goHome() {
        halt()
        step = .leaving
        noKeyboard = false
        withAnimation(Self.keyboardMove) {
            keyUp = true
            keyboard = 0
        }
        withAnimation(.linear(duration: 0.2)) { opened = 0 }
        withAnimation(.spring(duration: 0.3, bounce: 0)) { grown = 0 }
        withAnimation(.strongEaseOut(0.2).delay(0.08)) { arrow = 1 }
        withAnimation(.spring(duration: 0.4, bounce: 0)) { lifted = home }
        withAnimation(.strongEaseOut(0.3)) { cover(nil) }
        after(0.5) { my in
            my.line.away = false
            my.done()
        }
    }

    private func vanish() {
        halt()
        step = .leaving
        grid.open = false
        cover(nil)
        line.away = false
        withAnimation(.easeInOut(duration: 0.3)) { gone = 0 }
        after(0.34) { $0.done() }
    }

    func clear() {
        halt()
        step = .leaving
        grid.pick()
        cover(nil)
        line.away = false
        withAnimation(.strongEaseOut(0.14)) {
            foot = 0
            title = 0
            hint = 0
            sidesIn = 0
        }
    }

    func hang(on tile: CGRect) { self.tile = tile }

    func shrink(fan: Int) {
        guard let tile else { return }
        grid.leave(to: tile, fan: fan)
        withAnimation(Self.shrink) { shrunk = 1 }
        withAnimation(.easeInOut(duration: 0.2)) { tray = 1 }
        withAnimation(.linear(duration: 0.22).delay(0.26)) { named = 1 }
    }

    func dissolve() {
        withAnimation(.easeInOut(duration: 0.3)) { gone = 0 }
    }

    func stop() {
        search?.cancel()
        wait.stop()
    }

    private func after(_ seconds: Double, _ act: @escaping (DescribeSession) -> Void) {
        let mine = turn
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, self.turn == mine else { return }
            act(self)
        }
    }
}

extension DescribeSession: Equatable {
    nonisolated static func == (a: DescribeSession, b: DescribeSession) -> Bool { a === b }
}
