import Foundation

/// A vertical tube holding up to `capacity` stacked balls.
///
/// The *top* of the tube is the **last** element of `balls` — that's the
/// movable end. The bottom of the tube is the first element.
public struct Tube: Hashable, Sendable, Codable, Identifiable {

    public let id: UUID
    public let capacity: Int
    public private(set) var balls: [Ball]

    public init(id: UUID = UUID(), capacity: Int, balls: [Ball] = []) {
        precondition(capacity > 0, "Tube capacity must be positive")
        precondition(balls.count <= capacity, "Tube can't start over capacity")
        self.id = id
        self.capacity = capacity
        self.balls = balls
    }

    /// Top ball (the one that would be picked up), or `nil` if empty.
    public var top: Ball? { balls.last }

    /// Color of the top ball, or `nil` if empty.
    public var topColor: BallColor? { balls.last?.color }

    public var isEmpty: Bool { balls.isEmpty }
    public var isFull: Bool { balls.count >= capacity }

    /// Slots remaining above the current stack.
    public var freeSlots: Int { capacity - balls.count }

    /// True when the tube is either empty or completely filled with one color.
    public var isComplete: Bool {
        if isEmpty { return true }
        guard balls.count == capacity else { return false }
        let first = balls[0].color
        return balls.allSatisfy { $0.color == first }
    }

    /// Whether `ball` could legally be placed on top right now.
    public func canAccept(_ ball: Ball) -> Bool {
        guard !isFull else { return false }
        if let top = topColor {
            return top == ball.color
        }
        return true
    }

    /// Whether the top ball of `other` could be placed on top of `self`.
    public func canAcceptTop(of other: Tube) -> Bool {
        guard let ball = other.top else { return false }
        return canAccept(ball)
    }

    /// Pop the top ball off. Returns the removed ball, or `nil` if empty.
    @discardableResult
    public mutating func popTop() -> Ball? {
        balls.popLast()
    }

    /// Push `ball` onto the top. Caller is responsible for legality.
    public mutating func push(_ ball: Ball) {
        precondition(!isFull, "Tube overflow")
        balls.append(ball)
    }

    /// Length of the same-colored run ending at the top (1 for a single ball).
    public var topRunLength: Int {
        guard let top = topColor else { return 0 }
        var n = 0
        for ball in balls.reversed() {
            if ball.color == top { n += 1 } else { break }
        }
        return n
    }
}
