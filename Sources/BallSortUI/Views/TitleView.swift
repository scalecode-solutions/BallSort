import SwiftUI
import BallSortKit

/// Title screen — the default entry point for the app flow. Lets the player
/// pick a ruleset (**Classic** vs **Run moves**) before starting a game, and
/// offers Continue / Levels / Stats shortcuts.
///
/// `TitleView` is wrapped by ``BallSortRootView`` inside a `NavigationStack`
/// for the standard flow. You can also embed it standalone if you supply
/// your own navigation.
public struct TitleView: View {

    @Environment(\.ballTheme) private var theme

    /// Player's chosen ruleset for the *next* game they start. Persists across
    /// launches via `UserDefaults` (`BallSort.preferredRunMoves`).
    @Binding public var preferredRunMoves: Bool

    /// Most recent in-progress save, if any, so we can offer "Continue".
    public let resumeSave: InProgressSave?

    /// Active LevelPack (used to display the starting-level number).
    public let pack: LevelPack

    /// Total number of completed games — drives the "level X waiting"
    /// subtitle. `nil` while loading.
    public let lifetimeCompletions: Int?

    /// Tapping **Play** starts a new game with `preferredRunMoves` and the
    /// next-unplayed level (caller decides — `nextLevelNumber` is passed in
    /// so the title view stays presentation-only).
    public let nextLevelNumber: Int

    public let onPlay: () -> Void
    public let onContinue: () -> Void
    public let onLevels: () -> Void
    public let onStats: () -> Void

    public init(
        preferredRunMoves: Binding<Bool>,
        resumeSave: InProgressSave?,
        pack: LevelPack,
        lifetimeCompletions: Int?,
        nextLevelNumber: Int,
        onPlay: @escaping () -> Void,
        onContinue: @escaping () -> Void,
        onLevels: @escaping () -> Void,
        onStats: @escaping () -> Void
    ) {
        self._preferredRunMoves = preferredRunMoves
        self.resumeSave = resumeSave
        self.pack = pack
        self.lifetimeCompletions = lifetimeCompletions
        self.nextLevelNumber = nextLevelNumber
        self.onPlay = onPlay
        self.onContinue = onContinue
        self.onLevels = onLevels
        self.onStats = onStats
    }

    public var body: some View {
        ZStack {
            theme.pageBackground.ignoresSafeArea()
            backgroundDecor

            VStack(spacing: 0) {
                Spacer(minLength: 24)
                titleBlock
                Spacer(minLength: 36)
                modePicker
                    .padding(.horizontal, 24)
                Spacer(minLength: 28)
                primaryActions
                    .padding(.horizontal, 24)
                Spacer(minLength: 12)
                footerActions
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
            }
        }
    }

    // MARK: - Title

    private var titleBlock: some View {
        VStack(spacing: 8) {
            Text("Ball Sort")
                .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                .foregroundStyle(theme.headlineColor)
                .multilineTextAlignment(.center)
            if let count = lifetimeCompletions, count > 0 {
                Text("\(count) level\(count == 1 ? "" : "s") solved")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(theme.bodyColor.opacity(0.75))
            } else {
                Text("Pour the colors. Sort them all.")
                    .font(.callout)
                    .foregroundStyle(theme.bodyColor.opacity(0.75))
            }
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Mode picker

    private var modePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Mode")
                .font(.subheadline.weight(.semibold))
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(theme.bodyColor.opacity(0.85))

            HStack(spacing: 12) {
                modeCard(
                    title: "Classic",
                    subtitle: "One ball per move",
                    systemImage: "circle.fill",
                    isSelected: !preferredRunMoves
                ) { preferredRunMoves = false }

                modeCard(
                    title: "Run Moves",
                    subtitle: "Pour the whole run",
                    systemImage: "drop.fill",
                    isSelected: preferredRunMoves
                ) { preferredRunMoves = true }
            }
        }
    }

    private func modeCard(
        title: String,
        subtitle: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(isSelected
                                     ? theme.selectionTint
                                     : theme.bodyColor.opacity(0.55))
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(theme.headlineColor)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(theme.bodyColor.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(isSelected
                                    ? theme.selectionTint
                                    : theme.bodyColor.opacity(0.15),
                                    lineWidth: isSelected ? 2 : 1)
                    )
                    .shadow(color: isSelected ? theme.selectionTint.opacity(0.25) : .clear,
                            radius: 10, x: 0, y: 4)
            )
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: isSelected)
    }

    // MARK: - Primary actions

    private var primaryActions: some View {
        VStack(spacing: 12) {
            if let save = resumeSave {
                Button(action: onContinue) {
                    HStack {
                        Image(systemName: "play.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Continue").font(.headline.weight(.bold))
                            Text("Level \(save.levelNumber) · \(save.allowRunMoves ? "Run moves" : "Classic")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(theme.headlineColor)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(theme.bodyColor.opacity(0.2), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            Button(action: onPlay) {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                    Text(resumeSave == nil ? "Play" : "New Game")
                        .font(.title3.weight(.heavy))
                }
                .frame(maxWidth: .infinity, minHeight: 60)
                .foregroundStyle(theme.pageBackground)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.headlineColor)
                        .shadow(color: theme.headlineColor.opacity(0.35),
                                radius: 12, x: 0, y: 6)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Footer

    private var footerActions: some View {
        HStack(spacing: 12) {
            footerButton(systemImage: "square.grid.2x2.fill",
                         label: "Levels",
                         action: onLevels)
            footerButton(systemImage: "chart.bar.fill",
                         label: "Stats",
                         action: onStats)
        }
    }

    private func footerButton(
        systemImage: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
                Text(label)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(theme.bodyColor.opacity(0.85))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.bodyColor.opacity(0.15), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Decor

    private var backgroundDecor: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                Circle()
                    .fill(theme.hintTint.opacity(0.10))
                    .frame(width: w * 0.7, height: w * 0.7)
                    .blur(radius: 60)
                    .offset(x: -w * 0.3, y: -h * 0.25)
                Circle()
                    .fill(theme.selectionTint.opacity(0.08))
                    .frame(width: w * 0.6, height: w * 0.6)
                    .blur(radius: 60)
                    .offset(x: w * 0.3, y: h * 0.25)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
