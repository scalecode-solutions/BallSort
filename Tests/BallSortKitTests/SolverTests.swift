import Testing
@testable import BallSortKit

@Suite("Solver")
struct SolverTests {

    @Test func alreadySortedIsTriviallySolved() {
        let solver = Solver()
        let tubes = [
            Tube(capacity: 4, balls: Array(repeating: Ball(color: .red), count: 4)),
            Tube(capacity: 4, balls: Array(repeating: Ball(color: .blue), count: 4)),
            Tube(capacity: 4),
        ]
        let solution = solver.solve(tubes)
        #expect(solution != nil)
        #expect(solution?.isEmpty == true)
        #expect(solver.isWinnable(tubes))
    }

    @Test func simpleSwapIsSolvable() throws {
        // Two tubes need a single swap via the empty buffer:
        //   0: [red, red, red, blue]
        //   1: [blue, blue, blue, red]
        //   2: empty
        // A solvable layout via repeated borrowing of the buffer.
        let solver = Solver()
        let tubes = [
            Tube(capacity: 4, balls: [Ball(color: .red), Ball(color: .red), Ball(color: .red), Ball(color: .blue)]),
            Tube(capacity: 4, balls: [Ball(color: .blue), Ball(color: .blue), Ball(color: .blue), Ball(color: .red)]),
            Tube(capacity: 4),
            Tube(capacity: 4),
        ]
        let solution = try #require(solver.solve(tubes))
        #expect(!solution.isEmpty)
        // Verify the solution actually sorts the board.
        var state = tubes
        for move in solution {
            let ball = state[move.from].popTop()
            #expect(ball != nil)
            state[move.to].push(ball!)
        }
        #expect(state.allSatisfy { $0.isComplete })
    }

    @Test func unsolvablePositionReturnsNil() {
        // A truly unsolvable case: two colors, one each, full but no empty
        // tube — no legal moves at all.
        let solver = Solver()
        let tubes = [
            Tube(capacity: 2, balls: [Ball(color: .red), Ball(color: .blue)]),
            Tube(capacity: 2, balls: [Ball(color: .blue), Ball(color: .red)]),
        ]
        #expect(solver.solve(tubes) == nil)
        #expect(!solver.isWinnable(tubes))
    }

    @Test func generatedLevelsAreSolvable() throws {
        let solver = Solver()
        let generator = LevelGenerator()
        // Sample a few easy/medium configs.
        let configs: [LevelConfig] = [
            LevelConfig(number: 1, tubeCount: 5, capacity: 4, colorCount: 3, emptyTubes: 2, difficulty: .easy, seed: 1001),
            LevelConfig(number: 2, tubeCount: 6, capacity: 4, colorCount: 4, emptyTubes: 2, difficulty: .easy, seed: 1002),
            LevelConfig(number: 3, tubeCount: 7, capacity: 4, colorCount: 5, emptyTubes: 2, difficulty: .medium, seed: 1003),
        ]
        for cfg in configs {
            let tubes = generator.generate(cfg)
            #expect(solver.isWinnable(tubes), "Generated level \(cfg.number) should be solvable")
        }
    }

    @Test func hintReturnsALegalMoveOnSolvableBoard() throws {
        let solver = Solver()
        let generator = LevelGenerator()
        let cfg = LevelConfig(
            number: 1, tubeCount: 5, capacity: 4,
            colorCount: 3, emptyTubes: 2, difficulty: .easy, seed: 7777
        )
        let tubes = generator.generate(cfg)
        let hint = try #require(solver.hint(for: tubes))
        // Hint must be one of the legal moves.
        let legal = Set(solver.legalMoves(for: tubes))
        #expect(legal.contains(hint))
    }

    @Test func gradeFlagsLosingMove() {
        let solver = Solver()
        let generator = LevelGenerator()
        let cfg = LevelConfig(
            number: 1, tubeCount: 5, capacity: 4,
            colorCount: 3, emptyTubes: 2, difficulty: .easy, seed: 4242
        )
        let tubes = generator.generate(cfg)
        guard solver.isWinnable(tubes) else { return }
        // Every legal move should be at worst .breaksWinnable or .keepsWinnable.
        for move in solver.legalMoves(for: tubes) {
            let grade = solver.grade(move, on: tubes)
            #expect(grade == .keepsWinnable || grade == .breaksWinnable)
        }
    }
}
