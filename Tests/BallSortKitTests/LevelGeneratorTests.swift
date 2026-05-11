import Testing
@testable import BallSortKit

@Suite("LevelGenerator")
struct LevelGeneratorTests {

    @Test func generatedLevelMatchesConfig() {
        let cfg = LevelConfig(
            number: 1, tubeCount: 6, capacity: 4,
            colorCount: 4, emptyTubes: 2, difficulty: .easy, seed: 1
        )
        let tubes = LevelGenerator().generate(cfg)
        #expect(tubes.count == cfg.tubeCount)
        // Every tube has the right capacity.
        for tube in tubes {
            #expect(tube.capacity == cfg.capacity)
        }
        // Total ball count = colorCount * capacity (the goal-state inventory).
        let totalBalls = tubes.reduce(0) { $0 + $1.balls.count }
        #expect(totalBalls == cfg.colorCount * cfg.capacity)
        // Number of distinct colors used must not exceed config.
        var colors: Set<BallColor> = []
        for tube in tubes {
            for ball in tube.balls {
                colors.insert(ball.color)
            }
        }
        #expect(colors.count <= cfg.colorCount)
    }

    @Test func generationIsDeterministicWithSameSeed() {
        let cfg = LevelConfig(
            number: 1, tubeCount: 7, capacity: 4,
            colorCount: 5, emptyTubes: 2, difficulty: .medium, seed: 42
        )
        let a = LevelGenerator().generate(cfg)
        let b = LevelGenerator().generate(cfg)
        let aColors = a.map { $0.balls.map(\.color) }
        let bColors = b.map { $0.balls.map(\.color) }
        #expect(aColors == bColors)
    }

    @Test func generationIsSolvableAcrossDifficulties() {
        let solver = Solver()
        let levels: [LevelConfig] = [
            LevelConfig(number: 1, tubeCount: 5, capacity: 4, colorCount: 3,
                        emptyTubes: 2, difficulty: .easy, seed: 100),
            LevelConfig(number: 2, tubeCount: 6, capacity: 4, colorCount: 4,
                        emptyTubes: 2, difficulty: .easy, seed: 101),
            LevelConfig(number: 3, tubeCount: 7, capacity: 4, colorCount: 5,
                        emptyTubes: 2, difficulty: .medium, seed: 102),
            LevelConfig(number: 4, tubeCount: 8, capacity: 4, colorCount: 6,
                        emptyTubes: 2, difficulty: .medium, seed: 103),
        ]
        for cfg in levels {
            let tubes = LevelGenerator().generate(cfg)
            #expect(solver.isWinnable(tubes), "Level seed=\(cfg.seed) was not solvable")
        }
    }

    @Test func bundledPackLoadsLevels() {
        let pack = LevelPack.bundled
        #expect(!pack.levels.isEmpty)
        #expect(pack.level(number: 1) != nil)
    }

    @Test func easyBundledLevelsAreSolvable() {
        let solver = Solver()
        let generator = LevelGenerator()
        for cfg in LevelPack.bundled.levels.prefix(6) {
            let tubes = generator.generate(cfg)
            #expect(solver.isWinnable(tubes), "Bundled level \(cfg.number) (easy) should be solvable")
        }
    }
}
