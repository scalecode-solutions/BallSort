import SwiftUI

/// Discrete haptic events the game emits. Mapped to `SensoryFeedback` so views
/// can subscribe via `.sensoryFeedback(_:trigger:)`.
public enum BallHaptic: Hashable, Sendable {
    case tubeSelected
    case ballMoved
    case illegalTap
    case undo
    case tubeCompleted
    case win
}

extension SensoryFeedback {
    public static func from(_ haptic: BallHaptic) -> SensoryFeedback {
        switch haptic {
        case .tubeSelected: .selection
        case .ballMoved: .impact(weight: .medium)
        case .illegalTap: .error
        case .undo: .impact(weight: .light)
        case .tubeCompleted: .impact(weight: .heavy)
        case .win: .success
        }
    }
}
