import SwiftUI

struct ContentView: View {
    @State private var blinking = false
    @State private var look: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            HStack(spacing: 56) {
                Eye(blinking: blinking)
                Eye(blinking: blinking)
            }
            .offset(look)
        }
        .statusBarHidden()
        .onTapGesture { Task { await blink() } }   // tap to make it blink
        .task { await live() }                     // runs while the view is on screen
    }

    /// One quick blink: close, wait a moment, open.
    func blink() async {
        withAnimation(.easeIn(duration: 0.08)) { blinking = true }
        try? await Task.sleep(for: .milliseconds(110))
        withAnimation(.easeOut(duration: 0.14)) { blinking = false }
    }

    /// Idle life: blink every few seconds and sometimes glance somewhere else.
    func live() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2...5)))
            await blink()
            if Bool.random() {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                    look = CGSize(width: .random(in: -40...40), height: .random(in: -20...20))
                }
            }
        }
    }
}

struct Eye: View {
    var blinking: Bool
    private let blue = Color(red: 0.16, green: 0.55, blue: 0.89)

    var body: some View {
        Ellipse()
            .fill(blue)
            .frame(width: 90, height: 130)
            .scaleEffect(x: 1, y: blinking ? 0.08 : 1)   // squash vertically = eyelid
            .shadow(color: blue.opacity(0.8), radius: 24)
    }
}

#Preview { ContentView() }
