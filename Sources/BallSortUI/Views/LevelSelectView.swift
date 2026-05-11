import SwiftUI
import BallSortKit

/// Grid of levels with completion stars. Tap a tile to load that level into
/// the supplied view-model.
public struct LevelSelectView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.ballTheme) private var theme

    @Bindable public var model: BallSortViewModel
    @State private var progress: [Int: LevelProgress] = [:]

    public init(model: BallSortViewModel) {
        self.model = model
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(model.pack.levels) { level in
                        tile(for: level)
                    }
                }
                .padding(20)
            }
            .background(theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Levels")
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
        .task { await loadProgress() }
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 86, maximum: 120), spacing: 14)]
    }

    private func tile(for level: LevelConfig) -> some View {
        let progressRow = progress[level.number]
        let stars = progressRow?.bestRating.stars ?? 0
        let isCurrent = level.number == model.session.config.number

        return Button {
            model.load(level: level)
            dismiss()
        } label: {
            VStack(spacing: 6) {
                Text("\(level.number)")
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .foregroundStyle(theme.headlineColor)
                Text(level.difficulty.rawValue.capitalized)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(theme.bodyColor.opacity(0.8))
                HStack(spacing: 2) {
                    ForEach(1...3, id: \.self) { star in
                        Image(systemName: star <= stars ? "star.fill" : "star")
                            .font(.caption2)
                            .foregroundStyle(star <= stars
                                             ? theme.hintTint
                                             : theme.bodyColor.opacity(0.3))
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 84)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isCurrent ? theme.selectionTint : theme.bodyColor.opacity(0.15),
                                    lineWidth: isCurrent ? 2 : 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func loadProgress() async {
        let list = await model.progressStore.allProgress()
        self.progress = Dictionary(uniqueKeysWithValues: list.map { ($0.levelNumber, $0) })
    }
}
