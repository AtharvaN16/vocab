import XCTest

final class AskAIFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var step = 0

    private static let wordPresets = [
        "How would I use it in conversation?",
        "How is it different from its closest synonyms?",
        "Give me three sentences that use it well.",
        "Quiz me on it.",
    ]

    @MainActor
    private func launch(_ extra: [String] = []) {
        continueAfterFailure = true
        app = XCUIApplication()
        let engine = extra.contains("-engine") ? [] : ["-engine", "groq"]
        app.launchArguments = ["-uiTestStore", "-seedDemo", "-noBackfill"] + engine + extra
        app.launch()
        let deck = app.descendants(matching: .any).matching(NSPredicate(format: "value BEGINSWITH 'Card 1 of'")).firstMatch
        XCTAssertTrue(deck.waitForExistence(timeout: 60), "Seeded deck never appeared")
        sleep(1)
    }

    @MainActor
    private func snap(_ name: String) {
        step += 1
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "\(name)-s\(step)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func dump(_ name: String) {
        let labels = app.descendants(matching: .any).allElementsBoundByIndex
            .compactMap { e -> String? in
                let l = e.label
                let y = e.frame.minY.isFinite ? Int(e.frame.minY) : -1
                return l.isEmpty ? nil : "\(e.elementType.rawValue)\t\(y)\t\(l)"
            }
        let text = XCTAttachment(string: labels.joined(separator: "\n"))
        text.name = "\(name)-tree"
        text.lifetime = .keepAlways
        add(text)
    }

    @MainActor
    private func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    @MainActor
    private func drag(from: (CGFloat, CGFloat), to: (CGFloat, CGFloat)) {
        point(from.0, from.1).press(forDuration: 0.05, thenDragTo: point(to.0, to.1),
                                    withVelocity: .fast, thenHoldForDuration: 0.05)
    }

    @MainActor
    private func swipeUpCard() { drag(from: (0.5, 0.45), to: (0.5, 0.05)) }

    @MainActor
    private func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

    @MainActor
    private func any(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @MainActor
    private func composer() -> XCUIElement {
        let p = NSPredicate(format: "placeholderValue == %@", "Ask anything…")
        let tf = app.textFields.matching(p).firstMatch
        return tf.exists ? tf : app.textViews.matching(p).firstMatch
    }

    @MainActor
    @discardableResult
    private func waitForAnswer(followUp: String?, timeout: TimeInterval = 60) -> Bool {
        let thinking = app.descendants(matching: .any)["Thinking"]
        _ = thinking.waitForExistence(timeout: 3)
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: thinking)
        _ = XCTWaiter.wait(for: [gone], timeout: timeout)
        guard let followUp else { sleep(4); return true }
        let ok = button(followUp).waitForExistence(timeout: timeout)
        sleep(1)
        return ok
    }

    @MainActor
    func test01_SwipeUpAsk_PresetFollowUpTyped() {
        launch()
        snap("01-deck")
        swipeUpCard()
        let first = button(Self.wordPresets[0])
        XCTAssertTrue(first.waitForExistence(timeout: 10), "Swipe up did not show the word presets")
        snap("01-ask-presets")
        dump("01-ask-presets")
        first.tap()
        XCTAssertTrue(waitForAnswer(followUp: Self.wordPresets[3]), "No follow-ups after the conversation answer")
        snap("01-answer-conversation")
        dump("01-answer-conversation")
        button(Self.wordPresets[3]).tap()
        XCTAssertTrue(waitForAnswer(followUp: Self.wordPresets[1]), "No follow-ups after the quiz answer")
        snap("01-answer-quiz")
        let field = composer()
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Composer not found")
        field.tap()
        field.typeText("Is it formal or casual?")
        sleep(1)
        snap("01-typed-question-keyboard")
        let send = button("Send")
        if send.exists { send.tap() } else { field.typeText("\n") }
        waitForAnswer(followUp: Self.wordPresets[0])
        snap("01-answer-typed")
        dump("01-answer-typed")
    }

    @MainActor
    func test02_WordPageSparkle() {
        launch()
        point(0.5, 0.4).tap()
        let ask = button("Ask AI")
        XCTAssertTrue(ask.waitForExistence(timeout: 10), "Word page did not open")
        sleep(1)
        snap("02-word-page")
        dump("02-word-page")
        ask.tap()
        XCTAssertTrue(button(Self.wordPresets[0]).waitForExistence(timeout: 10), "Ask from the page showed no presets")
        snap("02-ask-from-page")
        button(Self.wordPresets[1]).tap()
        waitForAnswer(followUp: Self.wordPresets[0])
        snap("02-answer-synonyms")
        dump("02-answer-synonyms")
    }

    @MainActor
    func test03_SearchFindWord_RefineAndAdd() {
        launch()
        button("Add word").tap()
        let field = app.descendants(matching: .any)["Search a word"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Search field missing")
        field.tap()
        field.typeText("a word for someone who never gives up")
        sleep(1)
        snap("03-search-question-keyboard")
        let askAI = button("Ask AI")
        XCTAssertTrue(askAI.waitForExistence(timeout: 5), "Search has no Ask AI button for a question")
        askAI.tap()
        XCTAssertTrue(waitForAnswer(followUp: "More literary"), "Find-a-word showed no refinements")
        snap("03-candidates")
        dump("03-candidates")
        button("More literary").tap()
        waitForAnswer(followUp: "One word only")
        snap("03-candidates-more-literary")
        dump("03-candidates-more-literary")
        let candidate = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[a-z][a-z -]+, .+")).allElementsBoundByIndex
            .first { $0.isHittable }
        XCTAssertNotNil(candidate, "No candidate row to tap")
        guard let candidate else { return }
        let name = candidate.label
        candidate.tap()
        sleep(2)
        snap("03-candidate-sheet")
        dump("03-candidate-sheet")
        let add = button("Add")
        XCTAssertTrue(add.waitForExistence(timeout: 10), "Word sheet for \(name) has no Add")
        add.tap()
        sleep(2)
        snap("03-after-add")
        XCTAssertTrue(any(containing: "Saved").waitForExistence(timeout: 5), "Add did not show Saved for \(name)")
    }

    @MainActor
    func test04_SearchWord_SubjectAsk() {
        launch()
        button("Add word").tap()
        let field = app.descendants(matching: .any)["Search a word"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("petrichor\n")
        let askAI = button("Ask AI")
        XCTAssertTrue(askAI.waitForExistence(timeout: 15), "Searched word card has no Ask AI")
        sleep(2)
        snap("04-word-sheet")
        askAI.tap()
        XCTAssertTrue(any(containing: "What would you like to know about").waitForExistence(timeout: 10),
                      "Subject heading missing")
        snap("04-subject-presets")
        dump("04-subject-presets")
        button("Where does it come from?").tap()
        waitForAnswer(followUp: "How would I use it in conversation?")
        snap("04-answer-origin")
        dump("04-answer-origin")
    }

    @MainActor
    func test05_Templates_ExampleAndWordPills() {
        launch(["-engine", "templates"])
        let cards = app.descendants(matching: .any).matching(NSPredicate(format: "value BEGINSWITH 'Card 1 of'")).firstMatch
        let before = cards.value as? String
        swipeUpCard()
        XCTAssertTrue(button(Self.wordPresets[2]).waitForExistence(timeout: 10))
        button(Self.wordPresets[2]).tap()
        waitForAnswer(followUp: Self.wordPresets[0])
        snap("05-template-sentences")
        dump("05-template-sentences")
        let examplePill = button("Add this example")
        XCTAssertTrue(examplePill.waitForExistence(timeout: 5), "Template sentences have no example pill")
        if examplePill.exists {
            examplePill.tap()
            sleep(1)
            snap("05-example-forming")
            sleep(3)
            snap("05-example-after")
            XCTAssertTrue(button("Example added").waitForExistence(timeout: 5), "Example pill never showed Example added")
        }
        button(Self.wordPresets[1]).tap()
        waitForAnswer(followUp: Self.wordPresets[0])
        snap("05-template-synonyms")
        dump("05-template-synonyms")
        let wordPill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add ' AND label ENDSWITH 'to your deck'")).firstMatch
        if wordPill.waitForExistence(timeout: 5) {
            let label = wordPill.label
            wordPill.tap()
            sleep(1)
            snap("05-word-forming")
            sleep(3)
            snap("05-word-after")
            let word = label.replacingOccurrences(of: "Add ", with: "").replacingOccurrences(of: " to your deck", with: "")
            XCTAssertTrue(button("\(word), in your deck").waitForExistence(timeout: 5), "Word pill never showed in your deck")
        }
        drag(from: (0.5, 0.25), to: (0.5, 0.95))
        sleep(2)
        let after = cards.value as? String
        snap("05-deck-after-pills")
        XCTAssertNotEqual(before, after, "Deck count unchanged after adding a word pill (\(before))")
        point(0.5, 0.4).tap()
        XCTAssertTrue(button("Ask AI").waitForExistence(timeout: 10))
        sleep(1)
        app.swipeUp()
        sleep(1)
        snap("05-page-examples-after-pill")
        dump("05-page-examples-after-pill")
    }

    @MainActor
    func test06_WordPage_EditWriteWithAI() {
        launch()
        point(0.5, 0.4).tap()
        let edit = button("Edit")
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        sleep(1)
        edit.tap()
        XCTAssertTrue(button("Done").waitForExistence(timeout: 5), "Edit mode did not open")
        sleep(1)
        snap("06-edit-mode")
        dump("06-edit-mode")
        var generated = 0
        for round in 0..<6 {
            let gen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Generate'")).allElementsBoundByIndex
                .first { $0.isHittable && $0.frame.midY > 100 && $0.frame.midY < app.frame.height - 60 }
            if let gen {
                gen.tap()
                let working = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Generating'")).firstMatch
                _ = working.waitForExistence(timeout: 3)
                let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: working)
                _ = XCTWaiter.wait(for: [done], timeout: 60)
                sleep(2)
                generated += 1
                snap("06-generated-\(round)")
            }
            app.swipeUp()
            sleep(1)
        }
        dump("06-after-generate")
        XCTAssertGreaterThan(generated, 0, "No Generate button found in edit mode")
        button("Done").tap()
        sleep(2)
        snap("06-after-done")
        button("Close").tap()
        sleep(2)
        point(0.5, 0.4).tap()
        XCTAssertTrue(button("Edit").waitForExistence(timeout: 10))
        sleep(1)
        snap("06-reopened-top")
        app.swipeUp()
        sleep(1)
        snap("06-reopened-scrolled")
        app.swipeUp()
        sleep(1)
        snap("06-reopened-bottom")
        dump("06-reopened")
    }

    @MainActor
    func test08_AppleOnDevice_PresetAndFollowUp() {
        launch(["-engine", "apple"])
        swipeUpCard()
        XCTAssertTrue(button(Self.wordPresets[0]).waitForExistence(timeout: 10))
        button(Self.wordPresets[0]).tap()
        XCTAssertTrue(waitForAnswer(followUp: Self.wordPresets[3], timeout: 90), "Apple model gave no answer")
        snap("08-apple-conversation")
        dump("08-apple-conversation")
        button(Self.wordPresets[1]).tap()
        waitForAnswer(followUp: Self.wordPresets[0], timeout: 90)
        snap("08-apple-synonyms")
        dump("08-apple-synonyms")
    }

    @MainActor
    func test07_ModelPill() {
        launch()
        swipeUpCard()
        XCTAssertTrue(button(Self.wordPresets[0]).waitForExistence(timeout: 10))
        let pill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Model'")).firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 5), "No model pill")
        snap("07-model-pill-\(pill.label)")
        pill.tap()
        sleep(1)
        snap("07-model-menu")
        dump("07-model-menu")
    }

    @MainActor
    private func openExamplesEditor() {
        point(0.5, 0.4).tap()
        let edit = button("Edit")
        XCTAssertTrue(edit.waitForExistence(timeout: 10), "Word page did not open")
        sleep(1)
        edit.tap()
        XCTAssertTrue(button("Done").waitForExistence(timeout: 5), "Edit mode did not open")
        sleep(1)
        for _ in 0..<5 where !exampleAdds().contains(where: \.isHittable) {
            drag(from: (0.85, 0.5), to: (0.1, 0.5))
            sleep(1)
        }
    }

    @MainActor
    private func exampleAdds() -> [XCUIElement] {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Generate an example'")).allElementsBoundByIndex
    }

    @MainActor
    private func exampleCount() -> Int {
        app.buttons.matching(NSPredicate(format: "label == 'Remove example'")).count
    }

    @MainActor
    func test09_ExamplePlus_GeneratesForItsMeaning() {
        launch()
        openExamplesEditor()
        snap("09-examples-editor")
        dump("09-examples-editor")
        let plus = exampleAdds().first { $0.isHittable }
        XCTAssertNotNil(plus, "No example + in the Examples editor")
        guard let plus else { return }
        let label = plus.label
        let empties = app.staticTexts.matching(NSPredicate(format: "label == 'No examples yet'")).count
        let before = exampleCount()
        plus.tap()
        sleep(1)
        snap("09-generating")
        XCTAssertFalse(app.keyboards.firstMatch.exists, "+ opened a text field instead of generating")
        let added = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in self.exampleCount() > before }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [added], timeout: 60), .completed, "\(label) added no example")
        sleep(2)
        snap("09-generated")
        dump("09-generated")
        XCTAssertEqual(exampleCount(), before + 1, "\(label) should add exactly one example")
        let emptiesAfter = app.staticTexts.matching(NSPredicate(format: "label == 'No examples yet'")).count
        XCTAssertLessThanOrEqual(emptiesAfter, empties)
        button("Done").tap()
        sleep(2)
        snap("09-reading-view")
        dump("09-reading-view")
    }

    @MainActor
    func test10_SearchArchaicSpelling_SavesModernSpelling() {
        launch()
        button("Add word").tap()
        let field = app.descendants(matching: .any)["Search a word"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Search field missing")
        field.tap()
        field.typeText("flabergast\n")
        sleep(3)
        snap("10-searched")
        dump("10-searched")
        XCTAssertTrue(any(containing: "flabbergast").waitForExistence(timeout: 20), "Search did not land on flabbergast")
        let add = button("Add")
        XCTAssertTrue(add.waitForExistence(timeout: 20), "Word sheet has no Add")
        add.tap()
        sleep(2)
        snap("10-after-add")
        dump("10-after-add")
        XCTAssertTrue(button("Flabbergast").waitForExistence(timeout: 5), "Deck has no Flabbergast card")
        XCTAssertFalse(button("Flabergast").exists, "Saved with the archaic spelling")
    }

    @MainActor
    func test11_ReadingView_LetterOncePerMeaning() {
        launch()
        openExamplesEditor()
        for _ in 0..<2 {
            guard let plus = exampleAdds().first(where: { $0.isHittable }) else { break }
            let before = exampleCount()
            plus.tap()
            let added = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in self.exampleCount() > before }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [added], timeout: 60), .completed, "\(plus.label) added no example")
            sleep(3)
        }
        snap("11-editor-two-under-a")
        button("Done").tap()
        sleep(2)
        snap("11-reading-letters")
        dump("11-reading-letters")
    }
}
