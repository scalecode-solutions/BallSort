import SwiftUI
import BallSortKit

/// Color/style palette for the ball-sort UI. Themes are value types so they
/// drop straight into a SwiftUI Environment without isolation concerns.
public struct Theme: Sendable {

    /// Behind everything on the game screen.
    public var pageBackground: Color
    /// Subtle tint mixed into the tube glass body.
    public var tubeGlassTint: Color
    /// Highlight color along the tube rim.
    public var tubeRim: Color
    /// Shadow color cast under the tube rack.
    public var tubeShadow: Color
    /// Ring drawn around the user's selected tube.
    public var selectionTint: Color
    /// Marker shown on a tube whose top can legally move to the selected one.
    public var legalMoveTint: Color
    /// Marker drawn under a hint glow.
    public var hintTint: Color
    /// Color of completed-tube "checked" indicator.
    public var completedTint: Color
    /// Per-color ball fill.
    public var ballColors: [BallColor: Color]
    /// Text color used by the score card / rating headline.
    public var headlineColor: Color
    /// Secondary text (blurbs, counts).
    public var bodyColor: Color

    public init(
        pageBackground: Color,
        tubeGlassTint: Color,
        tubeRim: Color,
        tubeShadow: Color,
        selectionTint: Color,
        legalMoveTint: Color,
        hintTint: Color,
        completedTint: Color,
        ballColors: [BallColor: Color],
        headlineColor: Color,
        bodyColor: Color
    ) {
        self.pageBackground = pageBackground
        self.tubeGlassTint = tubeGlassTint
        self.tubeRim = tubeRim
        self.tubeShadow = tubeShadow
        self.selectionTint = selectionTint
        self.legalMoveTint = legalMoveTint
        self.hintTint = hintTint
        self.completedTint = completedTint
        self.ballColors = ballColors
        self.headlineColor = headlineColor
        self.bodyColor = bodyColor
    }

    public func color(for ball: BallColor) -> Color {
        ballColors[ball] ?? .gray
    }
}

extension Theme {

    /// Dark navy background, saturated R/Y/G/B with a few accent hues.
    /// Mirrors the look of the modern ball-sort apps.
    public static let neon = Theme(
        pageBackground: Color(red: 0.06, green: 0.09, blue: 0.18),
        tubeGlassTint: Color.white.opacity(0.06),
        tubeRim: Color(red: 0.85, green: 0.92, blue: 1.0).opacity(0.55),
        tubeShadow: Color.black.opacity(0.55),
        selectionTint: Color(red: 1.00, green: 0.95, blue: 0.45),
        legalMoveTint: Color(red: 0.55, green: 1.00, blue: 0.70).opacity(0.65),
        hintTint: Color(red: 1.00, green: 0.86, blue: 0.36),
        completedTint: Color(red: 0.45, green: 1.00, blue: 0.55),
        ballColors: [
            .red:    Color(red: 0.97, green: 0.27, blue: 0.32),
            .orange: Color(red: 1.00, green: 0.58, blue: 0.20),
            .yellow: Color(red: 1.00, green: 0.86, blue: 0.20),
            .lime:   Color(red: 0.72, green: 0.93, blue: 0.30),
            .green:  Color(red: 0.28, green: 0.78, blue: 0.40),
            .teal:   Color(red: 0.22, green: 0.78, blue: 0.74),
            .cyan:   Color(red: 0.30, green: 0.82, blue: 0.96),
            .blue:   Color(red: 0.22, green: 0.45, blue: 0.95),
            .indigo: Color(red: 0.38, green: 0.32, blue: 0.85),
            .purple: Color(red: 0.66, green: 0.30, blue: 0.86),
            .pink:   Color(red: 0.95, green: 0.45, blue: 0.74),
            .brown:  Color(red: 0.55, green: 0.36, blue: 0.24),
        ],
        headlineColor: Color(red: 0.99, green: 0.99, blue: 0.99),
        bodyColor: Color(red: 0.82, green: 0.86, blue: 0.95)
    )

    /// Light, neutral palette suited to OS-light-mode hosts.
    public static let classic = Theme(
        pageBackground: Color(red: 0.96, green: 0.96, blue: 0.94),
        tubeGlassTint: Color.white.opacity(0.55),
        tubeRim: Color(red: 0.35, green: 0.38, blue: 0.42).opacity(0.55),
        tubeShadow: Color.black.opacity(0.18),
        selectionTint: Color(red: 0.18, green: 0.36, blue: 0.78),
        legalMoveTint: Color(red: 0.20, green: 0.68, blue: 0.40).opacity(0.7),
        hintTint: Color(red: 0.95, green: 0.65, blue: 0.20),
        completedTint: Color(red: 0.18, green: 0.62, blue: 0.32),
        ballColors: [
            .red:    Color(red: 0.85, green: 0.20, blue: 0.22),
            .orange: Color(red: 0.94, green: 0.50, blue: 0.12),
            .yellow: Color(red: 0.96, green: 0.78, blue: 0.18),
            .lime:   Color(red: 0.62, green: 0.82, blue: 0.20),
            .green:  Color(red: 0.22, green: 0.62, blue: 0.32),
            .teal:   Color(red: 0.16, green: 0.62, blue: 0.58),
            .cyan:   Color(red: 0.22, green: 0.66, blue: 0.86),
            .blue:   Color(red: 0.18, green: 0.40, blue: 0.78),
            .indigo: Color(red: 0.28, green: 0.24, blue: 0.62),
            .purple: Color(red: 0.50, green: 0.20, blue: 0.66),
            .pink:   Color(red: 0.86, green: 0.36, blue: 0.62),
            .brown:  Color(red: 0.46, green: 0.30, blue: 0.20),
        ],
        headlineColor: Color(red: 0.12, green: 0.12, blue: 0.14),
        bodyColor: Color(red: 0.30, green: 0.30, blue: 0.34)
    )

    /// Cool grey "lab bench" theme — chrome rim, slate background.
    public static let lab = Theme(
        pageBackground: Color(red: 0.16, green: 0.18, blue: 0.21),
        tubeGlassTint: Color(red: 0.66, green: 0.74, blue: 0.82).opacity(0.10),
        tubeRim: Color(red: 0.78, green: 0.85, blue: 0.92).opacity(0.75),
        tubeShadow: Color.black.opacity(0.6),
        selectionTint: Color(red: 0.60, green: 0.88, blue: 1.00),
        legalMoveTint: Color(red: 0.62, green: 1.00, blue: 0.86).opacity(0.6),
        hintTint: Color(red: 0.96, green: 0.78, blue: 0.30),
        completedTint: Color(red: 0.50, green: 0.96, blue: 0.78),
        ballColors: [
            .red:    Color(red: 0.86, green: 0.32, blue: 0.34),
            .orange: Color(red: 0.94, green: 0.60, blue: 0.22),
            .yellow: Color(red: 0.94, green: 0.86, blue: 0.30),
            .lime:   Color(red: 0.62, green: 0.84, blue: 0.36),
            .green:  Color(red: 0.32, green: 0.74, blue: 0.42),
            .teal:   Color(red: 0.24, green: 0.74, blue: 0.72),
            .cyan:   Color(red: 0.36, green: 0.80, blue: 0.94),
            .blue:   Color(red: 0.32, green: 0.52, blue: 0.96),
            .indigo: Color(red: 0.46, green: 0.40, blue: 0.86),
            .purple: Color(red: 0.66, green: 0.36, blue: 0.86),
            .pink:   Color(red: 0.94, green: 0.50, blue: 0.74),
            .brown:  Color(red: 0.62, green: 0.46, blue: 0.32),
        ],
        headlineColor: Color(red: 0.92, green: 0.94, blue: 0.97),
        bodyColor: Color(red: 0.74, green: 0.78, blue: 0.84)
    )
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue: Theme = .neon
}

extension EnvironmentValues {
    public var ballTheme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension View {
    public func ballTheme(_ theme: Theme) -> some View {
        environment(\.ballTheme, theme)
    }
}
