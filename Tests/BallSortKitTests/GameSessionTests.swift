import Testing
import Foundation
@testable import BallSortKit

@Suite("GameSession")
struct GameSessionTests {

    /// Build a small two-color session with a controlled scramble for tests.
    /// Tubes:
    ///   0: [red, red] (top: red)
    ///   1: [blue, blue] (top: blue)
    ///   2: empty
    ///   3: empty
    private func makeSession() -> GameSession {
        let config = LevelConfig(
            number: 99,
            tubeCount: 4,
            capacity: 2,
            colorCount: 2,
            emptyTubes: 2,
            difficulty: .easy,
            seed: 1
        )
        let tubes = [
            Tube(capacity: 2, balls: [Ball(color: .red), Ball(color: .red)]),
            Tube(capacity: 2, balls: [Ball(color: .blue), Ball(color: .blue)]),
            Tube(capacity: 2),
            Tube(capacity: 2),
        ]
        return GameSession(config: config, tubes: tubes)
    }

    @Test func startingStateIsConsistent() {
        let session = makeSession()
        #expect(session.tubes.count == 4)
        #expect(session.moveCount == 0)
        // Two single-color full tubes + two empty tubes is sorted.
        #expect(session.isSorted)
        #expect(session.status.isComplete)
    }

    @Test func applyingALegalMoveUpdatesCounts() {
        // Use a mid-game scramble so the puzzle isn't already won.
        let config = LevelConfig(
            number: 99,
            tubeCount: 3,
            capacity: 2,
            colorCount: 2,
            emptyTubes: 1,
            difficulty: .easy,
            seed: 1
        )
        let tubes = [
            Tube(capacity: 2, balls: [Ball(color: .red), Ball(color: .blue)]),
            Tube(capacity: 2, balls: [Ball(color: .blue), Ball(color: .red)]),
            Tube(capacity: 2),
        ]
        let session = GameSession(config: config, tubes: tubes)
        let legal = session.legalMoves
        #expect(!legal.isEmpty)
        let move = legal.first!
        session.apply(move)
        #expect(session.moveCount == 1)
        #expect(session.canUndo)
        #expect(!session.canRedo)
    }

    @Test func undoRedoRestoresState() throws {
        let config = LevelConfig(
            number: 99, tubeCount: 3, capacity: 2,
            colorCount: 2, emptyTubes: 1, difficulty: .easy, seed: 1
        )
        let tubes = [
            Tube(capacity: 2, balls: [Ball(color: .red), Ball(color: .blue)]),
            Tube(capacity: 2, balls: [Ball(color: .blue), Ball(color: .red)]),
            Tube(capacity: 2),
        ]
        let session = GameSession(config: config, tubes: tubes)
        let snapshot = session.tubes
        let move = try #require(session.legalMoves.first)
        session.apply(move)
        session.undo()
        #expect(session.tubes == snapshot)
        #expect(session.canRedo)
        session.redo()
        #expect(session.tubes != snapshot)
    }

    @Test func applyClearsRedoStack() throws {
        let config = LevelConfig(
            number: 99, tubeCount: 3, capacity: 2,
            colorCount: 2, emptyTubes: 1, difficulty: .easy, seed: 1
        )
        let tubes = [
            Tube(capacity: 2, balls: [Ball(color: .red), Ball(color: .blue)]),
            Tube(capacity: 2, balls: [Ball(color: .blue), Ball(color: .red)]),
            Tube(capacity: 2),
        ]
        let session = GameSession(config: config, tubes: tubes)
        let m1 = try #require(session.legalMoves.first)
        session.apply(m1)
        session.undo()
        #expect(session.canRedo)
        let m2 = try #require(session.legalMoves.first)
        session.apply(m2)
        #expect(!session.canRedo)
    }

    @Test func restartReturnsToInitialState() throws {
        let config = LevelConfig(
            number: 99, tubeCount: 3, capacity: 2,
            colorCount: 2, emptyTubes: 1, difficulty: .easy, seed: 1
        )
        let tubes = [
            Tube(capacity: 2, balls: [Ball(color: .red), Ball(color: .blue)]),
            Tube(capacity: 2, balls: [Ball(color: .blue), Ball(color: .red)]),
            Tube(capacity: 2),
        ]
        let session = GameSession(config: config, tubes: tubes)
        let original = session.tubes
        for _ in 0..<2 {
            if let move = session.legalMoves.first {
                session.apply(move)
            }
        }
        session.restart()
        #expect(session.tubes == original)
        #expect(session.moveCount == 0)
        #expect(!session.canUndo)
        #expect(!session.canRedo)
    }

    @Test func isLegalRejectsBadMoves() {
        let session = makeSession()
        // Red top onto blue top is illegal.
        #expect(!session.isLegal(Move(from: 0, to: 1)))
        // Out-of-range is illegal.
        #expect(!session.isLegal(Move(from: 0, to: 9)))
        // Same-tube move is illegal.
        #expect(!session.isLegal(Move(from: 0, to: 0)))
    }
}

@Suite("Rating")
struct RatingTests {

    @Test func ratingMapping() {
        #expect(Rating(moves: 10, optimal: 10) == .threeStars)
        #expect(Rating(moves: 11, optimal: 10) == .threeStars)
        #expect(Rating(moves: 13, optimal: 10) == .twoStars)
        #expect(Rating(moves: 20, optimal: 10) == .oneStar)
        // nil optimal → default twoStars.
        #expect(Rating(moves: 10, optimal: nil) == .twoStars)
    }

    @Test func starsMatchTiers() {
        #expect(Rating.threeStars.stars == 3)
        #expect(Rating.twoStars.stars == 2)
        #expect(Rating.oneStar.stars == 1)
    }
}
