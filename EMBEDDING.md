# Embedding BallSortGameView in a Host App

BallSortGameView ships in two modes. The default (`embedded: false`) owns the
whole screen and draws its own title row — that's what `Demo/BallSortDemo`
uses. The other mode is for when you're dropping the game *inside* an
existing app shell (NavigationStack, TabView, sheet, anywhere with its
own chrome).

## Standalone

```swift
import BallSortUI

struct ContentView: View {
    var body: some View {
        BallSortGameView()
            .ballTheme(.neon)
    }
}
```

That's it — runs as today, with the internal header, level button, and
stats button.

## Embedded

Opt-in parameters:

```swift
public init(
    progressStore: any ProgressStore = UserDefaultsProgressStore(),
    pack: LevelPack = .bundled,
    initialLevelNumber: Int = 1,
    embedded: Bool = false,
    isShowingStats: Binding<Bool>? = nil,
    isShowingLevels: Binding<Bool>? = nil
)
```

- **`embedded: true`** hides the internal title row so the host's nav
  bar is the only chrome on screen. The page background still extends
  edge-to-edge underneath.
- **`isShowingStats:`** is an optional external binding for the stats
  sheet. When you hide the internal header you also lose its chart
  button — pass a binding in and wire your own toolbar button to it,
  and the same sheet opens.
- **`isShowingLevels:`** is an optional external binding for the level
  select sheet. Same idea as the stats binding.

```swift
import BallSortUI

struct BallSortDestination: View {
    @State private var showsStats = false
    @State private var showsLevels = false

    var body: some View {
        BallSortGameView(
            embedded: true,
            isShowingStats: $showsStats,
            isShowingLevels: $showsLevels
        )
        .ballTheme(.neon)
        .navigationTitle("Ball Sort")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { showsLevels = true } label: {
                    Image(systemName: "square.grid.2x2.fill")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsStats = true } label: {
                    Image(systemName: "chart.bar.fill")
                }
            }
        }
    }
}
```

Push that from any `NavigationStack` and you get:

- Host's system back chevron + nav-bar title
- Host's trailing/leading toolbar buttons driving the level / stats sheets
- Tube rack with the chosen theme
- Status strip + control bar above the rack
- Score card overlays the rack on completion

Tab bars and bottom safe areas are handled — the content uses
`.safeAreaPadding(.bottom, 8)`, so the buttons keep their gap above the
home indicator or tab bar.

## What to keep

- **The theme.** `.ballTheme(.neon)` is the visual identity. Pick a theme
  and commit to it; don't try to harmonize with the host's button style or
  background.
- **The page background extending edge-to-edge.** Lets the host's nav
  bar sit on top of the game surface, which reads as "the game is the
  entire surface below the chrome." Right effect.
- **`.sensoryFeedback(...)` hooks.** They're built into BallSortGameView
  and tied to the gameplay state machine. Just let them run.

## Picking a theme per host

The theme is read from the environment via `\.ballTheme`. Apply it at
any level above BallSortGameView:

```swift
BallSortGameView(embedded: true, isShowingStats: $showsStats)
    .ballTheme(.neon)
```

Custom themes work too — `Theme` is a value type with a public
initializer, so you can build your own with whichever palette and
substitute it for the bundled three.

## Persistence injection

The default `progressStore` is a `UserDefaultsProgressStore` keyed to the
package's bundle identifier. For SwiftData-backed storage, build one at
app launch and pass it down:

```swift
@main
struct DemoApp: App {
    private let store: any ProgressStore

    init() {
        store = (try? SwiftDataProgressStore()) ?? UserDefaultsProgressStore()
    }

    var body: some Scene {
        WindowGroup {
            BallSortGameView(progressStore: store)
                .ballTheme(.neon)
        }
    }
}
```

## Resume support

The view-model exposes async `persistInProgress()` and `tryResume()` hooks
you can wire to lifecycle events (`.scenePhase`) for crash-safe resume:

```swift
BallSortGameView(model: viewModel)
    .onChange(of: scenePhase) { _, phase in
        if phase == .background {
            Task { await viewModel.persistInProgress() }
        }
    }
    .task { await viewModel.tryResume() }
```

## What's not in the public API

Intentionally not exposed:

- The view-model is `internal`-ish: `BallSortViewModel` is public but
  treat it as a building block, not a stable contract. Push state in
  via `session:` and read state out by holding your own reference to
  that `GameSession` (it's `@Observable`).
- Per-level stat aggregation. Use `ProgressStore` from `BallSortKit`
  directly if you want to surface stats outside the bundled sheet.
- The `Header` view. If you want a Ball Sort–branded title inside your
  host, render it yourself with the theme's `headlineColor` and a
  rounded heavy font; it's a few lines.

## Compatibility note

All embed-mode parameters default to "standalone" behavior, so existing
call sites continue to work without modification:

```swift
BallSortGameView()                                  // unchanged
BallSortGameView(initialLevelNumber: 5)             // unchanged
BallSortGameView(progressStore: customStore)        // unchanged
```
