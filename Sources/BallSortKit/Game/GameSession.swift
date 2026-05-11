import Foundation
import Observation

/// One ball-sort game in progress. Drives the UI via `@Observable`.
///
/// `GameSession` is intended to be used from the main actor (UI). It is not
/// `Sendable`; do not share instances across isolation boundaries.
@Observable
public final class GameSession {

    /// Single entry in the undo/redo history.
    ///
    /// `balls` stores the moved balls in **pop order** (top of source first),
    /// so undo can push them back onto the source in the same order to restore
    /// the original stack exactly.
    public struct HistoryEntry: Hashable, Sendable, Codable {
        public let move: Move
        public let balls: [Ball]

        public init(move: Move, balls: [Ball]) {
            precondition(balls.count == move.count,
                         "HistoryEntry.balls.count must match move.count")
            self.move = move
            self.balls = balls
        }
    }

    /// The level this session is playing.
    public let config: LevelConfig

    /// Initial tube state (used by `restart()`).
    public let initialTubes: [Tube]

    /// Live tube state.
    public private(set) var tubes: [Tube]

    /// Moves applied so far, oldest first.
    public private(set) var history: [HistoryEntry] = []

    /// Undone moves available to redo, most-recently-undone last.
    public private(set) var redoStack: [HistoryEntry] = []

    /// Whether moves transfer the entire same-colored top run in one step.
    /// Locked at construction — the ruleset can't change once a game starts.
    /// Defaults to `config.allowRunMoves` unless overridden at init.
    public let allowRunMoves: Bool

    /// Optimal move count for this start under the active ruleset, if known.
    /// Used to score the win rating; `nil` for unsolved or budget-exceeded
    /// puzzles.
    public var optimalMoveCount: Int?

    /// Timestamp when the current game began (resets on `restart()`).
    public private(set) var startedAt: Date

    /// Create a new session.
    /// - Parameter allowRunMoves: Pass `nil` to inherit the level's
    ///   `config.allowRunMoves`; pass `true`/`false` to lock the session
    ///   to that ruleset regardless of the level default.
    public init(
        config: LevelConfig,
        tubes: [Tube],
        allowRunMoves: Bool? = nil,
        optimalMoveCount: Int? = nil
    ) {
        precondition(tubes.count == config.tubeCount,
                     "Tube count must match config.tubeCount")
        self.config = config
        self.initialTubes = tubes
        self.tubes = tubes
        self.optimalMoveCount = optimalMoveCount
        self.startedAt = Date()
        self.allowRunMoves = allowRunMoves ?? config.allowRunMoves
    }

    // MARK: - Derived state

    public var moveCount: Int { history.count }
    public var canUndo: Bool { !history.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    /// True when every tube is empty or filled with one color.
    public var isSorted: Bool {
        tubes.allSatisfy { $0.isComplete }
    }

    /// All legal moves from the current state under the active ruleset.
    /// With run moves disabled each emitted move has `count == 1`; with run
    /// moves enabled, `count` is `min(srcTopRun, dstFreeSlots)`.
    public var legalMoves: [Move] {
        legalMoves(for: tubes, allowRunMoves: allowRunMoves)
    }

    /// Legal moves whose source is `from`.
    public func legalMoves(from tubeIndex: Int) -> [Move] {
        legalMoves.filter { $0.from == tubeIndex }
    }

    /// Whether `move` is currently legal under the active ruleset, including
    /// its `count`.
    public func isLegal(_ move: Move) -> Bool {
        guard tubes.indices.contains(move.from),
              tubes.indices.contains(move.to),
              move.from != move.to else { return false }
        let src = tubes[move.from]
        let dst = tubes[move.to]
        guard let top = src.topColor else { return false }
        // Destination must accept this color and have room for the entire run.
        if let dstTop = dst.topColor, dstTop != top { return false }
        guard move.count >= 1,
              move.count <= src.topRunLength,
              move.count <= dst.freeSlots else { return false }
        // When run moves are off, only single-ball transfers are legal.
        if !allowRunMoves && move.count != 1 { return false }
        return true
    }

    /// Whether *some* legal move exists from `from` to `to` under the active
    /// ruleset (ignores count — the engine picks the right count itself).
    public func canMove(from: Int, to: Int) -> Bool {
        guard tubes.indices.contains(from), tubes.indices.contains(to),
              from != to else { return false }
        let count = transferCount(from: from, to: to)
        return count > 0
    }

    /// How many balls would be transferred for a `from → to` tap under the
    /// active ruleset. `0` means the move is illegal.
    public func transferCount(from: Int, to: Int) -> Int {
        guard tubes.indices.contains(from), tubes.indices.contains(to),
              from != to else { return 0 }
        let src = tubes[from]
        let dst = tubes[to]
        guard let top = src.topColor else { return 0 }
        if let dstTop = dst.topColor, dstTop != top { return 0 }
        guard dst.freeSlots > 0 else { return 0 }
        let maxCount = allowRunMoves
            ? min(src.topRunLength, dst.freeSlots)
            : 1
        // Skip pointless full-uniform → empty shuffles.
        if dst.isEmpty,
           src.balls.count == src.topRunLength,
           src.balls.count == src.capacity {
            return 0
        }
        return maxCount
    }

    /// Build a fully-specified `Move` for a `from → to` tap, or `nil` if illegal.
    public func resolvedMove(from: Int, to: Int) -> Move? {
        let count = transferCount(from: from, to: to)
        guard count > 0 else { return nil }
        return Move(from: from, to: to, count: count)
    }

    /// Current game status.
    public var status: GameStatus {
        if isSorted {
            return .complete(
                moves: moveCount,
                rating: Rating(moves: moveCount, optimal: optimalMoveCount)
            )
        }
        if legalMoves.isEmpty {
            return .stuck(moves: moveCount)
        }
        return .active
    }

    // MARK: - Mutations

    /// Apply `move`. Clears the redo stack. No-op if illegal.
    public func apply(_ move: Move) {
        guard isLegal(move) else { return }
        var moved: [Ball] = []
        moved.reserveCapacity(move.count)
        for _ in 0..<move.count {
            guard let ball = tubes[move.from].popTop() else { return }
            moved.append(ball)
        }
        // Push onto destination in pop order — the bottom of the in-flight run
        // (oldest ball popped, i.e. the topmost on source) lands on top.
        for ball in moved {
            tubes[move.to].push(ball)
        }
        history.append(HistoryEntry(move: move, balls: moved))
        redoStack.removeAll(keepingCapacity: true)
    }

    /// Convenience: apply the resolved move for a `from → to` tap. Returns the
    /// move applied, or `nil` if illegal.
    @discardableResult
    public func applyMove(from: Int, to: Int) -> Move? {
        guard let move = resolvedMove(from: from, to: to) else { return nil }
        apply(move)
        return move
    }

    /// Reverse the most recent move.
    public func undo() {
        guard let last = history.popLast() else { return }
        // Pop `count` balls off destination (reversing the push order) and
        // push them back onto the source in the same order they were popped
        // originally. This restores the source's exact prior stack.
        for _ in 0..<last.move.count {
            _ = tubes[last.move.to].popTop()
        }
        for ball in last.balls.reversed() {
            tubes[last.move.from].push(ball)
        }
        redoStack.append(last)
    }

    /// Re-apply the most recently undone move.
    public func redo() {
        guard let last = redoStack.popLast() else { return }
        for _ in 0..<last.move.count {
            _ = tubes[last.move.from].popTop()
        }
        for ball in last.balls {
            tubes[last.move.to].push(ball)
        }
        history.append(last)
    }

    /// Reset to the initial tube layout for this level.
    public func restart() {
        tubes = initialTubes
        history.removeAll(keepingCapacity: true)
        redoStack.removeAll(keepingCapacity: true)
        startedAt = Date()
    }

    // MARK: - Private helpers

    /// Legal moves on an arbitrary tube layout. Pulled out so `legalMoves`
    /// (derived) and tooling that wants to ask the same question on a
    /// projected state can share the implementation.
    private func legalMoves(for tubes: [Tube], allowRunMoves: Bool) -> [Move] {
        var moves: [Move] = []
        for i in tubes.indices where !tubes[i].isEmpty {
            let src = tubes[i]
            for j in tubes.indices where i != j {
                let dst = tubes[j]
                guard let top = src.topColor else { continue }
                if let dstTop = dst.topColor, dstTop != top { continue }
                guard dst.freeSlots > 0 else { continue }
                // Skip full-uniform → empty no-op shuffles.
                if dst.isEmpty,
                   src.balls.count == src.topRunLength,
                   src.balls.count == src.capacity {
                    continue
                }
                let count = allowRunMoves
                    ? min(src.topRunLength, dst.freeSlots)
                    : 1
                moves.append(Move(from: i, to: j, count: count))
            }
        }
        return moves
    }
}
