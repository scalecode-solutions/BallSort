import SwiftUI
import BallSortKit

/// Drop-in ball-sort game scene.
///
/// `BallSortGameView` is the package's recommended entry point — no
/// navigation wrapper, so hosts can embed it inside their own
/// `NavigationStack` without nesting issues.
///
/// ### Standalone
/// ```swift
/// BallSortGameView()                       // owns the screen, internal header
/// BallSortGameView(initialLevelNumber: 5)  // jump to a specific level
/// ```
///
/// ### Embedded in a host
/// Pass `embedded: true` to hide the internal title row (the host's nav bar
/// supplies the title). Pass `isShowingStats: $yourBinding` /
/// `isShowingLevels: $yourBinding` / `isShowingSettings: $yourBinding` and
/// add your own toolbar buttons; the same sheets pop up.
public struct BallSortGameView: View {

    @State private var model: BallSortViewModel
    @State private var internalIsShowingStats = false
    @State private var internalIsShowingLevels = false
    @State private var internalIsShowingSettings = false
    @Environment(\.ballTheme) private var theme

    private let embedded: Bool
    private let externalStatsBinding: Binding<Bool>?
    private let externalLevelsBinding: Binding<Bool>?
    private let externalSettingsBinding: Binding<Bool>?

    /// Create a fresh game.
    ///
    /// - Parameter allowRunMoves: `nil` (default) reads the persisted user
    ///   preference (`BallSortViewModel.loadPreferredRunMoves()`). Pass an
    ///   explicit `true`/`false` to override.
    public init(
        progressStore: any ProgressStore = UserDefaultsProgressStore(),
        pack: LevelPack = .bundled,
        initialLevelNumber: Int = 1,
        allowRunMoves: Bool? = nil,
        embedded: Bool = false,
        isShowingStats: Binding<Bool>? = nil,
        isShowingLevels: Binding<Bool>? = nil,
        isShowingSettings: Binding<Bool>? = nil
    ) {
        let config = pack.level(number: initialLevelNumber) ?? LevelConfig.tutorial
        let tubes = LevelGenerator().generate(config)
        let runMoves = allowRunMoves ?? BallSortViewModel.loadPreferredRunMoves()
        let session = GameSession(
            config: config,
            tubes: tubes,
            allowRunMoves: runMoves
        )
        _model = State(initialValue: BallSortViewModel(
            session: session,
            progressStore: progressStore,
            pack: pack
        ))
        self.embedded = embedded
        self.externalStatsBinding = isShowingStats
        self.externalLevelsBinding = isShowingLevels
        self.externalSettingsBinding = isShowingSettings
    }

    /// Construct a view around an already-existing view-model (advanced use).
    public init(
        model: BallSortViewModel,
        embedded: Bool = false,
        isShowingStats: Binding<Bool>? = nil,
        isShowingLevels: Binding<Bool>? = nil,
        isShowingSettings: Binding<Bool>? = nil
    ) {
        _model = State(initialValue: model)
        self.embedded = embedded
        self.externalStatsBinding = isShowingStats
        self.externalLevelsBinding = isShowingLevels
        self.externalSettingsBinding = isShowingSettings
    }

    private var statsBinding: Binding<Bool> {
        externalStatsBinding ?? Binding(
            get: { internalIsShowingStats },
            set: { internalIsShowingStats = $0 }
        )
    }

    private var levelsBinding: Binding<Bool> {
        externalLevelsBinding ?? Binding(
            get: { internalIsShowingLevels },
            set: { internalIsShowingLevels = $0 }
        )
    }

    private var settingsBinding: Binding<Bool> {
        externalSettingsBinding ?? Binding(
            get: { internalIsShowingSettings },
            set: { internalIsShowingSettings = $0 }
        )
    }

    public var body: some View {
        ZStack(alignment: .top) {
            theme.pageBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                if !embedded {
                    Header(
                        runMovesEnabled: model.runMovesEnabled,
                        showLevels: { levelsBinding.wrappedValue = true },
                        showSettings: { settingsBinding.wrappedValue = true }
                    )
                    .padding(.horizontal)
                    .padding(.bottom, 6)
                }

                BoardStatusStrip(
                    model: model,
                    onShowStats: { statsBinding.wrappedValue = true }
                )
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 4)

                ControlBar(model: model)
                    .padding(.horizontal)
                    .padding(.bottom, 8)

                TubeRackView(model: model)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
            }
            .safeAreaPadding(.bottom, 8)

            if case .complete(let moves, let rating) = model.session.status, model.isShowingCelebration {
                ScoreCard(
                    rating: rating,
                    moves: moves,
                    optimal: model.session.optimalMoveCount,
                    levelNumber: model.session.config.number,
                    onReplay: { model.restart() },
                    onNextLevel: { model.advanceToNextLevel() }
                )
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.78),
                   value: model.isShowingCelebration)
        .sensoryFeedback(.from(.ballMoved), trigger: model.session.moveCount)
        .sensoryFeedback(.from(.tubeSelected), trigger: model.selectedTubeIndex)
        .sensoryFeedback(.from(.illegalTap), trigger: model.illegalTapCount) { _, new in new > 0 }
        .sensoryFeedback(.from(.tubeCompleted), trigger: model.tubeCompletedCount) { _, new in new > 0 }
        .sensoryFeedback(.from(.win), trigger: model.isShowingCelebration) { _, new in new }
        .sheet(isPresented: statsBinding) {
            StatsSheet(store: model.progressStore)
                .ballTheme(theme)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: levelsBinding) {
            LevelSelectView(model: model)
                .ballTheme(theme)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: settingsBinding) {
            SettingsSheet(model: model)
                .ballTheme(theme)
                .presentationDetents([.medium, .large])
        }
    }
}

private struct Header: View {
    @Environment(\.ballTheme) private var theme
    var runMovesEnabled: Bool
    var showLevels: () -> Void
    var showSettings: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Ball Sort")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(theme.headlineColor)
                // Tiny mode chip so the ruleset is visible at a glance.
                Text(runMovesEnabled ? "Run moves" : "Classic")
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(theme.bodyColor.opacity(0.65))
            }
            Spacer()
            chromeButton(systemImage: "square.grid.2x2.fill", label: "Levels", action: showLevels)
            chromeButton(systemImage: "gearshape.fill", label: "Settings", action: showSettings)
        }
    }

    private func chromeButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(theme.headlineColor)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay(
                            Circle().stroke(theme.bodyColor.opacity(0.18), lineWidth: 1)
                        )
                )
        }
        .accessibilityLabel(label)
    }
}
