import SwiftUI
import BallSortKit

/// View-model coordinating a ``GameSession``, transient UI state (selection,
/// hint, in-flight balls), and an optional ``ProgressStore`` for persistence.
///
/// The session's ruleset (``GameSession/allowRunMoves``) is locked at
/// construction — to play a different mode, start a new session from the
/// title screen.
@MainActor
@Observable
public final class BallSortViewModel {

    /// Snapshot of a move that is currently animating from one tube to another.
    /// `balls` is in pop order (topmost of source first), matching how the
    /// engine recorded the move.
    public struct InFlightMove: Equatable, Sendable {
        public let move: Move
        public let balls: [Ball]
        public let startedAt: Date
        public let duration: TimeInterval
    }

    public private(set) var session: GameSession
    public let solver = Solver()
    public let progressStore: any ProgressStore
    public let pack: LevelPack

    /// Base duration of the in-flight arc. Long runs scale slightly above this.
    public var arcDuration: TimeInterval = 0.36

    /// The tube the player has tapped first; balls move out of this one on
    /// the next tap.
    public var selectedTubeIndex: Int?

    /// Move the solver currently suggests; cleared on apply.
    public var hintedMove: Move?

    /// Non-nil while balls are mid-flight; gates other interactions.
    public private(set) var inFlightMove: InFlightMove?

    /// 0...1 progress while the win celebration is playing.
    public var celebrationProgress: Double = 0
    public var celebrationSeed: Double = 0
    public var isShowingCelebration: Bool = false

    /// Set once when the current game has been recorded to stats (avoids dupes).
    public var didRecordCurrentGame = false

    /// Bumped whenever an illegal tap happens, so views can hook
    /// `.sensoryFeedback` to it.
    public private(set) var illegalTapCount: Int = 0

    /// Bumped whenever a tube becomes complete on this move.
    public private(set) var tubeCompletedCount: Int = 0

    public init(
        session: GameSession,
        progressStore: any ProgressStore = UserDefaultsProgressStore(),
        pack: LevelPack = .bundled
    ) {
        self.session = session
        self.progressStore = progressStore
        self.pack = pack
    }

    /// The ruleset the current session is locked to. Reflects
    /// ``GameSession/allowRunMoves`` for convenience.
    public var runMovesEnabled: Bool { session.allowRunMoves }

    // MARK: - Tap routing

    /// Handle a tap on the tube at `index`. Selects, deselects, or applies a move.
    public func tap(tubeIndex index: Int) {
        guard inFlightMove == nil, session.status.isActive else { return }
        guard session.tubes.indices.contains(index) else { return }

        if let selected = selectedTubeIndex {
            if selected == index {
                selectedTubeIndex = nil
                return
            }
            if let move = session.resolvedMove(from: selected, to: index) {
                apply(move)
                return
            }
            // Tap on another non-empty tube switches selection.
            if !session.tubes[index].isEmpty {
                selectedTubeIndex = index
                hintedMove = nil
                return
            }
            // Otherwise treat as a deselect + illegal-tap signal.
            selectedTubeIndex = nil
            illegalTapCount &+= 1
            return
        }

        // No current selection.
        if session.tubes[index].isEmpty {
            illegalTapCount &+= 1
            return
        }
        selectedTubeIndex = index
        hintedMove = nil
    }

    // MARK: - Actions

    public func apply(_ move: Move) {
        guard inFlightMove == nil, session.isLegal(move) else {
            illegalTapCount &+= 1
            return
        }
        // Capture the balls that are about to move so the in-flight overlay
        // can render the run as a stack. Topmost-of-source is index 0
        // (matches the engine's pop order).
        let src = session.tubes[move.from]
        let topRun = Array(src.balls.suffix(move.count).reversed())
        guard topRun.count == move.count else {
            illegalTapCount &+= 1
            return
        }

        let inFlight = InFlightMove(
            move: move,
            balls: topRun,
            startedAt: Date(),
            duration: arcDuration
        )
        withAnimation(.easeOut(duration: 0.14)) {
            inFlightMove = inFlight
            selectedTubeIndex = nil
            hintedMove = nil
        }

        Task { @MainActor [weak self, inFlight] in
            try? await Task.sleep(for: .seconds(inFlight.duration))
            guard let self else { return }
            guard self.inFlightMove == inFlight else { return }
            let wasCompleteBefore = self.session.tubes[inFlight.move.to].isComplete
            withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                self.session.apply(inFlight.move)
                self.inFlightMove = nil
            }
            let isCompleteAfter = self.session.tubes[inFlight.move.to].isComplete
            if isCompleteAfter, !wasCompleteBefore {
                self.tubeCompletedCount &+= 1
            }
            if !self.session.status.isActive {
                try? await Task.sleep(for: .milliseconds(400))
            }
            self.checkForCompletion()
        }
    }

    public func undo() {
        guard inFlightMove == nil else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
            session.undo()
            selectedTubeIndex = nil
            hintedMove = nil
        }
        if session.status.isActive {
            isShowingCelebration = false
            celebrationProgress = 0
        }
    }

    public func redo() {
        guard inFlightMove == nil else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
            session.redo()
            selectedTubeIndex = nil
            hintedMove = nil
        }
        checkForCompletion()
    }

    public func restart() {
        cancelInFlight()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
            session.restart()
            selectedTubeIndex = nil
            hintedMove = nil
            isShowingCelebration = false
            celebrationProgress = 0
            didRecordCurrentGame = false
        }
    }

    /// Restart the current level under a (possibly different) ruleset. Used
    /// by the Settings sheet when the player flips the Run Moves toggle —
    /// the engine locks `allowRunMoves` per-session, so we throw away the
    /// current session and start a new one with the requested ruleset.
    /// Also clears any in-progress save (the old game is gone).
    public func restart(allowRunMoves: Bool) {
        cancelInFlight()
        load(level: session.config, allowRunMoves: allowRunMoves)
        let store = progressStore
        Task { await store.clearInProgress() }
    }

    public func requestHint() {
        guard inFlightMove == nil, session.status.isActive else { return }
        hintedMove = solver.hint(
            for: session.tubes,
            allowRunMoves: session.allowRunMoves
        )
        if let from = hintedMove?.from {
            selectedTubeIndex = from
        }
    }

    /// Move to the next level in the pack. If we're at the end of the pack,
    /// stays on the current level. Preserves the ruleset.
    public func advanceToNextLevel() {
        let current = session.config.number
        guard let next = pack.level(number: current + 1) else {
            restart()
            return
        }
        load(level: next)
    }

    /// Load a specific level by its config. Preserves the current session's
    /// ruleset (`allowRunMoves`).
    public func load(level config: LevelConfig) {
        load(level: config, allowRunMoves: session.allowRunMoves)
    }

    /// Load a specific level with an explicit ruleset. The new session is
    /// locked to `allowRunMoves` for its whole lifetime.
    public func load(level config: LevelConfig, allowRunMoves: Bool) {
        cancelInFlight()
        let generator = LevelGenerator()
        let tubes = generator.generate(config)
        let solver = self.solver
        let optimal = solver.solve(tubes, allowRunMoves: allowRunMoves)?.count
        let newSession = GameSession(
            config: config,
            tubes: tubes,
            allowRunMoves: allowRunMoves,
            optimalMoveCount: optimal
        )
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            session = newSession
            selectedTubeIndex = nil
            hintedMove = nil
            isShowingCelebration = false
            celebrationProgress = 0
            didRecordCurrentGame = false
        }
    }

    private func cancelInFlight() {
        inFlightMove = nil
    }

    // MARK: - Derived state

    /// Legal destination tube indices when there's a current selection.
    public var legalDestinations: [Int] {
        guard let from = selectedTubeIndex else { return [] }
        return session.legalMoves(from: from).map(\.to)
    }

    public func isHintSource(_ index: Int) -> Bool {
        hintedMove?.from == index
    }

    public func isHintDestination(_ index: Int) -> Bool {
        hintedMove?.to == index
    }

    // MARK: - Completion

    private func checkForCompletion() {
        guard case .complete(let moves, let rating) = session.status else {
            isShowingCelebration = false
            return
        }
        isShowingCelebration = true
        celebrationSeed = Double.random(in: 0..<1)
        celebrationProgress = 0
        guard !didRecordCurrentGame else { return }
        didRecordCurrentGame = true

        let game = CompletedGame(
            levelNumber: session.config.number,
            moves: moves,
            rating: rating,
            duration: Date().timeIntervalSince(session.startedAt)
        )
        let store = progressStore
        Task {
            await store.record(game)
            await store.clearInProgress()
        }
    }

    // MARK: - Persistence hooks

    /// Persist the current state so a future `tryResume()` can pick it up.
    public func persistInProgress() async {
        let snapshot = InProgressSave(
            levelNumber: session.config.number,
            tubes: session.tubes,
            history: session.history,
            optimalMoveCount: session.optimalMoveCount,
            allowRunMoves: session.allowRunMoves
        )
        await progressStore.saveInProgress(snapshot)
    }

    // MARK: - Run-moves preference (UserDefaults)

    /// Persisted user preference for `allowRunMoves`. Stored as a `Bool` —
    /// when the key is absent (first launch), reads as `false`. Used by
    /// ``BallSortGameView`` to default new sessions to the player's last
    /// choice, and by ``SettingsSheet`` to write the choice back.
    public static let preferredRunMovesKey = "BallSort.preferredRunMoves"

    public static func loadPreferredRunMoves() -> Bool {
        UserDefaults.standard.bool(forKey: preferredRunMovesKey)
    }

    public static func savePreferredRunMoves(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: preferredRunMovesKey)
    }

    /// If the store has a saved in-progress game, load it into a fresh
    /// session and return `true`. The resumed session inherits the saved
    /// ruleset, not the current one.
    @discardableResult
    public func tryResume() async -> Bool {
        guard let save = await progressStore.loadInProgress(),
              let config = pack.level(number: save.levelNumber) else {
            return false
        }
        let baseTubes = LevelGenerator().generate(config)
        let restoredSession = GameSession(
            config: config,
            tubes: baseTubes,
            allowRunMoves: save.allowRunMoves,
            optimalMoveCount: save.optimalMoveCount
        )
        for entry in save.history {
            restoredSession.apply(entry.move)
        }
        await MainActor.run {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                self.session = restoredSession
                self.selectedTubeIndex = nil
                self.hintedMove = nil
                self.isShowingCelebration = false
                self.celebrationProgress = 0
                self.didRecordCurrentGame = false
            }
        }
        return true
    }
}
