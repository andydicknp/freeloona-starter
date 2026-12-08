import SwiftUI

/// ⚙️ Pick an AI provider, paste your key and give your companion a personality.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("mind.baseURL") private var baseURL = MindSettings.defaultBaseURL
    @AppStorage("mind.model") private var model = MindSettings.defaultModel
    @AppStorage("mind.persona") private var persona = MindSettings.defaultPersona
    @State private var apiKey = Keychain.read(MindSettings.apiKeyKey)
    @ObservedObject private var memory = Memory.shared
    @State private var confirmForget = false

    private struct Preset: Identifiable {
        let name: String, url: String, model: String
        var id: String { name }
    }

    private let presets = [
        Preset(name: "Google Gemini", url: "https://generativelanguage.googleapis.com/v1beta/openai", model: "gemini-3.5-flash-lite"),
        Preset(name: "OpenAI", url: "https://api.openai.com/v1", model: "gpt-6-luna"),
        Preset(name: "Groq", url: "https://api.groq.com/openai/v1", model: "openai/gpt-oss-120b"),
        Preset(name: "OpenRouter", url: "https://openrouter.ai/api/v1", model: "openai/gpt-6-luna"),
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Quick setup") {
                    ForEach(presets) { preset in
                        Button(preset.name) {
                            baseURL = preset.url
                            model = preset.model
                        }
                    }
                }
                Section("AI provider") {
                    TextField("Base URL", text: $baseURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Model", text: $model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("API key", text: $apiKey)
                }
                Section("Personality") {
                    TextEditor(text: $persona)
                        .frame(minHeight: 140)
                    Button("Reset to default") { persona = MindSettings.defaultPersona }
                }
                Section {
                    Toggle("Remember things about me", isOn: $memory.isEnabled)
                    if memory.facts.isEmpty {
                        Text("Nothing remembered yet. Tell your companion your name or something you like.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(memory.facts) { fact in
                        Text(fact.text)
                    }
                    .onDelete { memory.forget(at: $0) }
                    Button("Forget everything", role: .destructive) { confirmForget = true }
                } header: {
                    Text("Memory")
                } footer: {
                    Text("Memories are saved only on this iPhone. Swipe left on one to delete it. They are sent to your AI provider with each message so it can use them.")
                }
                Section {
                    Text("Your API key is stored in this iPhone's Keychain. It is never written into your code, so you can share your project safely.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Brain")
            .confirmationDialog("Forget everything?", isPresented: $confirmForget, titleVisibility: .visible) {
                Button("Forget everything", role: .destructive) { memory.forgetEverything() }
            } message: {
                Text("Your companion will forget all facts about you and your recent conversation.")
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Keychain.save(apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
                                      for: MindSettings.apiKeyKey)
                        dismiss()
                    }
                }
            }
        }
    }
}
