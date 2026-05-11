import Foundation

/// Result of grading a candidate move against perfect play.
public enum MoveGrade: Sendable, Hashable {
    /// The move keeps the position winnable (a sorted-state continuation
    /// still exists within the solver's budget).
    case keepsWinnable
    /// The position was winnable before the move but unwinnable after.
    case breaksWinnable
    /// The position was already unwinnable; this move can't make it worse.
    case unrecoverable
}

/// BFS solver for ball-sort puzzles.
///
/// Encodes each board as a canonical hashable signature (tube contents sorted
/// lexicographically) so positions reachable by reordering equivalent tubes
/// hash to the same key — that fold alone shrinks the search space by a
/// factor of `(N - emptyTubes)!` in many puzzles.
///
/// Every public method takes an `allowRunMoves` flag so the solver mirrors
/// the ruleset the player is using; the search space under run moves is
/// strictly smaller (one transfer per legal pour instead of one per ball).
///
/// Not `Sendable`; intended for single-actor use (typically the main actor).
public final class Solver {

    /// Maximum number of states the BFS expands before giving up. Tuned to
    /// solve every bundled level (capacity 4, up to 8 colors) well under a
    /// second on Apple silicon while still bailing on truly adversarial input.
    public var nodeBudget: Int = 200_000

    public init(nodeBudget: Int = 200_000) {
        self.nodeBudget = nodeBudget
    }

    // MARK: - Hashable state

    /// Canonical signature of a board: each tube reduced to its color
    /// sequence (bottom→top), then the tube list sorted. Hashable + Equatable
    /// for use as a visited-set key.
    struct StateKey: Hashable {
        let tubes: [[BallColor]]

        init(_ tubes: [Tube]) {
            self.tubes = tubes
                .map { $0.balls.map(\.color) }
                .sorted(by: Self.lexLess)
        }

        private static func lexLess(_ a: [BallColor], _ b: [BallColor]) -> Bool {
            for (x, y) in zip(a, b) where x != y {
                return x.rawValue < y.rawValue
            }
            return a.count < b.count
        }
    }

    // MARK: - Public API

    /// Whether the board is already sorted (every tube empty or single-color full).
    public func isSorted(_ tubes: [Tube]) -> Bool {
        tubes.allSatisfy { $0.isComplete }
    }

    /// Whether a sequence of legal moves can sort the board under the given ruleset.
    public func isWinnable(_ tubes: [Tube], allowRunMoves: Bool = false) -> Bool {
        solve(tubes, allowRunMoves: allowRunMoves) != nil
    }

    /// BFS for the shortest legal move sequence that sorts the board.
    /// Returns `nil` if unwinnable or the node budget was exhausted.
    public func solve(_ tubes: [Tube], allowRunMoves: Bool = false) -> [Move]? {
        if isSorted(tubes) { return [] }

        struct Node {
            let tubes: [Tube]
            let path: [Move]
        }

        var visited: Set<StateKey> = [StateKey(tubes)]
        var queue: [Node] = [Node(tubes: tubes, path: [])]
        var head = 0
        var expanded = 0

        while head < queue.count {
            let node = queue[head]
            head += 1
            expanded += 1
            if expanded > nodeBudget { return nil }

            for move in legalMoves(for: node.tubes, allowRunMoves: allowRunMoves) {
                var next = node.tubes
                guard applyMove(move, to: &next) else { continue }
                if isSorted(next) {
                    return node.path + [move]
                }
                let key = StateKey(next)
                if visited.insert(key).inserted {
                    queue.append(Node(tubes: next, path: node.path + [move]))
                }
            }
        }
        return nil
    }

    /// Suggest a move from `tubes` that keeps the position winnable when
    /// possible. Falls back to any legal move otherwise.
    public func hint(for tubes: [Tube], allowRunMoves: Bool = false) -> Move? {
        let legal = legalMoves(for: tubes, allowRunMoves: allowRunMoves)
        guard !legal.isEmpty else { return nil }
        if let path = solve(tubes, allowRunMoves: allowRunMoves), let first = path.first {
            return first
        }
        return legal.first
    }

    /// Grade a candidate move against perfect play.
    public func grade(_ move: Move, on tubes: [Tube], allowRunMoves: Bool = false) -> MoveGrade {
        guard isWinnable(tubes, allowRunMoves: allowRunMoves) else { return .unrecoverable }
        var next = tubes
        guard applyMove(move, to: &next) else { return .unrecoverable }
        return isWinnable(next, allowRunMoves: allowRunMoves) ? .keepsWinnable : .breaksWinnable
    }

    // MARK: - Internals

    /// Legal moves on `tubes`, excluding obviously redundant transfers
    /// (whole-uniform-tube → empty-tube swaps).
    func legalMoves(for tubes: [Tube], allowRunMoves: Bool = false) -> [Move] {
        var moves: [Move] = []
        for i in tubes.indices where !tubes[i].isEmpty {
            let src = tubes[i]
            for j in tubes.indices where i != j {
                let dst = tubes[j]
                guard let top = src.topColor else { continue }
                if let dstTop = dst.topColor, dstTop != top { continue }
                guard dst.freeSlots > 0 else { continue }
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

    /// Apply `move` to a mutable `tubes` projection. Validates fully up
    /// front (range, color compatibility, run length, destination capacity)
    /// so the commit phase is total.
    private func applyMove(_ move: Move, to tubes: inout [Tube]) -> Bool {
        guard tubes.indices.contains(move.from),
              tubes.indices.contains(move.to),
              move.from != move.to,
              move.count >= 1 else { return false }
        let src = tubes[move.from]
        let dst = tubes[move.to]
        guard let topColor = src.topColor else { return false }
        if let dstTop = dst.topColor, dstTop != topColor { return false }
        guard move.count <= src.topRunLength,
              move.count <= dst.freeSlots else { return false }

        var popped: [Ball] = []
        popped.reserveCapacity(move.count)
        for _ in 0..<move.count {
            popped.append(tubes[move.from].popTop()!)
        }
        for ball in popped {
            tubes[move.to].push(ball)
        }
        return true
    }
}
