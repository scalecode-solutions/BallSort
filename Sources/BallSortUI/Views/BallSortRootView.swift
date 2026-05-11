import SwiftUI
import BallSortKit

/// Recommended app entry point. Wraps a ``TitleView`` and a ``BallSortGameView``
/// inside a `NavigationStack`, so the player picks a ruleset (**Classic** vs
/// **Run moves**) on the title screen before each game.
///
/// ```swift
/// import SwiftUI
/// import BallSortUI
///
/// struct ContentView: View {
///     var body: some View {
///         BallSortRootView()
///             .ballTheme(.neon)
///     }
/// }
/// ```
///
/// For hosts that want to skip the title screen, instantiate
/// ``BallSortGameView`` directly with an explicit `allowRunMoves`.
public struct BallSortRootView: View {

    @Environment(\.ballTheme) private var theme

    public let progressStore: any ProgressStore
    public let pack: LevelPack

    @State private var preferredRunMoves: Bool = Self.loadPreference()
    @State private var path = NavigationPath()
    @State private var resumeSave: InProgressSave?
    @State private var lifetimeCompletions: Int?
    @State private var isShowingLevelsSheet = false
    @State private var isShowingStatsSheet = false

    public init(
        progressStore: any ProgressStore = UserDefaultsProgressStore(),
        pack: LevelPack = .bundled
    ) {
        self.progressStore = progressStore
        self.pack = pack
    }

    public var body: some View {
        NavigationStack(path: $path) {
            TitleView(
                preferredRunMoves: $preferredRunMoves,
                resumeSave: resumeSave,
                pack: pack,
                lifetimeCompletions: lifetimeCompletions,
                nextLevelNumber: nextLevelNumber,
                onPlay: { path.append(GameRoute.newGame(level: nextLevelNumber,
                                                         allowRunMoves: preferredRunMoves)) },
                onContinue: { path.append(GameRoute.resume) },
                onLevels: { isShowingLevelsSheet = true },
                onStats: { isShowingStatsSheet = true }
            )
            #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
            #endif
            .navigationDestination(for: GameRoute.self) { route in
                gameDestination(for: route)
            }
        }
        .onChange(of: preferredRunMoves) { _, new in
            Self.savePreference(new)
        }
        .task { await refreshTitleState() }
        .sheet(isPresented: $isShowingStatsSheet) {
            StatsSheet(store: progressStore)
                .ballTheme(theme)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $isShowingLevelsSheet) {
            TitleLevelSelectSheet(
                pack: pack,
                progressStore: progressStore,
                onPick: { level in
                    isShowingLevelsSheet = false
                    path.append(GameRoute.newGame(
                        level: level.number,
                        allowRunMoves: preferredRunMoves
                    ))
                }
            )
            .ballTheme(theme)
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: - Destinations

    @ViewBuilder
    private func gameDestination(for route: GameRoute) -> some View {
        let model = makeModel(for: route)
        BallSortGameView(model: model, showsBackButton: true)
            #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
            #endif
            .onAppear {
                // If this route asked to resume, kick off the load. The
                // game view ignores `tryResume` failures (just stays on
                // whatever default was constructed).
                if case .resume = route {
                    Task { _ = await model.tryResume() }
                }
            }
            .onDisappear {
                // Persist progress on the way out so the title screen can
                // offer Continue next time the user lands there.
                Task {
                    if model.session.status.isActive, model.session.moveCount > 0 {
                        await model.persistInProgress()
                    }
                    await refreshTitleState()
                }
            }
    }

    private func makeModel(for route: GameRoute) -> BallSortViewModel {
        switch route {
        case .newGame(let levelNumber, let allowRunMoves):
            let config = pack.level(number: levelNumber) ?? LevelConfig.tutorial
            let tubes = LevelGenerator().generate(config)
            let session = GameSession(
                config: config,
                tubes: tubes,
                allowRunMoves: allowRunMoves
            )
            return BallSortViewModel(
                session: session,
                progressStore: progressStore,
                pack: pack
            )
        case .resume:
            // Placeholder session — the .task in gameDestination will swap
            // in the resumed session.
            let level = resumeSave.flatMap { pack.level(number: $0.levelNumber) }
                ?? pack.level(number: 1)
                ?? LevelConfig.tutorial
            let tubes = LevelGenerator().generate(level)
            let session = GameSession(
                config: level,
                tubes: tubes,
                allowRunMoves: resumeSave?.allowRunMoves ?? preferredRunMoves
            )
            return BallSortViewModel(
                session: session,
                progressStore: progressStore,
                pack: pack
            )
        }
    }

    // MARK: - State refresh

    private var nextLevelNumber: Int {
        // First unplayed level (best <= 0 stars) — fallback to current max + 1
        // if everything is done.
        guard let counts = lifetimeCompletions else { return 1 }
        let target = counts + 1
        if pack.level(number: target) != nil { return target }
        return min(max(1, counts), pack.levels.count)
    }

    private func refreshTitleState() async {
        async let save = progressStore.loadInProgress()
        async let summary = progressStore.summary()
        let (s, sum) = await (save, summary)
        await MainActor.run {
            self.resumeSave = s
            self.lifetimeCompletions = sum.levelsCompleted
        }
    }

    // MARK: - Preference storage

    private static let preferenceKey = "BallSort.preferredRunMoves"

    private static func loadPreference() -> Bool {
        UserDefaults.standard.bool(forKey: preferenceKey)
    }

    private static func savePreference(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: preferenceKey)
    }
}

/// Routes pushed onto the root nav stack.
enum GameRoute: Hashable {
    case newGame(level: Int, allowRunMoves: Bool)
    case resume
}

/// Title-screen variant of the level-select sheet. The in-game variant lives
/// in `LevelSelectView` and pivots around an existing `BallSortViewModel`;
/// this one is presentation-only and just reports the picked level back.
private struct TitleLevelSelectSheet: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.ballTheme) private var theme

    let pack: LevelPack
    let progressStore: any ProgressStore
    let onPick: (LevelConfig) -> Void

    @State private var progress: [Int: LevelProgress] = [:]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(pack.levels) { level in
                        tile(for: level)
                    }
                }
                .padding(20)
            }
            .background(theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Levels")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.pageBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(theme.headlineColor)
                }
            }
            #endif
        }
        .task { await loadProgress() }
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 86, maximum: 120), spacing: 14)]
    }

    private func tile(for level: LevelConfig) -> some View {
        let progressRow = progress[level.number]
        let stars = progressRow?.bestRating.stars ?? 0

        return Button {
            onPick(level)
        } label: {
            VStack(spacing: 6) {
                Text("\(level.number)")
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .foregroundStyle(theme.headlineColor)
                Text(level.difficulty.rawValue.capitalized)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(theme.bodyColor.opacity(0.8))
                HStack(spacing: 2) {
                    ForEach(1...3, id: \.self) { star in
                        Image(systemName: star <= stars ? "star.fill" : "star")
                            .font(.caption2)
                            .foregroundStyle(star <= stars
                                             ? theme.hintTint
                                             : theme.bodyColor.opacity(0.3))
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 84)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(theme.bodyColor.opacity(0.15), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func loadProgress() async {
        let list = await progressStore.allProgress()
        self.progress = Dictionary(uniqueKeysWithValues: list.map { ($0.levelNumber, $0) })
    }
}
