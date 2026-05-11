import Testing
import Foundation
@testable import BallSortKit

@Suite("UserDefaultsProgressStore")
struct UserDefaultsProgressStoreTests {

    private func makeStore() -> UserDefaultsProgressStore {
        // Use an ephemeral suite + keys to keep tests isolated from the
        // standard defaults of any host.
        let suite = "dev.scalecode.BallSortTests.\(UUID().uuidString)"
        return UserDefaultsProgressStore(
            suiteName: suite,
            historyKey: "history",
            progressKey: "progress",
            inProgressKey: "inProgress"
        )
    }

    @Test func emptyStoreReturnsEmptySummary() async {
        let store = makeStore()
        let summary = await store.summary()
        #expect(summary.gamesPlayed == 0)
        #expect(summary.levelsCompleted == 0)
        #expect(summary.totalStars == 0)
        #expect(summary.threeStarCount == 0)
    }

    @Test func recordingUpdatesSummaryAndProgress() async {
        let store = makeStore()
        await store.record(CompletedGame(levelNumber: 1, moves: 12, rating: .threeStars, duration: 60))
        await store.record(CompletedGame(levelNumber: 1, moves: 18, rating: .twoStars, duration: 80))
        await store.record(CompletedGame(levelNumber: 2, moves: 22, rating: .twoStars, duration: 75))

        let summary = await store.summary()
        #expect(summary.gamesPlayed == 3)
        #expect(summary.levelsCompleted == 2)
        // Level 1 best is threeStars (3), level 2 best is twoStars (2) → 5 stars total.
        #expect(summary.totalStars == 5)
        #expect(summary.threeStarCount == 1)

        let level1 = await store.progress(forLevel: 1)
        #expect(level1?.bestRating == .threeStars)
        #expect(level1?.bestMoveCount == 12)
        #expect(level1?.timesPlayed == 2)
    }

    @Test func historySortsByDateDescending() async {
        let store = makeStore()
        let now = Date()
        await store.record(CompletedGame(date: now.addingTimeInterval(-300),
                                         levelNumber: 1, moves: 20, rating: .twoStars, duration: 60))
        await store.record(CompletedGame(date: now,
                                         levelNumber: 1, moves: 12, rating: .threeStars, duration: 50))
        await store.record(CompletedGame(date: now.addingTimeInterval(-120),
                                         levelNumber: 2, moves: 16, rating: .twoStars, duration: 70))
        let history = await store.history(limit: 10)
        #expect(history.count == 3)
        #expect(history[0].moves == 12)
        #expect(history[1].levelNumber == 2)
        #expect(history[2].moves == 20)
    }

    @Test func inProgressSaveRoundTrip() async {
        let store = makeStore()
        let snapshot = InProgressSave(
            levelNumber: 7,
            tubes: [Tube(capacity: 4, balls: [Ball(color: .red), Ball(color: .blue)])],
            history: [],
            optimalMoveCount: 22,
            allowRunMoves: false
        )
        await store.saveInProgress(snapshot)
        let loaded = await store.loadInProgress()
        #expect(loaded?.levelNumber == 7)
        #expect(loaded?.optimalMoveCount == 22)
        await store.clearInProgress()
        let cleared = await store.loadInProgress()
        #expect(cleared == nil)
    }

    @Test func resetClearsEverything() async {
        let store = makeStore()
        await store.record(CompletedGame(levelNumber: 1, moves: 10, rating: .threeStars, duration: 50))
        await store.saveInProgress(InProgressSave(levelNumber: 1, tubes: [], history: [], optimalMoveCount: nil, allowRunMoves: false))
        await store.reset()
        let summary = await store.summary()
        let history = await store.history(limit: 10)
        let inProgress = await store.loadInProgress()
        #expect(summary.gamesPlayed == 0)
        #expect(history.isEmpty)
        #expect(inProgress == nil)
    }
}

@Suite("SwiftDataProgressStore")
struct SwiftDataProgressStoreTests {

    private func makeStore() throws -> SwiftDataProgressStore {
        try SwiftDataProgressStore(inMemory: true)
    }

    @Test func emptyStoreReturnsEmptySummary() async throws {
        let store = try makeStore()
        let summary = await store.summary()
        #expect(summary.gamesPlayed == 0)
        #expect(summary.levelsCompleted == 0)
        #expect(summary.totalStars == 0)
        #expect(summary.threeStarCount == 0)
    }

    @Test func recordsAndAggregatesGames() async throws {
        let store = try makeStore()
        await store.record(CompletedGame(levelNumber: 1, moves: 12, rating: .threeStars, duration: 60))
        await store.record(CompletedGame(levelNumber: 1, moves: 18, rating: .twoStars, duration: 80))
        await store.record(CompletedGame(levelNumber: 2, moves: 22, rating: .twoStars, duration: 75))

        let summary = await store.summary()
        #expect(summary.gamesPlayed == 3)
        #expect(summary.levelsCompleted == 2)
        #expect(summary.totalStars == 5)
        #expect(summary.threeStarCount == 1)

        let level1 = await store.progress(forLevel: 1)
        #expect(level1?.bestRating == .threeStars)
        #expect(level1?.bestMoveCount == 12)
        #expect(level1?.timesPlayed == 2)
    }

    @Test func historySortsByDateDescendingAndRespectsLimit() async throws {
        let store = try makeStore()
        for i in 0..<5 {
            await store.record(CompletedGame(
                date: Date().addingTimeInterval(-Double(i) * 60),
                levelNumber: i + 1,
                moves: 10 + i,
                rating: .twoStars,
                duration: 60
            ))
        }
        let limited = await store.history(limit: 3)
        #expect(limited.count == 3)
        #expect(limited[0].levelNumber == 1)
    }

    @Test func resetClearsAllRecords() async throws {
        let store = try makeStore()
        await store.record(CompletedGame(levelNumber: 1, moves: 10, rating: .threeStars, duration: 50))
        await store.reset()
        let summary = await store.summary()
        let history = await store.history(limit: 10)
        #expect(summary.gamesPlayed == 0)
        #expect(history.isEmpty)
    }
}
