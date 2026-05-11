import SwiftUI
import BallSortKit
import BallSortUI

@main
struct BallSortDemoApp: App {

    /// SwiftData-backed progress store. Constructed once at app launch and
    /// passed down to the game view; the underlying ModelContainer lives
    /// for the app's lifetime.
    private let progressStore: any ProgressStore

    init() {
        do {
            progressStore = try SwiftDataProgressStore()
        } catch {
            // If SwiftData fails to initialize (e.g. corrupted store on
            // upgrade), fall back to the zero-deps UserDefaults backend
            // so the user can still play.
            assertionFailure("SwiftDataProgressStore init failed: \(error)")
            progressStore = UserDefaultsProgressStore()
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(progressStore: progressStore)
                .ballTheme(.neon)
                .preferredColorScheme(.dark)
        }
    }
}
