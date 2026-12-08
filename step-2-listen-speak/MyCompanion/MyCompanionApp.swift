import SwiftUI

@main
struct MyCompanionApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // A companion lives on the screen: never let Auto-Lock dim and lock the iPhone.
                // iOS stops the camera (and the microphone) as soon as the screen locks.
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        }
    }
}
