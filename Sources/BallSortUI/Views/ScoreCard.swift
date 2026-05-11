import SwiftUI
import BallSortKit

/// End-of-level summary with star rating, stats, and "next level" / "replay"
/// actions.
public struct ScoreCard: View {

    @Environment(\.ballTheme) private var theme

    public let rating: Rating
    public let moves: Int
    public let optimal: Int?
    public let levelNumber: Int
    public let onReplay: () -> Void
    public let onNextLevel: () -> Void

    public init(
        rating: Rating,
        moves: Int,
        optimal: Int?,
        levelNumber: Int,
        onReplay: @escaping () -> Void,
        onNextLevel: @escaping () -> Void
    ) {
        self.rating = rating
        self.moves = moves
        self.optimal = optimal
        self.levelNumber = levelNumber
        self.onReplay = onReplay
        self.onNextLevel = onNextLevel
    }

    public var body: some View {
        VStack(spacing: 18) {
            Text("LEVEL \(levelNumber)")
                .font(.caption.weight(.heavy))
                .tracking(2)
                .foregroundStyle(theme.bodyColor.opacity(0.85))

            Text(rating.label.uppercased())
                .font(.system(size: 40, weight: .black, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(theme.headlineColor)
                .shadow(color: .black.opacity(0.45), radius: 6, x: 0, y: 3)

            starRow

            Text(rating.blurb)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(theme.bodyColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            HStack(spacing: 28) {
                statBlock(value: "\(moves)", label: "moves")
                Divider().frame(height: 36).overlay(theme.bodyColor.opacity(0.4))
                statBlock(value: optimal.map(String.init) ?? "—", label: "par")
            }
            .padding(.vertical, 8)

            HStack(spacing: 12) {
                Button(action: onReplay) {
                    Label("Replay", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(theme.bodyColor)

                Button(action: onNextLevel) {
                    Label("Next", systemImage: "arrow.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.headlineColor.opacity(0.85))
                .foregroundStyle(theme.pageBackground)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(theme.bodyColor.opacity(0.25), lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.5), radius: 22, x: 0, y: 14)
    }

    private var starRow: some View {
        HStack(spacing: 10) {
            ForEach(1...3, id: \.self) { index in
                Image(systemName: index <= rating.stars ? "star.fill" : "star")
                    .font(.system(size: 28))
                    .foregroundStyle(index <= rating.stars
                                     ? theme.hintTint
                                     : theme.bodyColor.opacity(0.35))
                    .scaleEffect(index <= rating.stars ? 1.10 : 1.0)
                    .shadow(color: index <= rating.stars
                                 ? theme.hintTint.opacity(0.6)
                                 : .clear,
                            radius: 6)
            }
        }
    }

    private func statBlock(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.headlineColor)
                .monospacedDigit()
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(theme.bodyColor.opacity(0.85))
                .textCase(.uppercase)
                .tracking(0.8)
        }
    }
}
