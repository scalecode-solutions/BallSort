import SwiftUI
import BallSortKit

/// Animates a run of balls lifting out of `move.from`, arcing across the
/// rack, and dropping into `move.to`. Driven by a `TimelineView` so the arc
/// updates every display frame.
///
/// For run moves (`count > 1`), the balls are rendered stacked along the
/// trajectory — the topmost ball of the run leads, the rest trail directly
/// below at one diameter spacing.
struct FlyingBallOverlay: View {

    let inFlight: BallSortViewModel.InFlightMove
    let metrics: TubeRackMetrics
    let tubes: [Tube]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { context in
            let p = position(at: context.date)
            // Draw bottom-of-stack first so the leading (topmost) ball renders
            // on top. `inFlight.balls` is in pop order — index 0 was the
            // topmost ball of source.
            ZStack {
                ForEach(Array(inFlight.balls.enumerated().reversed()), id: \.offset) { offset, ball in
                    // Stack the run below the lead position. Each ball one
                    // diameter (with a hair of overlap) below the previous.
                    let dy = CGFloat(offset) * metrics.ballDiameter * 0.98
                    BallView(ball: ball, diameter: metrics.ballDiameter)
                        .shadow(color: .black.opacity(0.3), radius: 5, x: 0, y: 4)
                        .position(x: p.x, y: p.y + dy)
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// Position of the *leading* (topmost) ball at the given clock time,
    /// computed as a three-phase trajectory:
    ///   0.0 - 0.30  rise straight up out of source tube,
    ///   0.30 - 0.70 traverse along an arc over the rack,
    ///   0.70 - 1.00 drop straight down into destination tube.
    private func position(at now: Date) -> CGPoint {
        let elapsed = max(0, now.timeIntervalSince(inFlight.startedAt))
        let progress = min(1.0, elapsed / inFlight.duration)

        let from = sourceCenter
        let to = destinationCenter
        let liftFrom = metrics.liftPoint(for: inFlight.move.from)
        let liftTo = metrics.liftPoint(for: inFlight.move.to)
        // Lift slightly higher when carrying a stack so the trailing balls
        // clear the rim of both tubes.
        let stackHeight = CGFloat(max(0, inFlight.balls.count - 1)) * metrics.ballDiameter
        let apexY = min(liftFrom.y, liftTo.y) - metrics.ballDiameter * 0.4 - stackHeight

        if progress < 0.30 {
            let t = progress / 0.30
            return CGPoint(
                x: from.x + (liftFrom.x - from.x) * t,
                y: from.y + (liftFrom.y - from.y) * t
            )
        } else if progress < 0.70 {
            let t = (progress - 0.30) / 0.40
            let eased = easeInOutCubic(t)
            let mx = liftFrom.x + (liftTo.x - liftFrom.x) * eased
            let dipShape = sin(eased * .pi)
            let my = (liftFrom.y * (1 - eased) + liftTo.y * eased)
                - (min(liftFrom.y, liftTo.y) - apexY) * dipShape
            return CGPoint(x: mx, y: my)
        } else {
            let t = (progress - 0.70) / 0.30
            return CGPoint(
                x: liftTo.x + (to.x - liftTo.x) * t,
                y: liftTo.y + (to.y - liftTo.y) * t
            )
        }
    }

    private var sourceCenter: CGPoint {
        // The whole run has conceptually been lifted off; center on the
        // position the leading ball will land back into.
        let count = max(1, tubes[inFlight.move.from].balls.count + 1)
        return metrics.topBallCenter(for: inFlight.move.from, ballsInTube: count)
    }

    private var destinationCenter: CGPoint {
        // The leading ball lands at (current dst depth + run.count) from
        // the bottom. We aim the leader at that slot so trailing balls below
        // fill the slots beneath it on landing.
        let landingDepth = tubes[inFlight.move.to].balls.count + inFlight.balls.count
        return metrics.topBallCenter(for: inFlight.move.to, ballsInTube: landingDepth)
    }

    private func easeInOutCubic(_ t: Double) -> Double {
        t < 0.5
            ? 4 * t * t * t
            : 1 - pow(-2 * t + 2, 3) / 2
    }
}
