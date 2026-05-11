import SwiftUI
import BallSortKit

/// Status block above the tube rack. Two rows:
///
/// - **Row 1** — level number + difficulty (left), live move count + par
///   (right). The "par" appears only when the solver computed an optimum.
/// - **Row 2** — inline stats HUD chips: best-on-this-level star row,
///   best-move-count badge, and a chart-icon button that opens the full
///   Stats sheet.
///
/// `onShowStats` is invoked when the chart button is tapped (the host owns
/// the sheet presentation so this view stays presentation-only).
struct BoardStatusStrip: View {

    @Bindable var model: BallSortViewModel
    @Environment(\.ballTheme) private var theme

    var onShowStats: () -> Void = {}

    /// Best result on the currently displayed level. Loaded asynchronously
    /// and refreshed when the level number changes or the session is
    /// completed (we re-load on completion so the new best appears
    /// immediately in the win celebration).
    @State private var bestForLevel: LevelProgress?

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Level \(model.session.config.number)")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(theme.headlineColor)
                    Text(model.session.config.difficulty.rawValue.capitalized)
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .tracking(0.6)
                        .foregroundStyle(theme.bodyColor.opacity(0.8))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(model.session.moveCount) moves")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(theme.headlineColor)
                    if let optimal = model.session.optimalMoveCount {
                        Text("Par \(optimal)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.bodyColor.opacity(0.75))
                            .monospacedDigit()
                    }
                }
            }

            statsHud
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .task(id: model.session.config.number) { await loadBest() }
        .onChange(of: model.session.status.isComplete) { _, complete in
            if complete { Task { await loadBest() } }
        }
    }

    // MARK: - Stats HUD chips

    private var statsHud: some View {
        HStack(spacing: 8) {
            starsChip
            if let best = bestForLevel {
                bestChip(moves: best.bestMoveCount)
            }
            Spacer(minLength: 0)
            statsButton
        }
    }

    private var starsChip: some View {
        let stars = bestForLevel?.bestRating.stars ?? 0
        return HStack(spacing: 2) {
            ForEach(1...3, id: \.self) { i in
                Image(systemName: i <= stars ? "star.fill" : "star")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(i <= stars
                                     ? theme.hintTint
                                     : theme.bodyColor.opacity(0.35))
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(chipBackground)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stars) of 3 stars earned on this level")
    }

    private func bestChip(moves: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "trophy.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(theme.hintTint)
            Text("Best \(moves)")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(theme.headlineColor)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(chipBackground)
        .accessibilityLabel("Best on this level: \(moves) moves")
    }

    private var statsButton: some View {
        Button(action: onShowStats) {
            Image(systemName: "chart.bar.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.headlineColor)
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(chipBackground)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Show stats")
    }

    private var chipBackground: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(theme.bodyColor.opacity(0.15), lineWidth: 1)
            )
    }

    // MARK: - Loading

    private func loadBest() async {
        let level = model.session.config.number
        let result = await model.progressStore.progress(forLevel: level)
        await MainActor.run { self.bestForLevel = result }
    }
}
