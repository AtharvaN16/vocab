import Foundation
import Security

enum Provider: String, CaseIterable, Identifiable {
    case openai, anthropic, gemini, groq, openrouter
    var id: String { rawValue }

    var title: String {
        switch self {
        case .openai: "OpenAI"
        case .anthropic: "Anthropic"
        case .gemini: "Google Gemini"
        case .groq: "Groq"
        case .openrouter: "OpenRouter"
        }
    }

    var keyPage: String {
        switch self {
        case .openai: "platform.openai.com/api-keys"
        case .anthropic: "console.anthropic.com/settings/keys"
        case .gemini: "aistudio.google.com/apikey"
        case .groq: "console.groq.com/keys"
        case .openrouter: "openrouter.ai/keys"
        }
    }

    var fallbackModel: String {
        switch self {
        case .openai: "gpt-4o-mini"
        case .anthropic: "claude-haiku-5-5"
        case .gemini: "gemini-2.5-flash"
        case .groq, .openrouter: "openai/gpt-oss-20b"
        }
    }

    fileprivate var chatURL: URL {
        switch self {
        case .openai: URL(string: "https://api.openai.com/v1/chat/completions")!
        case .anthropic: URL(string: "https://api.anthropic.com/v1/messages")!
        case .gemini: URL(string: "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")!
        case .groq: URL(string: "https://api.groq.com/openai/v1/chat/completions")!
        case .openrouter: URL(string: "https://openrouter.ai/api/v1/chat/completions")!
        }
    }

    fileprivate var modelsURL: URL {
        switch self {
        case .openai: URL(string: "https://api.openai.com/v1/models")!
        case .anthropic: URL(string: "https://api.anthropic.com/v1/models?limit=100")!
        case .gemini: URL(string: "https://generativelanguage.googleapis.com/v1beta/openai/models")!
        case .groq: URL(string: "https://api.groq.com/openai/v1/models")!
        case .openrouter: URL(string: "https://openrouter.ai/api/v1/models")!
        }
    }

    fileprivate func authorize(_ req: inout URLRequest, key: String) {
        if self == .anthropic {
            req.setValue(key, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        } else {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
    }

    fileprivate func keeps(_ model: String) -> Bool {
        let m = model.lowercased()
        let dropped: [String] = switch self {
        case .openai: ["audio", "realtime", "tts", "transcribe", "image", "search", "embedding", "instruct", "codex", "computer", "moderation", "dall-e", "whisper", "babbage", "davinci"]
        case .gemini: ["embedding", "image", "tts", "live", "audio", "aqa", "imagen", "veo"]
        case .groq: ["whisper", "guard", "tts", "playai", "orpheus", "distil"]
        case .anthropic, .openrouter: []
        }
        if dropped.contains(where: m.contains) { return false }
        switch self {
        case .openai: return m.hasPrefix("gpt-") || m.range(of: #"^o\d"#, options: .regularExpression) != nil
        case .gemini: return m.contains("gemini")
        default: return true
        }
    }

    func preferred(in models: [String]) -> String? {
        func first(_ test: (String) -> Bool) -> String? { models.first { test($0.lowercased()) } }
        switch self {
        case .openai:
            return first { $0.hasPrefix("gpt-") && $0.contains("mini") && !$0.contains("nano") } ?? models.first
        case .anthropic:
            return first { $0.contains("haiku") } ?? models.first
        case .gemini:
            return first { $0.contains("flash") && !$0.contains("lite") && !$0.contains("preview") && !$0.contains("exp") }
                ?? first { $0.contains("flash") } ?? models.first
        case .groq, .openrouter:
            return first { $0 == "openai/gpt-oss-20b" } ?? models.first
        }
    }
}

enum KeyStore {
    private static let service = "com.atharvan16.vocab.apikey"
    private static var cache: [Provider: String] = [:]

    static func key(for provider: Provider) -> String {
        migrateIfNeeded()
        if let hit = cache[provider] { return hit }
        var query = base(provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let found = SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess
        let value = found ? (item as? Data).flatMap { String(data: $0, encoding: .utf8) } ?? "" : ""
        cache[provider] = value
        return value
    }

    static func set(_ key: String, for provider: Provider) {
        let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
        SecItemDelete(base(provider) as CFDictionary)
        if !value.isEmpty {
            var add = base(provider)
            add[kSecValueData as String] = Data(value.utf8)
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(add as CFDictionary, nil)
        }
        cache[provider] = value
    }

    private static func base(_ provider: Provider) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: provider.rawValue]
    }

    private static var migrated = false
    private static func migrateIfNeeded() {
        guard !migrated else { return }
        migrated = true
        let defaults = UserDefaults.standard
        guard let old = defaults.string(forKey: "groqKey")?.trimmingCharacters(in: .whitespacesAndNewlines),
              !old.isEmpty else { return }
        set(old, for: .groq)
        if defaults.string(forKey: AIConfig.providerKey) == nil {
            defaults.set(Provider.groq.rawValue, forKey: AIConfig.providerKey)
        }
        if let model = defaults.string(forKey: "groqModel"), !model.isEmpty {
            defaults.set(model, forKey: AIConfig.modelKey(.groq))
        }
        defaults.removeObject(forKey: "groqKey")
        defaults.removeObject(forKey: "groqModel")
    }
}

enum AIConfig {
    static let providerKey = "aiProvider"
    static let revisionKey = "aiRevision"
    static func modelKey(_ p: Provider) -> String { "aiModel.\(p.rawValue)" }

    static var provider: Provider {
        Provider(rawValue: UserDefaults.standard.string(forKey: providerKey) ?? "") ?? .openai
    }

    static func model(for p: Provider) -> String {
        let saved = UserDefaults.standard.string(forKey: modelKey(p))?.trimmingCharacters(in: .whitespaces) ?? ""
        return saved.isEmpty ? p.fallbackModel : saved
    }

    static var userExplainer: CloudExplainer? {
        let p = provider
        let key = KeyStore.key(for: p)
        return key.isEmpty ? nil : CloudExplainer(provider: p, key: key, model: model(for: p))
    }

    static var bundledGroq: CloudExplainer? {
        #if DEBUG
        let key = (Bundle.main.object(forInfoDictionaryKey: "GroqAPIKey") as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        return key.isEmpty ? nil : CloudExplainer(provider: .groq, key: key, model: Provider.groq.fallbackModel)
        #else
        nil
        #endif
    }

    static func models(_ p: Provider, key: String) async throws -> [String] {
        var req = URLRequest(url: p.modelsURL)
        p.authorize(&req, key: key)
        let (data, response) = try await URLSession.shared.data(for: req)
        try CloudExplainer.check(response, data: data, provider: p)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rows = json?["data"] as? [[String: Any]] ?? []
        let sorted = rows.sorted {
            let a = ($0["created"] as? Double) ?? 0, b = ($1["created"] as? Double) ?? 0
            if a != b { return a > b }
            return ($0["id"] as? String ?? "") > ($1["id"] as? String ?? "")
        }
        var seen = Set<String>()
        return sorted.compactMap { row -> String? in
            guard var id = row["id"] as? String else { return nil }
            if id.hasPrefix("models/") { id.removeFirst("models/".count) }
            return p.keeps(id) && seen.insert(id).inserted ? id : nil
        }
    }
}

struct CloudExplainer: Explainer {
    let provider: Provider
    let key: String
    let model: String
    var label: String { "\(provider.title) · \(model) · cloud" }

    var shortModel: String {
        String(model.split(separator: "/").last ?? Substring(model))
    }

    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard !key.isEmpty else {
                        throw ExplainerError.unavailable("Add your \(provider.title) API key in Settings.")
                    }
                    var req = URLRequest(url: provider.chatURL)
                    req.httpMethod = "POST"
                    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    provider.authorize(&req, key: key)
                    let body: [String: Any] = provider == .anthropic
                        ? ["model": model, "max_tokens": 1024, "system": instructions,
                           "messages": [["role": "user", "content": prompt]]]
                        : ["model": model, "stream": false,
                           "messages": [["role": "system", "content": instructions],
                                        ["role": "user", "content": prompt]]]
                    req.httpBody = try JSONSerialization.data(withJSONObject: body)
                    let (data, response) = try await URLSession.shared.data(for: req)
                    try Self.check(response, data: data, provider: provider)
                    let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                    let text: String
                    if provider == .anthropic {
                        let blocks = json?["content"] as? [[String: Any]] ?? []
                        text = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }.joined()
                    } else {
                        let message = (json?["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any]
                        text = message?["content"] as? String ?? ""
                    }
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { throw ExplainerError.unavailable("\(provider.title) sent an empty answer.") }
                    continuation.yield(trimmed)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func check(_ response: URLResponse, data: Data, provider: Provider) throws {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status != 200 else { return }
        let raw = String(data: data, encoding: .utf8) ?? ""
        if status == 401 || status == 403 || (status == 400 && raw.localizedCaseInsensitiveContains("api key")) {
            throw ExplainerError.unavailable("\(provider.title) didn’t accept that API key.")
        }
        if status == 429 {
            throw ExplainerError.unavailable("\(provider.title) is rate-limiting this key. Try again in a moment.")
        }
        let json = try? JSONSerialization.jsonObject(with: data)
        let detail = ((json as? [String: Any])?["error"] as? [String: Any])?["message"] as? String
            ?? ((json as? [[String: Any]])?.first?["error"] as? [String: Any])?["message"] as? String
            ?? String(data: data, encoding: .utf8).map { String($0.prefix(200)) } ?? ""
        throw ExplainerError.unavailable("\(provider.title) returned \(status). \(detail)")
    }
}
