import SwiftUI

struct ContentView: View {
    @StateObject private var ears = Ears()
    @StateObject private var voice = Voice()
    @StateObject private var sight = Sight()
    @StateObject private var mind = Mind()
    @State private var showSettings = false
    @State private var blinking = false
    @State private var look: CGSize = .zero
    @State private var lastReply = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 40) {
                Spacer()
                HStack(spacing: 56) {
                    Eye(blinking: blinking, talking: voice.isSpeaking)
                    Eye(blinking: blinking, talking: voice.isSpeaking)
                }
                .offset(mind.isThinking ? CGSize(width: 25, height: -35) : look)   // glance up while thinking
                .animation(.easeInOut(duration: 0.4), value: mind.isThinking)
                .scaleEffect(ears.isListening ? 1.12 : 1)          // eyes widen while listening
                .animation(.easeInOut(duration: 0.3), value: ears.isListening)

                Text(ears.isListening ? ears.transcript : lastReply)
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 60)
                    .padding(.horizontal)

                Spacer()

                Button(action: toggleListening) {
                    Image(systemName: ears.isListening ? "stop.circle.fill" : "mic.circle.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(ears.isListening ? .red : Color(red: 0.16, green: 0.55, blue: 0.89))
                }
                .padding(.bottom, 30)

                if ears.permissionDenied {
                    Text("Allow Microphone and Speech Recognition in Settings.")
                        .font(.footnote).foregroundStyle(.orange)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.5))
                    .padding()
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .statusBarHidden()
        .task { await live() }
        .task { await sight.start() }
        .onDisappear { sight.stop() }
        .onChange(of: sight.face) { _, face in
            guard let face else { return }                         // nobody there: idle wandering takes over
            withAnimation(.easeOut(duration: 0.25)) {
                look = CGSize(width: face.x * 45, height: face.y * 30)   // look toward the person
            }
        }
    }

    /// Tap once to start listening, tap again to stop — then the companion answers.
    func toggleListening() {
        if ears.isListening {
            ears.stop()
            let heard = ears.transcript
            Task {
                if mind.isConfigured && !heard.isEmpty {
                    lastReply = "…"
                    lastReply = await mind.reply(to: heard)      // real AI (Step 4)
                } else {
                    lastReply = Brain.reply(to: heard)           // simple rules (Step 2) until a key is set
                }
                voice.say(lastReply)
            }
        } else {
            Task {
                guard await ears.requestPermissions() else { return }
                try? ears.start()
            }
        }
    }

    func blink() async {
        withAnimation(.easeIn(duration: 0.08)) { blinking = true }
        try? await Task.sleep(for: .milliseconds(110))
        withAnimation(.easeOut(duration: 0.14)) { blinking = false }
    }

    func live() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2...5)))
            await blink()
            if Bool.random() && !ears.isListening && sight.face == nil {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                    look = CGSize(width: .random(in: -40...40), height: .random(in: -20...20))
                }
            }
        }
    }
}

struct Eye: View {
    var blinking: Bool
    var talking: Bool
    @State private var bounce = false
    private let blue = Color(red: 0.16, green: 0.55, blue: 0.89)

    var body: some View {
        Ellipse()
            .fill(blue)
            .frame(width: 90, height: 130)
            .scaleEffect(x: 1, y: blinking ? 0.08 : (talking && bounce ? 0.85 : 1))
            .shadow(color: blue.opacity(0.8), radius: 24)
            .onChange(of: talking) { _, isTalking in
                withAnimation(isTalking ? .easeInOut(duration: 0.18).repeatForever() : .default) {
                    bounce = isTalking
                }
            }
    }
}

#Preview { ContentView() }
