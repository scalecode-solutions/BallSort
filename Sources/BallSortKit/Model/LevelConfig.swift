import Foundation

/// Description of a single ball-sort puzzle: how many tubes, how tall, how
/// many colors, plus the seed and difficulty bucket.
public struct LevelConfig: Hashable, Sendable, Codable, Identifiable {

    /// Difficulty bucket used by the level generator and shown in the level
    /// select UI.
    public enum Difficulty: String, CaseIterable, Sendable, Codable, Hashable {
        case easy
        case medium
        case hard
        case expert
    }

    public let id: UUID
    /// Stable level number used for ordering / persistence (1-based).
    public let number: Int
    /// Total number of tubes on the board.
    public let tubeCount: Int
    /// Maximum balls per tube. Each color has this many balls in the puzzle.
    public let capacity: Int
    /// Number of distinct colors.
    public let colorCount: Int
    /// Number of tubes that start empty. `tubeCount = colorCount + emptyTubes`.
    public let emptyTubes: Int
    /// Difficulty bucket.
    public let difficulty: Difficulty
    /// PRNG seed used to scramble the starting position.
    public let seed: UInt64
    /// Whether moves can transfer an entire same-colored run in a single tap.
    /// Defaults to `false` (single-ball moves) to keep the rules approachable.
    public let allowRunMoves: Bool

    public init(
        id: UUID = UUID(),
        number: Int,
        tubeCount: Int,
        capacity: Int,
        colorCount: Int,
        emptyTubes: Int,
        difficulty: Difficulty,
        seed: UInt64,
        allowRunMoves: Bool = false
    ) {
        precondition(tubeCount > 0)
        precondition(capacity > 0)
        precondition(colorCount > 0)
        precondition(emptyTubes >= 0)
        precondition(tubeCount == colorCount + emptyTubes,
                     "tubeCount must equal colorCount + emptyTubes")
        self.id = id
        self.number = number
        self.tubeCount = tubeCount
        self.capacity = capacity
        self.colorCount = colorCount
        self.emptyTubes = emptyTubes
        self.difficulty = difficulty
        self.seed = seed
        self.allowRunMoves = allowRunMoves
    }

    /// The first `colorCount` entries of `BallColor.allCases`. Stable so
    /// persistence keys derived from color names round-trip cleanly.
    public var palette: [BallColor] {
        Array(BallColor.allCases.prefix(colorCount))
    }
}

extension LevelConfig {
    /// Convenience starter level: 4 colors, 4 capacity, 2 empty tubes, fixed seed.
    public static let tutorial = LevelConfig(
        number: 1,
        tubeCount: 6,
        capacity: 4,
        colorCount: 4,
        emptyTubes: 2,
        difficulty: .easy,
        seed: 0xBA11_5081
    )
}
