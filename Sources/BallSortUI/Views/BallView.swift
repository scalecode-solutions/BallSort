import SwiftUI
import BallSortKit

/// A single glossy ball rendered with the ball-gloss Metal shader.
public struct BallView: View {

    @Environment(\.ballTheme) private var theme

    public let ball: Ball
    public let diameter: CGFloat

    public init(ball: Ball, diameter: CGFloat) {
        self.ball = ball
        self.diameter = diameter
    }

    public var body: some View {
        Circle()
            .fill(theme.color(for: ball.color))
            .frame(width: diameter, height: diameter)
            .colorEffect(
                ShaderLibrary.bundle(.module)
                    .ballGloss(.float2(diameter, diameter))
            )
            .accessibilityElement()
            .accessibilityLabel(Text(ball.color.rawValue.capitalized + " ball"))
    }
}
