import Testing
import Foundation
@testable import BallSortKit

@Suite("Run moves")
struct RunMoveTests {

    /// Two tubes:
    ///   0: [red, red, red] (top run of length 3, capacity 4)
    ///   1: empty (capacity 4)
    private func twoTubes(allowRunMoves: Bool) -> (LevelConfig, [Tube]) {
        // Note: `LevelConfig` enforces `tubeCount == colorCount + emptyTubes`,
        // so we declare 2 colors and use only one in the hand-built tubes.
        let config = LevelConfig(
            number: 99,
            tubeCount: 2,
            capacity: 4,
            colorCount: 2,
            emptyTubes: 0,
            difficulty: .easy,
            seed: 1,
            allowRunMoves: allowRunMoves
        )
        let tubes = [
            Tube(capacity: 4, balls: [
                Ball(color: .red), Ball(color: .red), Ball(color: .red),
            ]),
            Tube(capacity: 4),
        ]
        return (config, tubes)
    }

    @Test func singleBallModeMovesOneBall() {
        let (config, tubes) = twoTubes(allowRunMoves: false)
        let session = GameSession(config: config, tubes: tubes)
        let move = session.resolvedMove(from: 0, to: 1)
        #expect(move?.count == 1)
        session.apply(move!)
        #expect(session.tubes[0].balls.count == 2)
        #expect(session.tubes[1].balls.count == 1)
    }

    @Test func runMoveModeMovesEntireRun() {
        // 3 reds on tube 0; tube 1 is empty with capacity 4. Run move should
        // transfer all 3 in a single move.
        let (config, tubes) = twoTubes(allowRunMoves: true)
        let session = GameSession(config: config, tubes: tubes)
        let move = session.resolvedMove(from: 0, to: 1)
        // Note: source has 3/4 reds — this is *not* a full uniform tube, so
        // the no-op skip doesn't apply.
        #expect(move?.count == 3)
        session.apply(move!)
        #expect(session.tubes[0].isEmpty)
        #expect(session.tubes[1].balls.count == 3)
        #expect(session.tubes[1].balls.allSatisfy { $0.color == .red })
        #expect(session.moveCount == 1)
    }

    @Test func runMoveIsCappedByDestinationFreeSlots() {
        // Source has top run of 3 reds; destination already has 2 reds with
        // capacity 4, so only 2 fit.
        let config = LevelConfig(
            number: 99, tubeCount: 2, capacity: 4,
            colorCount: 2, emptyTubes: 0,
            difficulty: .easy, seed: 1, allowRunMoves: true
        )
        let tubes = [
            Tube(capacity: 4, balls: [
                Ball(color: .red), Ball(color: .red), Ball(color: .red),
            ]),
            Tube(capacity: 4, balls: [
                Ball(color: .red), Ball(color: .red),
            ]),
        ]
        let session = GameSession(config: config, tubes: tubes)
        let move = session.resolvedMove(from: 0, to: 1)
        #expect(move?.count == 2)
        session.apply(move!)
        #expect(session.tubes[0].balls.count == 1)
        #expect(session.tubes[1].balls.count == 4)
        #expect(session.tubes[1].isComplete)
    }

    @Test func undoRestoresStackExactlyAcrossRunMoves() throws {
        let (config, tubes) = twoTubes(allowRunMoves: true)
        let session = GameSession(config: config, tubes: tubes)
        let beforeIDs = session.tubes[0].balls.map(\.id)
        let move = try #require(session.resolvedMove(from: 0, to: 1))
        session.apply(move)
        session.undo()
        let afterIDs = session.tubes[0].balls.map(\.id)
        #expect(afterIDs == beforeIDs, "Ball IDs must be preserved in original order on undo")
        #expect(session.tubes[1].isEmpty)
    }

    @Test func allowRunMovesIsLockedAtInit() {
        // Config defaults override.
        let (configClassic, tubes) = twoTubes(allowRunMoves: false)
        let inheriting = GameSession(config: configClassic, tubes: tubes)
        #expect(inheriting.allowRunMoves == false)

        // Explicit override beats config default.
        let overridden = GameSession(
            config: configClassic,
            tubes: tubes,
            allowRunMoves: true
        )
        #expect(overridden.allowRunMoves == true)
    }

    @Test func inProgressSaveRoundTripsAllowRunMoves() throws {
        let (config, tubes) = twoTubes(allowRunMoves: true)
        let session = GameSession(config: config, tubes: tubes)
        let move = try #require(session.resolvedMove(from: 0, to: 1))
        session.apply(move)

        let save = InProgressSave(
            levelNumber: session.config.number,
            tubes: session.tubes,
            history: session.history,
            optimalMoveCount: nil,
            allowRunMoves: session.allowRunMoves
        )
        let data = try JSONEncoder().encode(save)
        let decoded = try JSONDecoder().decode(InProgressSave.self, from: data)
        #expect(decoded.allowRunMoves == true)
        #expect(decoded.history.count == 1)
        #expect(decoded.history[0].move.count == move.count)
    }

    @Test func solverHonorsAllowRunMoves() {
        // 4-capacity puzzle that requires several single-ball pours but
        // collapses to a much shorter run-move solution.
        let solver = Solver()
        let tubes = [
            Tube(capacity: 4, balls: [Ball(color: .blue), Ball(color: .red), Ball(color: .red), Ball(color: .red)]),
            Tube(capacity: 4, balls: [Ball(color: .red), Ball(color: .blue), Ball(color: .blue), Ball(color: .blue)]),
            Tube(capacity: 4),
            Tube(capacity: 4),
        ]
        let solo = solver.solve(tubes, allowRunMoves: false)
        let run = solver.solve(tubes, allowRunMoves: true)
        #expect(solo != nil)
        #expect(run != nil)
        // The run-move solution should be at most as long as the single-ball
        // solution. In this puzzle it's strictly shorter.
        #expect(run!.count <= solo!.count)
    }

    @Test func legalMovesEmitRunCountsWhenEnabled() {
        let (config, tubes) = twoTubes(allowRunMoves: true)
        let session = GameSession(config: config, tubes: tubes)
        let moves = session.legalMoves
        // From tube 0 (3 reds) to tube 1 (empty cap 4): one move with count 3.
        #expect(moves.contains { $0.from == 0 && $0.to == 1 && $0.count == 3 })
    }

    @Test func legalMovesAreSingleBallWhenDisabled() {
        let (config, tubes) = twoTubes(allowRunMoves: false)
        let session = GameSession(config: config, tubes: tubes)
        let moves = session.legalMoves
        #expect(moves.allSatisfy { $0.count == 1 })
    }

    @Test func fullUniformToEmptyIsStillSkipped() {
        // Even in run-move mode, pouring a complete uniform-full tube into
        // an empty tube is reversible churn and gets skipped.
        let config = LevelConfig(
            number: 99, tubeCount: 2, capacity: 4,
            colorCount: 1, emptyTubes: 1,
            difficulty: .easy, seed: 1, allowRunMoves: true
        )
        // Tube 0 holds a full uniform red stack; tube 1 is empty. The
        // engine should refuse to emit the pointless 0→1 transfer.
        let tubes = [
            Tube(capacity: 4, balls: Array(repeating: Ball(color: .red), count: 4)),
            Tube(capacity: 4),
        ]
        let session = GameSession(config: config, tubes: tubes)
        #expect(session.legalMoves.isEmpty)
    }
}
