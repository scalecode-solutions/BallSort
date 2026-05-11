import Foundation

/// Persistence backend for level progress, completed games, and in-progress
/// saves.
public protocol ProgressStore: Sendable {

    /// Record a completed game. Updates `LevelProgress` if the new result
    /// beats the previous best.
    func record(_ game: CompletedGame) async

    /// Stored progress for `levelNumber`, if any.
    func progress(forLevel levelNumber: Int) async -> LevelProgress?

    /// All stored level progress, sorted by level number ascending.
    func allProgress() async -> [LevelProgress]

    /// Aggregate stats summary.
    func summary() async -> StatsSummary

    /// Recent completed games, most recent first, capped at `limit`.
    func history(limit: Int) async -> [CompletedGame]

    /// Save the current in-progress game so it can be resumed later.
    func saveInProgress(_ snapshot: InProgressSave) async

    /// Load the most recent in-progress save, if any.
    func loadInProgress() async -> InProgressSave?

    /// Clear the in-progress save (typically called on completion).
    func clearInProgress() async

    /// Wipe all stored progress, history, and in-progress saves.
    func reset() async
}
