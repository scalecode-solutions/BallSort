import Foundation

/// Current state of a ball-sort game.
public enum GameStatus: Sendable, Hashable {
    /// At least one legal move remains and the board is not yet sorted.
    case active
    /// Every tube is empty or filled with a single color.
    case complete(moves: Int, rating: Rating)
    /// No legal moves remain but the board is not sorted.
    case stuck(moves: Int)

    public var isActive: Bool {
        if case .active = self { return true }
        return false
    }

    public var isComplete: Bool {
        if case .complete = self { return true }
        return false
    }

    public var isStuck: Bool {
        if case .stuck = self { return true }
        return false
    }

    public var rating: Rating? {
        if case .complete(_, let rating) = self { return rating }
        return nil
    }

    public var moves: Int? {
        switch self {
        case .active: nil
        case .complete(let moves, _): moves
        case .stuck(let moves): moves
        }
    }
}
