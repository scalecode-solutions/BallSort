import Foundation

/// A bundled set of curated `LevelConfig`s shipped with the package.
///
/// The default pack lives in `Levels/Resources/BundledLevels.json` and is
/// loaded lazily from `Bundle.module`. If the JSON is missing or fails to
/// decode, the pack falls back to a procedurally-generated ladder so the app
/// always has *something* to play.
public struct LevelPack: Sendable, Codable {

    public let levels: [LevelConfig]

    public init(levels: [LevelConfig]) {
        self.levels = levels
    }

    /// All bundled levels, sorted by their `number` field.
    public static let bundled: LevelPack = LevelPack.loadBundled() ?? LevelPack.fallback()

    public func level(number: Int) -> LevelConfig? {
        levels.first { $0.number == number }
    }

    // MARK: - Loading

    private static func loadBundled() -> LevelPack? {
        guard let url = Bundle.module.url(forResource: "BundledLevels", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        let decoder = JSONDecoder()
        guard let pack = try? decoder.decode(LevelPack.self, from: data) else {
            return nil
        }
        return LevelPack(levels: pack.levels.sorted { $0.number < $1.number })
    }

    /// Procedural fallback ladder. 30 levels of escalating difficulty derived
    /// from a fixed seed so the pack is stable across runs.
    static func fallback() -> LevelPack {
        var configs: [LevelConfig] = []
        var seed: UInt64 = 0xBA11_5081_0001_0000
        for n in 1...30 {
            let (colorCount, difficulty): (Int, LevelConfig.Difficulty) = switch n {
            case 1...6:   (3 + (n - 1) / 3, .easy)
            case 7...14:  (4 + (n - 7) / 3, .medium)
            case 15...22: (6 + (n - 15) / 3, .hard)
            default:      (min(10, 8 + (n - 23) / 3), .expert)
            }
            let cfg = LevelConfig(
                number: n,
                tubeCount: colorCount + 2,
                capacity: 4,
                colorCount: colorCount,
                emptyTubes: 2,
                difficulty: difficulty,
                seed: seed
            )
            configs.append(cfg)
            seed &+= 0x9E37_79B9_7F4A_7C15
        }
        return LevelPack(levels: configs)
    }
}
