import Foundation

/// Star rating awarded when the player completes a level, computed from how
/// many moves they used vs. the optimal solution.
public enum Rating: Sendable, Hashable, Codable, CaseIterable {

    /// 3 stars — player matched (or improved on) the optimal-move count.
    case threeStars
    /// 2 stars — modestly more moves than optimal.
    case twoStars
    /// 1 star — completed, but considerably more moves than optimal.
    case oneStar

    /// Map a (moves, optimal) pair to a star tier.
    ///
    /// `optimal` is the move count of a perfect solution as discovered by the
    /// solver. When the optimal isn't known (e.g. the solver hit its node
    /// budget), pass `nil` and the rating falls back to a flat 2 stars so the
    /// player gets *some* signal of completion.
    public init(moves: Int, optimal: Int?) {
        guard let optimal, optimal > 0 else {
            self = .twoStars
            return
        }
        let ratio = Double(moves) / Double(optimal)
        switch ratio {
        case ...1.10: self = .threeStars
        case ...1.50: self = .twoStars
        default:      self = .oneStar
        }
    }

    /// Star count for this rating (1, 2, or 3).
    public var stars: Int {
        switch self {
        case .threeStars: 3
        case .twoStars: 2
        case .oneStar: 1
        }
    }

    /// Short headline for the score card.
    public var label: String {
        switch self {
        case .threeStars: "Perfect!"
        case .twoStars: "Nicely done"
        case .oneStar: "Cleared"
        }
    }

    /// One-line flavor for the tier.
    public var blurb: String {
        switch self {
        case .threeStars: "Every move counted."
        case .twoStars: "Solid work — a few moves to spare."
        case .oneStar: "You got it — try fewer moves next time."
        }
    }
}
