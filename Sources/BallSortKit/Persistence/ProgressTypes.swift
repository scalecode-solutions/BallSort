import Foundation

/// Best-known result for a single level.
public struct LevelProgress: Sendable, Hashable, Codable, Identifiable {
    public let id: UUID
    public let levelNumber: Int
    public let bestRating: Rating
    public let bestMoveCount: Int
    public let timesPlayed: Int
    public let lastPlayed: Date

    public init(
        id: UUID = UUID(),
        levelNumber: Int,
        bestRating: Rating,
        bestMoveCount: Int,
        timesPlayed: Int,
        lastPlayed: Date = Date()
    ) {
        self.id = id
        self.levelNumber = levelNumber
        self.bestRating = bestRating
        self.bestMoveCount = bestMoveCount
        self.timesPlayed = timesPlayed
        self.lastPlayed = lastPlayed
    }
}

/// A finished game, suitable for stats aggregation.
public struct CompletedGame: Sendable, Hashable, Codable, Identifiable {
    public let id: UUID
    public let date: Date
    public let levelNumber: Int
    public let moves: Int
    public let rating: Rating
    public let duration: TimeInterval

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        levelNumber: Int,
        moves: Int,
        rating: Rating,
        duration: TimeInterval
    ) {
        self.id = id
        self.date = date
        self.levelNumber = levelNumber
        self.moves = moves
        self.rating = rating
        self.duration = duration
    }
}

/// Aggregate stats across many `CompletedGame`s.
public struct StatsSummary: Sendable, Hashable, Codable {
    public let gamesPlayed: Int
    public let levelsCompleted: Int
    public let totalStars: Int
    public let threeStarCount: Int

    public static let empty = StatsSummary(
        gamesPlayed: 0,
        levelsCompleted: 0,
        totalStars: 0,
        threeStarCount: 0
    )

    public init(gamesPlayed: Int, levelsCompleted: Int, totalStars: Int, threeStarCount: Int) {
        self.gamesPlayed = gamesPlayed
        self.levelsCompleted = levelsCompleted
        self.totalStars = totalStars
        self.threeStarCount = threeStarCount
    }
}

/// A serialized in-progress game suitable for resuming after the app
/// is backgrounded / relaunched.
public struct InProgressSave: Sendable, Hashable, Codable {
    public let levelNumber: Int
    public let tubes: [Tube]
    public let history: [GameSession.HistoryEntry]
    public let optimalMoveCount: Int?
    /// Ruleset the session is locked to. Captured so a resumed game keeps
    /// the same rules the player started with.
    public let allowRunMoves: Bool
    public let savedAt: Date

    public init(
        levelNumber: Int,
        tubes: [Tube],
        history: [GameSession.HistoryEntry],
        optimalMoveCount: Int?,
        allowRunMoves: Bool,
        savedAt: Date = Date()
    ) {
        self.levelNumber = levelNumber
        self.tubes = tubes
        self.history = history
        self.optimalMoveCount = optimalMoveCount
        self.allowRunMoves = allowRunMoves
        self.savedAt = savedAt
    }

    // Backwards-compatible decode — older saves (pre-run-moves) miss this
    // field; default it to `false` (classic single-ball moves).
    private enum CodingKeys: String, CodingKey {
        case levelNumber, tubes, history, optimalMoveCount, allowRunMoves, savedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.levelNumber = try c.decode(Int.self, forKey: .levelNumber)
        self.tubes = try c.decode([Tube].self, forKey: .tubes)
        self.history = try c.decode([GameSession.HistoryEntry].self, forKey: .history)
        self.optimalMoveCount = try c.decodeIfPresent(Int.self, forKey: .optimalMoveCount)
        self.allowRunMoves = try c.decodeIfPresent(Bool.self, forKey: .allowRunMoves) ?? false
        self.savedAt = try c.decode(Date.self, forKey: .savedAt)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(levelNumber, forKey: .levelNumber)
        try c.encode(tubes, forKey: .tubes)
        try c.encode(history, forKey: .history)
        try c.encodeIfPresent(optimalMoveCount, forKey: .optimalMoveCount)
        try c.encode(allowRunMoves, forKey: .allowRunMoves)
        try c.encode(savedAt, forKey: .savedAt)
    }
}
