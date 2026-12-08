import Foundation
import Security

/// Where the AI "brain" lives and how it behaves. Plain settings go to UserDefaults;
/// the API key goes to the iPhone Keychain — never into your code or your Git repo.
enum MindSettings {
    static let apiKeyKey = "mind.apiKey"
    static let defaultBaseURL = "https://generativelanguage.googleapis.com/v1beta/openai"
    static let defaultModel = "gemini-3.5-flash-lite"
    static let defaultPersona = """
        You are Loona, a friendly and curious desk companion robot. \
        Answer in one or two short sentences, warmly and with a little humor. \
        Reply in the same language the user speaks.
        """

    static var baseURL: String { UserDefaults.standard.string(forKey: "mind.baseURL") ?? defaultBaseURL }
    static var model: String { UserDefaults.standard.string(forKey: "mind.model") ?? defaultModel }
    static var persona: String { UserDefaults.standard.string(forKey: "mind.persona") ?? defaultPersona }
}

/// A tiny wrapper around the Keychain for storing one secret string per key.
enum Keychain {
    static func save(_ value: String, for key: String) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrAccount as String: key]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return }
        var item = base
        item[kSecValueData as String] = Data(value.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }

    static func read(_ key: String) -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrAccount as String: key,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

/// 🧠 Mind: talks to any OpenAI-compatible chat API (OpenAI, Gemini, Groq, OpenRouter, Ollama…).
/// New in Step 6: it uses `Memory` to remember you between app launches.
@MainActor
final class Mind: ObservableObject {
    @Published var isThinking = false
    private let memory = Memory.shared

    var isConfigured: Bool { !Keychain.read(MindSettings.apiKeyKey).isEmpty }

    func reply(to text: String) async -> String {
        memory.append(role: "user", content: text)
        isThinking = true
        defer { isThinking = false }

        var system = MindSettings.persona
        if memory.isEnabled { system += "\n\n" + memory.promptBlock() }   // what it knows about you
        let messages = [["role": "system", "content": system]] + memory.recent
        do {
            let answer = try await Self.complete(baseURL: MindSettings.baseURL,
                                                 apiKey: Keychain.read(MindSettings.apiKeyKey),
                                                 model: MindSettings.model,
                                                 messages: messages)
            let (spoken, facts) = Memory.extract(from: answer)          // cut out the REMEMBER: lines
            memory.learn(facts)
            memory.append(role: "assistant", content: spoken)
            return spoken
        } catch {
            return "Hmm, I couldn't reach my brain. \(error.localizedDescription)"
        }
    }

    /// One call to `POST {baseURL}/chat/completions`.
    nonisolated static func complete(baseURL: String, apiKey: String, model: String,
                                     messages: [[String: String]]) async throws -> String {
        let base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: base + "/chat/completions") else { throw URLError(.badURL) }

        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        let body: [String: Any] = ["model": model, "messages": messages]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            let detail = String(decoding: data.prefix(200), as: UTF8.self)
            throw NSError(domain: "Mind", code: status,
                          userInfo: [NSLocalizedDescriptionKey: "Error \(status): \(detail)"])
        }

        struct Reply: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable { let content: String? }
                let message: Message
            }
            let choices: [Choice]
        }
        let reply = try JSONDecoder().decode(Reply.self, from: data)
        return reply.choices.first?.message.content?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "…"
    }
}
