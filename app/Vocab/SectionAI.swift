import Foundation

nonisolated enum AIFailure: Equatable, Sendable {
    case offline, dropped, busy, noAI, badKey, silent, nothing

    init(_ error: Error) {
        if let error = error as? URLError {
            self = switch error.code {
            case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .cannotFindHost: .offline
            case .networkConnectionLost: .dropped
            default: .silent
            }
            return
        }
        self = switch error as? ExplainerError {
        case .rateLimited: .busy
        case .noKey: .badKey
        default: .silent
        }
    }

    enum Move: Equatable { case again, reword, none }

    var move: Move {
        switch self {
        case .dropped, .busy, .silent: .again
        case .nothing: .reword
        case .offline, .noAI, .badKey: .none
        }
    }
}

struct AIAsk {
    enum Fix: Equatable {
        case note(String)
        case instructions(String)
        case stop
    }

    var instructions: String
    var prompt: String
    var fix: Fix

    func reworded(after reply: String) -> AIAsk? {
        var ask = self
        switch fix {
        case .stop: return nil
        case .instructions(let new): ask.instructions = new
        case .note(let why):
            let said = reply.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)
            ask.prompt += "\n\nYour last answer could not be used. \(why)"
            if !said.isEmpty { ask.prompt += "\nYour last answer was:\n\(said)" }
        }
        return ask
    }
}

enum AIRun {
    static let patience: TimeInterval = 20

    static func answer<T>(_ asks: [AIAsk], from main: any Explainer, backup: (any Explainer)? = nil,
                          pause: Duration = .seconds(1.5), usable: ([String]) -> T?) async -> Result<T, AIFailure> {
        guard Engine.working(main) else { return .failure(.noAI) }
        let asked = Date.now
        var (replies, problem) = await send(asks, to: main)
        if let made = usable(replies) { return .success(made) }
        var failure = problem ?? .nothing

        if Date.now.timeIntervalSince(asked) < patience {
            var second: [AIAsk] = []
            switch failure.move {
            case .again:
                try? await Task.sleep(for: pause)
                second = asks
            case .reword:
                second = zip(asks, replies).compactMap { $0.reworded(after: $1) }
            case .none: break
            }
            if second.count == asks.count, !asks.isEmpty {
                (replies, problem) = await send(second, to: main)
                if let made = usable(replies) { return .success(made) }
                failure = problem ?? .nothing
            }
        }

        guard failure != .badKey, let backup, Engine.working(backup) else { return .failure(failure) }
        (replies, _) = await send(asks, to: backup)
        return usable(replies).map { .success($0) } ?? .failure(failure)
    }

    private static func send(_ asks: [AIAsk], to explainer: any Explainer) async -> ([String], AIFailure?) {
        let streams = asks.map { explainer.respond(instructions: $0.instructions, prompt: $0.prompt) }
        return await withTaskGroup(of: (Int, String, AIFailure?).self) { group in
            for (i, stream) in streams.enumerated() {
                group.addTask {
                    var text = ""
                    do { for try await partial in stream { text = partial } } catch { return (i, "", AIFailure(error)) }
                    return (i, text, nil)
                }
            }
            var texts = [String](repeating: "", count: streams.count), problem: AIFailure?
            for await (i, text, failure) in group {
                texts[i] = text
                if problem != .badKey { problem = failure ?? problem }
            }
            return (texts, problem)
        }
    }
}

extension AIFailure: Error {}

#if DEBUG
struct FailingAI: Explainer {
    let error: any Error
    let label = "Failing AI"

    static var asked: (any Explainer)? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-fakeAIFail") else { return nil }
        if args[safe: i + 1] == "none" { return TemplateExplainer() }
        let error: any Error = switch args[safe: i + 1] {
        case "offline": URLError(.notConnectedToInternet)
        case "busy": ExplainerError.rateLimited("")
        case "key": ExplainerError.noKey("")
        default: ExplainerError.unavailable("")
        }
        return FailingAI(error: error)
    }

    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: error) }
    }
}
#endif
