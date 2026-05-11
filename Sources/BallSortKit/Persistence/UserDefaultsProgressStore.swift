import Foundation

/// Default `ProgressStore` backed by `UserDefaults`. Zero dependencies; fine
/// for modest volumes (hundreds of games + per-level progress). For richer
/// history queries, swap in `SwiftDataProgressStore`.
public actor UserDefaultsProgressStore: ProgressStore {

    private let defaults: UserDefaults
    private let historyKey: String
    private let progressKey: String
    private let inProgressKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(
        suiteName: String? = nil,
        historyKey: String = "dev.scalecode.BallSort.completedGames",
        progressKey: String = "dev.scalecode.BallSort.levelProgress",
        inProgressKey: String = "dev.scalecode.BallSort.inProgress"
    ) {
        if let suiteName, let suite = UserDefaults(suiteName: suiteName) {
            self.defaults = suite
        } else {
            self.defaults = .standard
        }
        self.historyKey = historyKey
        self.progressKey = progressKey
        self.inProgressKey = inProgressKey
    }

    // MARK: - ProgressStore

    public func record(_ game: CompletedGame) async {
        var history = loadHistory()
        history.append(game)
        saveHistory(history)

        var progress = loadProgress()
        let existing = progress[game.levelNumber]
        let isImprovement = existing == nil
            || game.rating.stars > (existing?.bestRating.stars ?? 0)
            || (game.rating.stars == (existing?.bestRating.stars ?? 0)
                && game.moves < (existing?.bestMoveCount ?? .max))
        let timesPlayed = (existing?.timesPlayed ?? 0) + 1
        let best = LevelProgress(
            id: existing?.id ?? UUID(),
            levelNumber: game.levelNumber,
            bestRating: isImprovement ? game.rating : (existing?.bestRating ?? game.rating),
            bestMoveCount: isImprovement ? game.moves : (existing?.bestMoveCount ?? game.moves),
            timesPlayed: timesPlayed,
            lastPlayed: game.date
        )
        progress[game.levelNumber] = best
        saveProgress(progress)
    }

    public func progress(forLevel levelNumber: Int) async -> LevelProgress? {
        loadProgress()[levelNumber]
    }

    public func allProgress() async -> [LevelProgress] {
        loadProgress().values.sorted { $0.levelNumber < $1.levelNumber }
    }

    public func summary() async -> StatsSummary {
        let history = loadHistory()
        let progress = loadProgress()
        let totalStars = progress.values.reduce(0) { $0 + $1.bestRating.stars }
        let threeStars = progress.values.filter { $0.bestRating == .threeStars }.count
        return StatsSummary(
            gamesPlayed: history.count,
            levelsCompleted: progress.count,
            totalStars: totalStars,
            threeStarCount: threeStars
        )
    }

    public func history(limit: Int) async -> [CompletedGame] {
        let games = loadHistory().sorted { $0.date > $1.date }
        return Array(games.prefix(max(0, limit)))
    }

    public func saveInProgress(_ snapshot: InProgressSave) async {
        guard let data = try? encoder.encode(snapshot) else { return }
        defaults.set(data, forKey: inProgressKey)
    }

    public func loadInProgress() async -> InProgressSave? {
        guard let data = defaults.data(forKey: inProgressKey) else { return nil }
        return try? decoder.decode(InProgressSave.self, from: data)
    }

    public func clearInProgress() async {
        defaults.removeObject(forKey: inProgressKey)
    }

    public func reset() async {
        defaults.removeObject(forKey: historyKey)
        defaults.removeObject(forKey: progressKey)
        defaults.removeObject(forKey: inProgressKey)
    }

    // MARK: - Helpers

    private func loadHistory() -> [CompletedGame] {
        guard let data = defaults.data(forKey: historyKey),
              let games = try? decoder.decode([CompletedGame].self, from: data) else {
            return []
        }
        return games
    }

    private func saveHistory(_ games: [CompletedGame]) {
        guard let data = try? encoder.encode(games) else { return }
        defaults.set(data, forKey: historyKey)
    }

    private func loadProgress() -> [Int: LevelProgress] {
        guard let data = defaults.data(forKey: progressKey),
              let list = try? decoder.decode([LevelProgress].self, from: data) else {
            return [:]
        }
        return Dictionary(uniqueKeysWithValues: list.map { ($0.levelNumber, $0) })
    }

    private func saveProgress(_ dict: [Int: LevelProgress]) {
        let list = Array(dict.values)
        guard let data = try? encoder.encode(list) else { return }
        defaults.set(data, forKey: progressKey)
    }
}
