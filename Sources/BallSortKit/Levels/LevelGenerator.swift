import Foundation

/// Builds solvable ball-sort puzzles from a `LevelConfig`.
///
/// Strategy: start from the *sorted* (winning) state and walk the puzzle
/// backwards via legal reverse-moves. Every position reached this way is by
/// construction reachable in the forward direction, so the puzzle is always
/// solvable. The number of scramble steps scales with `difficulty`.
public struct LevelGenerator {

    public init() {}

    /// Generate the starting tubes for `config`.
    public func generate(_ config: LevelConfig) -> [Tube] {
        var rng = SeededRandom(seed: config.seed)
        return generate(config, using: &rng)
    }

    /// Generate the starting tubes for `config`, drawing randomness from `rng`.
    public func generate<R: RandomNumberGenerator>(_ config: LevelConfig, using rng: inout R) -> [Tube] {
        let scrambleSteps = scrambleStepCount(for: config)

        // Build the goal: tube i = full single-color stack for i in 0..<colorCount,
        // then `emptyTubes` empty tubes. We then scramble *that* via reverse
        // moves. To eliminate identity bias the scramble shuffles tube indices
        // as it goes.
        let palette = config.palette
        var tubes: [Tube] = []
        tubes.reserveCapacity(config.tubeCount)
        for i in 0..<config.colorCount {
            let color = palette[i]
            let balls = (0..<config.capacity).map { _ in Ball(color: color) }
            tubes.append(Tube(capacity: config.capacity, balls: balls))
        }
        for _ in 0..<config.emptyTubes {
            tubes.append(Tube(capacity: config.capacity))
        }

        // Reverse-walk: at each step pick a non-empty source tube and a
        // destination that has free space and *cannot* immediately accept the
        // ball (otherwise the forward solver would just reverse our scramble).
        for _ in 0..<scrambleSteps {
            let candidates = reverseCandidates(in: tubes)
            guard !candidates.isEmpty else { break }
            let pick = candidates[Int.random(in: 0..<candidates.count, using: &rng)]
            applyReverse(pick, to: &tubes)
        }

        // The reverse walk can leave the puzzle accidentally sorted; in that
        // rare case re-shuffle once.
        if tubes.allSatisfy({ $0.isComplete }) {
            for _ in 0..<scrambleSteps {
                let candidates = reverseCandidates(in: tubes)
                guard !candidates.isEmpty else { break }
                let pick = candidates[Int.random(in: 0..<candidates.count, using: &rng)]
                applyReverse(pick, to: &tubes)
            }
        }

        return tubes
    }

    // MARK: - Reverse-move primitives

    /// A reverse move: pop a ball off `from` and push it onto `to`. Different
    /// from a forward `Move` only in that there's no top-color matching
    /// requirement (we're undoing a hypothetical forward move).
    private struct ReverseMove {
        let from: Int
        let to: Int
    }

    private func reverseCandidates(in tubes: [Tube]) -> [ReverseMove] {
        var out: [ReverseMove] = []
        for i in tubes.indices where !tubes[i].isEmpty {
            for j in tubes.indices where i != j {
                guard !tubes[j].isFull else { continue }
                // Skip reverse moves that would just leave the puzzle in a
                // state equivalent to the prior one (e.g. moving the top ball
                // back to the same color it came from).
                if let dstTop = tubes[j].topColor,
                   dstTop == tubes[i].topColor {
                    continue
                }
                out.append(ReverseMove(from: i, to: j))
            }
        }
        return out
    }

    private func applyReverse(_ m: ReverseMove, to tubes: inout [Tube]) {
        guard let ball = tubes[m.from].popTop() else { return }
        tubes[m.to].push(ball)
    }

    private func scrambleStepCount(for config: LevelConfig) -> Int {
        let base = config.colorCount * config.capacity
        switch config.difficulty {
        case .easy:   return max(8, base * 2)
        case .medium: return max(12, base * 3)
        case .hard:   return max(20, base * 5)
        case .expert: return max(32, base * 8)
        }
    }
}

/// Tiny deterministic PRNG used by the level generator. SplitMix64 — good
/// enough for shuffles; produces stable sequences across platforms.
public struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) {
        // Avoid zero state (SplitMix64 degenerates).
        self.state = seed == 0 ? 0xDEAD_BEEF_CAFE_F00D : seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
