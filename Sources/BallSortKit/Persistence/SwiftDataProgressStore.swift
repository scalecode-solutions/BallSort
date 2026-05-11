import Foundation
import SwiftData

/// SwiftData entity for per-level best-result tracking. Distinct from the
/// public ``LevelProgress`` value type so the persistence schema can evolve
/// without breaking the API surface.
@Model
public final class LevelProgressEntity {

    @Attribute(.unique) public var levelNumber: Int
    public var id: UUID
    public var bestRatingRaw: String
    public var bestMoveCount: Int
    public var timesPlayed: Int
    public var lastPlayed: Date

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
        self.bestRatingRaw = String(reflecting: bestRating)
        self.bestMoveCount = bestMoveCount
        self.timesPlayed = timesPlayed
        self.lastPlayed = lastPlayed
    }

    var bestRating: Rating {
        get {
            // Try to decode the rating from its `String(reflecting:)` form,
            // which yields "Module.Rating.threeStars" etc. Falling back to a
            // simple suffix match makes us resilient to module-name churn.
            for candidate in Rating.allCases {
                let suffix = ".\(candidate)"
                if bestRatingRaw.hasSuffix(suffix) { return candidate }
            }
            return .twoStars
        }
        set { bestRatingRaw = String(reflecting: newValue) }
    }

    func toValue() -> LevelProgress {
        LevelProgress(
            id: id,
            levelNumber: levelNumber,
            bestRating: bestRating,
            bestMoveCount: bestMoveCount,
            timesPlayed: timesPlayed,
            lastPlayed: lastPlayed
        )
    }
}

/// SwiftData entity for a single completed game.
@Model
public final class CompletedGameEntity {

    @Attribute(.unique) public var id: UUID
    public var date: Date
    public var levelNumber: Int
    public var moves: Int
    public var ratingRaw: String
    public var duration: TimeInterval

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
        self.ratingRaw = String(reflecting: rating)
        self.duration = duration
    }

    convenience init(_ game: CompletedGame) {
        self.init(
            id: game.id,
            date: game.date,
            levelNumber: game.levelNumber,
            moves: game.moves,
            rating: game.rating,
            duration: game.duration
        )
    }

    var rating: Rating {
        for candidate in Rating.allCases {
            let suffix = ".\(candidate)"
            if ratingRaw.hasSuffix(suffix) { return candidate }
        }
        return .twoStars
    }

    func toValue() -> CompletedGame {
        CompletedGame(
            id: id,
            date: date,
            levelNumber: levelNumber,
            moves: moves,
            rating: rating,
            duration: duration
        )
    }
}

/// `ProgressStore` implementation backed by SwiftData. Use this when you
/// need queryable history with growth potential beyond a few hundred games —
/// it indexes records and supports sorted, limited fetches.
///
/// `@ModelActor` gives the store its own isolated `ModelContext` so all
/// access is serialized; the actor itself satisfies `ProgressStore`'s
/// `Sendable` requirement.
@ModelActor
public actor SwiftDataProgressStore: ProgressStore {

    /// Convenience initializer that builds the store's `ModelContainer`
    /// internally. Pass `inMemory: true` for tests / ephemeral runs.
    ///
    /// On iOS, `Library/Application Support` is not auto-created, so this
    /// initializer ensures the directory exists and points the SwiftData
    /// store at an explicit URL inside it.
    public init(inMemory: Bool = false) throws {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            let fm = FileManager.default
            let appSupport = try fm.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let storeURL = appSupport.appendingPathComponent("BallSortProgress.store")
            configuration = ModelConfiguration(url: storeURL)
        }
        let container = try ModelContainer(
            for: CompletedGameEntity.self, LevelProgressEntity.self,
            configurations: configuration
        )
        self.modelContainer = container
        let context = ModelContext(container)
        self.modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }

    // MARK: - ProgressStore

    public func record(_ game: CompletedGame) async {
        modelContext.insert(CompletedGameEntity(game))

        // Update or create best-progress entity for this level.
        let target = game.levelNumber
        let descriptor = FetchDescriptor<LevelProgressEntity>(
            predicate: #Predicate { $0.levelNumber == target }
        )
        let existing = (try? modelContext.fetch(descriptor))?.first
        if let entity = existing {
            entity.timesPlayed += 1
            let beats = game.rating.stars > entity.bestRating.stars
                || (game.rating.stars == entity.bestRating.stars && game.moves < entity.bestMoveCount)
            if beats {
                entity.bestRating = game.rating
                entity.bestMoveCount = game.moves
            }
            entity.lastPlayed = game.date
        } else {
            modelContext.insert(LevelProgressEntity(
                levelNumber: game.levelNumber,
                bestRating: game.rating,
                bestMoveCount: game.moves,
                timesPlayed: 1,
                lastPlayed: game.date
            ))
        }
        try? modelContext.save()
    }

    public func progress(forLevel levelNumber: Int) async -> LevelProgress? {
        let descriptor = FetchDescriptor<LevelProgressEntity>(
            predicate: #Predicate { $0.levelNumber == levelNumber }
        )
        return (try? modelContext.fetch(descriptor))?.first?.toValue()
    }

    public func allProgress() async -> [LevelProgress] {
        let descriptor = FetchDescriptor<LevelProgressEntity>(
            sortBy: [SortDescriptor(\.levelNumber)]
        )
        let entities = (try? modelContext.fetch(descriptor)) ?? []
        return entities.map { $0.toValue() }
    }

    public func summary() async -> StatsSummary {
        let games = (try? modelContext.fetch(FetchDescriptor<CompletedGameEntity>())) ?? []
        let progress = (try? modelContext.fetch(FetchDescriptor<LevelProgressEntity>())) ?? []
        let totalStars = progress.reduce(0) { $0 + $1.bestRating.stars }
        let threeStars = progress.filter { $0.bestRating == .threeStars }.count
        return StatsSummary(
            gamesPlayed: games.count,
            levelsCompleted: progress.count,
            totalStars: totalStars,
            threeStarCount: threeStars
        )
    }

    public func history(limit: Int) async -> [CompletedGame] {
        var descriptor = FetchDescriptor<CompletedGameEntity>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = max(0, limit)
        let entities = (try? modelContext.fetch(descriptor)) ?? []
        return entities.map { $0.toValue() }
    }

    // In-progress saves are kept in UserDefaults — they're small, single-row,
    // and unioning two storage backends here would just be ceremony.
    private static let inProgressKey = "dev.scalecode.BallSort.inProgress.swiftdata"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public func saveInProgress(_ snapshot: InProgressSave) async {
        guard let data = try? encoder.encode(snapshot) else { return }
        UserDefaults.standard.set(data, forKey: Self.inProgressKey)
    }

    public func loadInProgress() async -> InProgressSave? {
        guard let data = UserDefaults.standard.data(forKey: Self.inProgressKey) else {
            return nil
        }
        return try? decoder.decode(InProgressSave.self, from: data)
    }

    public func clearInProgress() async {
        UserDefaults.standard.removeObject(forKey: Self.inProgressKey)
    }

    public func reset() async {
        try? modelContext.delete(model: CompletedGameEntity.self)
        try? modelContext.delete(model: LevelProgressEntity.self)
        try? modelContext.save()
        await clearInProgress()
    }
}
