import SwiftUI
import BallSortKit

/// Status line above (or below) the tube rack: level number + move count, with
/// an optional best/optimal annotation when the solver knew an optimum.
struct BoardStatusStrip: View {

    @Bindable var model: BallSortViewModel
    @Environment(\.ballTheme) private var theme

    var body: some View {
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
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }
}
