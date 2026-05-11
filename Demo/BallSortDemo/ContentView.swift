import SwiftUI
import BallSortKit
import BallSortUI

struct ContentView: View {
    let progressStore: any ProgressStore

    var body: some View {
        BallSortGameView(progressStore: progressStore)
    }
}

#Preview {
    ContentView(progressStore: UserDefaultsProgressStore())
        .ballTheme(.neon)
        .preferredColorScheme(.dark)
}
