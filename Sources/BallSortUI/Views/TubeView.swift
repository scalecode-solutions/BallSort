import SwiftUI
import BallSortKit

/// Visual + tap target for a single tube. Renders the glass body, the stacked
/// balls inside (bottom-to-top), and decorative state overlays for selection,
/// hint source, hint destination, and completion.
public struct TubeView: View {

    @Environment(\.ballTheme) private var theme

    public let tube: Tube
    public let ballDiameter: CGFloat
    /// True when this is the tube the player has lifted from (the top ball
    /// renders raised slightly so the selection reads).
    public let isSelected: Bool
    /// True when a legal move from the selected tube can land here.
    public let isLegalDestination: Bool
    /// True when this tube is the source of the current hint.
    public let isHintSource: Bool
    /// True when this tube is the destination of the current hint.
    public let isHintDestination: Bool
    /// How many balls at the top of the stack to hide. Used while a run
    /// lifted from this tube is mid-flight; the overlay owns those renders.
    public let hiddenTopCount: Int

    public init(
        tube: Tube,
        ballDiameter: CGFloat,
        isSelected: Bool = false,
        isLegalDestination: Bool = false,
        isHintSource: Bool = false,
        isHintDestination: Bool = false,
        hiddenTopCount: Int = 0
    ) {
        self.tube = tube
        self.ballDiameter = ballDiameter
        self.isSelected = isSelected
        self.isLegalDestination = isLegalDestination
        self.isHintSource = isHintSource
        self.isHintDestination = isHintDestination
        self.hiddenTopCount = hiddenTopCount
    }

    private var tubeWidth: CGFloat { ballDiameter * 1.18 }
    private var tubeHeight: CGFloat {
        CGFloat(tube.capacity) * ballDiameter + ballDiameter * 0.42
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            glassBody

            // The balls, bottom-up.
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ForEach(Array(tube.balls.enumerated().reversed()), id: \.element.id) { idx, ball in
                    let isTop = idx == tube.balls.count - 1
                    let lifted = isSelected && isTop
                    // Hide the top `hiddenTopCount` balls (indices from the top down).
                    let depthFromTop = (tube.balls.count - 1) - idx
                    let hidden = depthFromTop < hiddenTopCount
                    BallView(ball: ball, diameter: ballDiameter)
                        .opacity(hidden ? 0 : 1)
                        .offset(y: lifted ? -ballDiameter * 0.55 : 0)
                        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: lifted)
                        .transition(
                            .asymmetric(
                                insertion: .scale(scale: 0.4).combined(with: .opacity),
                                removal: .scale(scale: 0.4).combined(with: .opacity)
                            )
                        )
                }
            }
            .padding(.horizontal, (tubeWidth - ballDiameter) / 2)
            .padding(.bottom, ballDiameter * 0.18)
            .frame(width: tubeWidth, height: tubeHeight, alignment: .bottom)
            .clipShape(RoundedRectangle(cornerRadius: tubeWidth * 0.46, style: .continuous))

            // Selection ring sits above the balls so it visually wraps them.
            if isSelected {
                RoundedRectangle(cornerRadius: tubeWidth * 0.46, style: .continuous)
                    .stroke(theme.selectionTint, lineWidth: max(2, ballDiameter * 0.07))
                    .frame(width: tubeWidth + ballDiameter * 0.14,
                           height: tubeHeight + ballDiameter * 0.14)
                    .shadow(color: theme.selectionTint.opacity(0.5),
                            radius: ballDiameter * 0.20)
                    .offset(y: -ballDiameter * 0.07)
                    .allowsHitTesting(false)
            }

            // Legal-destination marker — small pill above the rim.
            if isLegalDestination {
                Capsule()
                    .fill(theme.legalMoveTint)
                    .frame(width: ballDiameter * 0.5,
                           height: ballDiameter * 0.18)
                    .offset(y: -tubeHeight - ballDiameter * 0.18)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
            }

            // Hint destination — pulsing ring on the rim.
            if isHintDestination {
                HintTubePulse(width: tubeWidth, height: tubeHeight, color: theme.hintTint)
                    .allowsHitTesting(false)
            }

            // Completed checkmark badge on the rim.
            if tube.isComplete, !tube.isEmpty {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: ballDiameter * 0.42, weight: .bold))
                    .foregroundStyle(theme.completedTint)
                    .background(
                        Circle()
                            .fill(theme.pageBackground.opacity(0.85))
                            .frame(width: ballDiameter * 0.52, height: ballDiameter * 0.52)
                    )
                    .offset(y: -tubeHeight + ballDiameter * 0.18)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .frame(width: tubeWidth + ballDiameter * 0.18,
               height: tubeHeight + ballDiameter * 0.30,
               alignment: .bottom)
        .contentShape(Rectangle())
    }

    private var glassBody: some View {
        let cornerR = tubeWidth * 0.46
        let shape = RoundedRectangle(cornerRadius: cornerR, style: .continuous)
        return ZStack {
            // Procedural glass tint with shader.
            shape
                .fill(theme.tubeGlassTint)
                .colorEffect(
                    ShaderLibrary.bundle(.module)
                        .glassTube(.float2(tubeWidth, tubeHeight))
                )
            // Crisp rim outline.
            shape
                .stroke(
                    LinearGradient(
                        colors: [
                            theme.tubeRim.opacity(0.95),
                            theme.tubeRim.opacity(0.45),
                            theme.tubeRim.opacity(0.20),
                            theme.tubeRim.opacity(0.65),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: max(1.5, ballDiameter * 0.04)
                )
            // Inner inset shadow at the bottom to imply a base.
            shape
                .stroke(Color.black.opacity(0.35), lineWidth: 4)
                .blur(radius: 4)
                .mask(
                    shape
                        .padding(.top, tubeHeight * 0.55)
                )
        }
        .frame(width: tubeWidth, height: tubeHeight)
        .shadow(color: theme.tubeShadow, radius: 12, x: 0, y: 8)
    }
}

/// Subtle pulsing ring drawn around a tube that is the hint destination.
private struct HintTubePulse: View {
    let width: CGFloat
    let height: CGFloat
    let color: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let phase = (t.truncatingRemainder(dividingBy: 1.4)) / 1.4
            let scale = 1.02 + 0.06 * phase
            let opacity = (1.0 - phase) * 0.85
            RoundedRectangle(cornerRadius: width * 0.46, style: .continuous)
                .stroke(color, lineWidth: max(2, width * 0.05))
                .frame(width: width * scale, height: height * scale)
                .opacity(opacity)
        }
    }
}
