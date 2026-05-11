import SwiftUI
import BallSortKit

/// Modal sheet exposing gameplay-rule toggles.
///
/// Flipping **Run moves** while a game is in progress (any moves made)
/// surfaces a confirmation alert — switching modes restarts the current
/// level under the new ruleset and clears the in-progress save. With no
/// moves yet, the toggle applies immediately.
///
/// The preference is persisted to `UserDefaults` under
/// `BallSort.preferredRunMoves` and re-applied to the next session the
/// app creates.
public struct SettingsSheet: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.ballTheme) private var theme

    @Bindable public var model: BallSortViewModel

    /// Mirrors `model.runMovesEnabled` for binding to the `Toggle`. We
    /// intercept changes here so we can run the confirmation flow before
    /// committing.
    @State private var pendingRunMoves: Bool
    @State private var isShowingConfirm = false
    @State private var attemptedRunMoves: Bool = false

    public init(model: BallSortViewModel) {
        self.model = model
        self._pendingRunMoves = State(initialValue: model.runMovesEnabled)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    rulesSection
                    levelInfoSection
                }
                .padding(20)
            }
            .background(theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Settings")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.pageBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(theme.headlineColor)
                }
            }
            #endif
        }
        .onChange(of: model.runMovesEnabled) { _, new in
            // Keep our local mirror in sync when the model reloads with a
            // different mode (e.g. after the user confirms a switch).
            pendingRunMoves = new
        }
        .alert(
            "Start a new game?",
            isPresented: $isShowingConfirm,
            actions: {
                Button("Cancel", role: .cancel) {
                    pendingRunMoves = model.runMovesEnabled
                }
                Button("Start New Game", role: .destructive) {
                    model.restart(allowRunMoves: attemptedRunMoves)
                    BallSortViewModel.savePreferredRunMoves(attemptedRunMoves)
                    dismiss()
                }
            },
            message: {
                Text("Switching to \(attemptedRunMoves ? "Run Moves" : "Classic") will restart the current level.")
            }
        )
    }

    private var rulesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Rules")
            settingRow(
                title: "Run moves",
                subtitle: "Move the entire same-colored top run in one tap instead of one ball at a time.",
                isOn: Binding(
                    get: { pendingRunMoves },
                    set: { handleToggle(to: $0) }
                )
            )
        }
    }

    private var levelInfoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("Current Game")
            Text("Level \(model.session.config.number) · \(model.session.config.difficulty.rawValue.capitalized)")
                .font(.callout)
                .foregroundStyle(theme.bodyColor.opacity(0.85))
            Text("Tubes: \(model.session.config.tubeCount)   Colors: \(model.session.config.colorCount)   Capacity: \(model.session.config.capacity)")
                .font(.footnote)
                .foregroundStyle(theme.bodyColor.opacity(0.65))
            Text("Mode: \(model.runMovesEnabled ? "Run Moves" : "Classic")")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(theme.bodyColor.opacity(0.85))
        }
    }

    // MARK: - Toggle behavior

    private func handleToggle(to newValue: Bool) {
        guard newValue != model.runMovesEnabled else {
            pendingRunMoves = newValue
            return
        }
        // No moves yet — apply immediately, no confirmation needed.
        if model.session.moveCount == 0 {
            model.restart(allowRunMoves: newValue)
            BallSortViewModel.savePreferredRunMoves(newValue)
            pendingRunMoves = newValue
            return
        }
        // A real game is in progress — ask before throwing away progress.
        attemptedRunMoves = newValue
        pendingRunMoves = newValue
        isShowingConfirm = true
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .textCase(.uppercase)
            .tracking(0.8)
            .foregroundStyle(theme.bodyColor.opacity(0.9))
    }

    private func settingRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.headlineColor)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(theme.bodyColor.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(theme.hintTint)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(theme.bodyColor.opacity(0.15), lineWidth: 1)
                )
        )
    }
}
