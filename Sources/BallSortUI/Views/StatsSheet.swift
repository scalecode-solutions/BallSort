import SwiftUI
import BallSortKit

/// Modal sheet showing aggregate stats and recent-game history from a
/// ``ProgressStore``. Reloads each time it's presented.
public struct StatsSheet: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.ballTheme) private var theme

    public let store: any ProgressStore

    @State private var summary: StatsSummary = .empty
    @State private var recent: [CompletedGame] = []
    @State private var progress: [LevelProgress] = []
    @State private var isLoading = true

    public init(store: any ProgressStore) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    summarySection
                    historySection
                    progressSection
                }
                .padding(20)
            }
            .background(theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Stats")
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
        .task { await load() }
    }

    // MARK: - Sections

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Summary")
            HStack(spacing: 10) {
                statCard(value: "\(summary.gamesPlayed)", label: "Games")
                statCard(value: "\(summary.levelsCompleted)", label: "Levels")
                statCard(value: "\(summary.totalStars)", label: "Stars")
                statCard(value: "\(summary.threeStarCount)", label: "3-Stars")
            }
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Recent Games")

            if isLoading && recent.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            } else if recent.isEmpty {
                ContentUnavailableView(
                    "No games yet",
                    systemImage: "tray",
                    description: Text("Finish a level to start tracking stats.")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 8) {
                    ForEach(recent) { game in
                        gameRow(game)
                    }
                }
            }
        }
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Best Per Level")
            if progress.isEmpty {
                Text("Complete a level to see your best result here.")
                    .font(.footnote)
                    .foregroundStyle(theme.bodyColor.opacity(0.7))
            } else {
                VStack(spacing: 8) {
                    ForEach(progress) { row in
                        progressRow(row)
                    }
                }
            }
        }
    }

    // MARK: - Cells

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .textCase(.uppercase)
            .tracking(0.8)
            .foregroundStyle(theme.bodyColor.opacity(0.9))
    }

    private func statCard(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.heavy))
                .foregroundStyle(theme.headlineColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .tracking(0.6)
                .foregroundStyle(theme.bodyColor.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(theme.bodyColor.opacity(0.15), lineWidth: 1)
                )
        )
    }

    private func gameRow(_ game: CompletedGame) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ratingBadge(for: game.rating)
            VStack(alignment: .leading, spacing: 3) {
                Text("Level \(game.levelNumber)")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.headlineColor)
                Text("\(game.moves) moves · \(game.rating.label)")
                    .font(.caption)
                    .foregroundStyle(theme.bodyColor.opacity(0.75))
            }
            Spacer()
            Text(game.date, format: .relative(presentation: .named))
                .font(.caption)
                .foregroundStyle(theme.bodyColor.opacity(0.55))
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        )
    }

    private func progressRow(_ row: LevelProgress) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Text("Lv \(row.levelNumber)")
                .font(.subheadline.weight(.semibold))
                .frame(minWidth: 44, alignment: .leading)
                .foregroundStyle(theme.headlineColor)
            HStack(spacing: 2) {
                ForEach(1...3, id: \.self) { star in
                    Image(systemName: star <= row.bestRating.stars ? "star.fill" : "star")
                        .font(.caption)
                        .foregroundStyle(star <= row.bestRating.stars
                                         ? theme.hintTint
                                         : theme.bodyColor.opacity(0.3))
                }
            }
            Spacer()
            Text("\(row.bestMoveCount) moves")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(theme.bodyColor.opacity(0.85))
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.ultraThinMaterial)
        )
    }

    private func ratingBadge(for rating: Rating) -> some View {
        let symbol: String = switch rating {
        case .threeStars: "star.fill"
        case .twoStars: "star.leadinghalf.filled"
        case .oneStar: "star"
        }
        let tint: Color = switch rating {
        case .threeStars: theme.hintTint
        case .twoStars: theme.headlineColor.opacity(0.8)
        case .oneStar: theme.bodyColor.opacity(0.55)
        }
        return Image(systemName: symbol)
            .font(.title2)
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
    }

    // MARK: - Helpers

    private func load() async {
        async let summaryFetch = store.summary()
        async let recentFetch = store.history(limit: 25)
        async let progressFetch = store.allProgress()
        self.summary = await summaryFetch
        self.recent = await recentFetch
        self.progress = await progressFetch
        self.isLoading = false
    }
}
