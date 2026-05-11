# BallSort

The classic Ball Sort Puzzle — pour balls between tubes until every tube holds
a single color — built as a Swift Package for iOS 26 with SwiftUI 6 and a
handful of Metal shaders for glossy balls, glass tubes, and a win celebration.

> Sort the colored balls into matching tubes. Only the top ball moves, and
> it only lands on an empty tube or on another ball of the same color.

The package is split into two products: a pure-Swift engine (`BallSortKit`)
and a SwiftUI view layer (`BallSortUI`). Use them together for a drop-in
playable game, or import just the engine and bring your own UI.

## Requirements

- iOS 26 (iPhone)
- Xcode 26 / Swift 6.2+

(The package also builds on macOS 26 so `swift test` works locally; the UI is
designed for iPhone.)

## Install

In your project's `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/scalecode-solutions/BallSort.git", from: "0.5.0"),
],
targets: [
    .target(
        name: "YourApp",
        dependencies: [
            .product(name: "BallSortUI", package: "BallSort"),
            // Or, for engine-only:
            // .product(name: "BallSortKit", package: "BallSort"),
        ]
    )
]
```

In Xcode: **File → Add Package Dependencies…** → paste the repo URL.

## Quick start

### Standalone (one-liner game)

```swift
import SwiftUI
import BallSortUI

struct ContentView: View {
    var body: some View {
        BallSortGameView()
            .ballTheme(.neon)
    }
}
```

That's the whole game. `BallSortGameView` owns the header, tube rack, status
strip, control bar, score card, stats sheet, level select sheet, animations,
haptics, and the procedural glass tube / glossy ball Metal shaders.

### Embedded in a host

If you're slotting the game inside an existing `NavigationStack` or shell,
pass `embedded: true` to hide the internal header and provide your own:

```swift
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
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsStats = true } label: {
                    Image(systemName: "chart.bar.fill")
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                Button { showsLevels = true } label: {
                    Image(systemName: "square.grid.2x2.fill")
                }
            }
        }
    }
}
```

Full integration guide: [EMBEDDING.md](EMBEDDING.md).

## Features

- **Pure-Swift engine** — `Tube`, `Ball`, `Move`, `GameSession` with
  undo/redo, plus a BFS solver that answers "is this position solvable?"
  and returns the shortest move sequence
- **30 bundled levels** — JSON-backed `LevelPack` shipped in the package's
  resource bundle, plus a procedural `LevelGenerator` that uses reverse
  walks to guarantee every generated position is solvable
- **Arc-animated ball transfers** — `TimelineView`-driven three-phase
  trajectory: lift out of the source tube, arc over the rack, drop into
  the destination
- **Procedural glass tubes** — `glassTube.metal` colorEffect shader, no
  asset wiring on the consumer side
- **Glossy balls** — domed Lambert + specular `colorEffect` shader with a
  bright pinpoint highlight
- **Hint system** — solver-driven first-move suggestion with a pulsing
  ring on the destination tube
- **Win celebration** — radial sunburst shader; score card with star
  rating + replay / next-level buttons
- **Pluggable persistence** — `ProgressStore` protocol with two
  implementations shipped: `UserDefaultsProgressStore` (zero deps) and
  `SwiftDataProgressStore` (queryable, scales)
- **Level select grid** — built-in sheet showing per-level completion
  stars and best-move counts
- **In-progress save/resume** — serialize a `GameSession` mid-puzzle and
  pick it back up after a relaunch
- **Theming** — `Theme` value type read from the environment via
  `\.ballTheme`; ships with `.neon`, `.classic`, and `.lab`
- **Haptics** — `SensoryFeedback` on tube select / ball move / tube
  complete / win / illegal tap

## Architecture

```
BallSortKit  (pure Swift, zero UI deps)
├── Model       BallColor · Ball · Tube · Move · LevelConfig
├── Game        GameSession (@Observable) · GameStatus · Rating
├── Solver      BFS over canonical tube hash; hint + grade
├── Levels      LevelPack (Bundle.module JSON) · LevelGenerator
│               └── Resources/BundledLevels.json
└── Persistence ProgressStore protocol
                ├── UserDefaultsProgressStore
                └── SwiftDataProgressStore  (@ModelActor + @Model)

BallSortUI   (SwiftUI 6)
├── Theme       Theme value type + .neon / .classic / .lab
├── Views       BallSortGameView (top-level) + TubeRackView · TubeView
│               · BallView · FlyingBallOverlay · BoardStatusStrip
│               · ControlBar · ScoreCard · StatsSheet · LevelSelectView
│               · BallSortViewModel (@MainActor @Observable)
├── Shaders     BallGloss · GlassTube · Celebration  (.metal)
└── Haptics     BallHaptic → SensoryFeedback
```

The Metal shaders are compiled by the
[scalecode-metal-plugin](https://github.com/scalecode-solutions/scalecode-metal-plugin)
build-tool plugin (declared as a SPM dependency, not in-tree). It picks
up every `.metal` in `Sources/BallSortUI/Shaders/` and links them into
a single `default.metallib` resource, so `ShaderLibrary.bundle(.module)`
resolves them at runtime with no consumer wiring. Extracting it lets
any future game package share the same toolchain shell-out instead of
copy-pasting it.

## Stats backends

The default backend is JSON-encoded into `UserDefaults` — zero dependencies,
fine for modest history.

For richer queries, pass a SwiftData-backed store at the call site:

```swift
let store = try SwiftDataProgressStore()
BallSortGameView(progressStore: store)
```

Same `ProgressStore` protocol, faster aggregates, sortable history. The
protocol itself is `Sendable` and exposes async methods (`record(_:) async`,
`summary() async`, `history(limit:) async`, `progress(forLevel:) async`,
`saveInProgress(_:) async`, `loadInProgress() async`, `reset() async`), so
swap one for the other and existing call sites keep working.

## Theming

Themes are plain value types. Three are bundled:

```swift
BallSortGameView()
    .ballTheme(.neon)      // dark navy, saturated colors (default)
    // .ballTheme(.classic) // light bg, generic palette
    // .ballTheme(.lab)     // cool grey lab-bench
```

Construct your own `Theme(...)` with any palette, then publish it via
`.ballTheme(myTheme)` at any level above `BallSortGameView`.

## Demo

`Demo/BallSortDemo.xcodeproj` is a single-target iPhone app wired to the
local SPM via a relative-path reference. Open it, build, run.

## Testing

`swift test` from the package root. The kit's 30+ Swift Testing cases cover
tube invariants, undo/redo, solver winnability + hint legality, generated
levels being solvable across difficulties, and round-tripping both
persistence backends in-memory.

## License

[MIT](LICENSE). Use it freely.
