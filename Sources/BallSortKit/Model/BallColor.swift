import Foundation

/// One of the colors a `Ball` can take.
///
/// Colors are purely aesthetic to the engine; the rules only care that two
/// balls compare equal. The 12 entries cover every difficulty `LevelConfig`
/// ships with — pick a subset matching `LevelConfig.colorCount` when seeding
/// a game.
public enum BallColor: String, CaseIterable, Sendable, Codable, Hashable {
    case red
    case orange
    case yellow
    case lime
    case green
    case teal
    case cyan
    case blue
    case indigo
    case purple
    case pink
    case brown
}

/// A single ball.
public struct Ball: Hashable, Sendable, Codable, Identifiable {
    public let id: UUID
    public let color: BallColor

    public init(id: UUID = UUID(), color: BallColor) {
        self.id = id
        self.color = color
    }
}
