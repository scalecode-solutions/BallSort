import Foundation

/// A single ball-sort move: pop the top `count` balls off tube `from` and
/// drop them on tube `to`.
///
/// Tubes are referenced by index into the active `GameSession.tubes` array.
/// `count` defaults to 1 (the only legal value when run moves are disabled).
/// When the session has `allowRunMoves` enabled, the engine emits moves with
/// `count` up to `min(sourceRunLength, destinationFreeSlots)`.
public struct Move: Hashable, Sendable, Codable, CustomStringConvertible {

    public let from: Int
    public let to: Int
    /// Number of balls transferred. Always `>= 1`.
    public let count: Int

    public init(from: Int, to: Int, count: Int = 1) {
        precondition(count >= 1, "Move count must be at least 1")
        self.from = from
        self.to = to
        self.count = count
    }

    public var description: String {
        count == 1 ? "T\(from)→T\(to)" : "T\(from)→T\(to) ×\(count)"
    }

    // Codable with optional `count` so old persisted JSON (pre-run-moves)
    // decodes cleanly to single-ball moves.
    private enum CodingKeys: String, CodingKey { case from, to, count }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.from = try c.decode(Int.self, forKey: .from)
        self.to = try c.decode(Int.self, forKey: .to)
        self.count = try c.decodeIfPresent(Int.self, forKey: .count) ?? 1
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(from, forKey: .from)
        try c.encode(to, forKey: .to)
        // Only emit count when non-default to keep JSON tidy.
        if count != 1 { try c.encode(count, forKey: .count) }
    }
}
