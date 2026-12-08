import Foundation

/// 💾 Memory: what your companion remembers about you between app launches.
///
/// Two kinds of memories, both saved in one small JSON file on this iPhone only:
/// - **facts** — lasting things you told it ("Their name is Andy", "They have a cat called Mia").
/// - **recent** — the last few messages, so it can pick up where you left off yesterday.
///
/// The AI decides what is worth remembering: it adds a line `REMEMBER: …` at the end of its
/// reply, and we cut that line out before showing or speaking the answer.
@MainActor
final class Memory: ObservableObject {
    static let shared = Memory()

    struct Fact: Codable, Identifiable, Equatable {
        var id = UUID()
        var text: String
        var date = Date()
    }

    private struct SavedFile: Codable {
        var facts: [Fact] = []
        var recent: [[String: String]] = []
        var lastTalk: Date?
    }

    @Published private(set) var facts: [Fact] = []
    @Published var isEnabled = UserDefaults.standard.object(forKey: "memory.enabled") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: "memory.enabled")
            save()
        }
    }

    /// The conversation so far (last 10 exchanges). Survives app restarts while memory is on.
    var recent: [[String: String]] = []
    private var lastTalk: Date?

    private let maxFacts = 60
    private let maxRecent = 20

    private static var fileURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("memory.json")
    }

    private init() {
        guard let data = try? Data(contentsOf: Self.fileURL),
              let saved = try? JSONDecoder().decode(SavedFile.self, from: data) else { return }
        facts = saved.facts
        recent = saved.recent
        lastTalk = saved.lastTalk
    }

    // MARK: - Remembering

    /// Adds a message to the running conversation and saves it.
    func append(role: String, content: String) {
        recent.append(["role": role, "content": content])
        recent = Array(recent.suffix(maxRecent))
        lastTalk = Date()
        save()
    }

    /// Stores new facts, skipping ones we already know.
    func learn(_ newFacts: [String]) {
        guard isEnabled else { return }
        for text in newFacts {
            let known = facts.contains { $0.text.lowercased() == text.lowercased() }
            if !known { facts.append(Fact(text: text)) }
        }
        if facts.count > maxFacts { facts.removeFirst(facts.count - maxFacts) }   // oldest go first
        save()
    }

    func forget(at offsets: IndexSet) {
        facts.remove(atOffsets: offsets)
        save()
    }

    func forgetEverything() {
        facts = []
        recent = []
        lastTalk = nil
        save()
    }

    // MARK: - Talking to the AI

    /// Extra instructions added to the persona so the AI knows what it remembers
    /// and how to save something new.
    func promptBlock() -> String {
        let known = facts.isEmpty
            ? "Nothing yet."
            : facts.map { "- \($0.text)" }.joined(separator: "\n")
        var lastTime = "This is your first conversation."
        if let lastTalk {
            let relative = RelativeDateTimeFormatter().localizedString(for: lastTalk, relativeTo: Date())
            lastTime = "You last talked \(relative)."
        }
        return """
            MEMORY
            When the user tells you something lasting about themselves (name, likes, family, pets, \
            work, goals, important dates), add it on its own line at the very end of your reply, exactly like:
            REMEMBER: <one short fact in third person, e.g. "Their name is Andy.">
            Only save things worth remembering for weeks. Never say out loud that you are saving something.
            Things you remember about the user:
            \(known)
            Today is \(Date().formatted(date: .complete, time: .shortened)). \(lastTime)
            """
    }

    /// Splits an AI answer into what to say and the facts to remember.
    nonisolated static func extract(from answer: String) -> (spoken: String, facts: [String]) {
        var spoken: [String] = []
        var found: [String] = []
        for line in answer.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.uppercased().hasPrefix("REMEMBER:") {
                let fact = trimmed.dropFirst("REMEMBER:".count).trimmingCharacters(in: .whitespaces)
                if !fact.isEmpty { found.append(fact) }
            } else {
                spoken.append(line)
            }
        }
        let text = spoken.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return (text.isEmpty ? "👍" : text, found)
    }

    // MARK: - Saving

    private func save() {
        // With memory off we still keep the current chat in RAM, but nothing is written to disk.
        let file = isEnabled ? SavedFile(facts: facts, recent: recent, lastTalk: lastTalk)
                             : SavedFile(facts: facts)
        guard let data = try? JSONEncoder().encode(file) else { return }
        try? data.write(to: Self.fileURL, options: [.atomic, .completeFileProtection])
    }
}
