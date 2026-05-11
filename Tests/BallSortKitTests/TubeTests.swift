import Testing
@testable import BallSortKit

@Suite("Tube invariants")
struct TubeTests {

    @Test func emptyTubeBehavior() {
        let tube = Tube(capacity: 4)
        #expect(tube.isEmpty)
        #expect(!tube.isFull)
        #expect(tube.top == nil)
        #expect(tube.topColor == nil)
        #expect(tube.freeSlots == 4)
        #expect(tube.isComplete) // empty tubes count as complete
        #expect(tube.topRunLength == 0)
    }

    @Test func fullSingleColorTubeIsComplete() {
        let balls = (0..<4).map { _ in Ball(color: .red) }
        let tube = Tube(capacity: 4, balls: balls)
        #expect(tube.isFull)
        #expect(tube.isComplete)
        #expect(tube.topRunLength == 4)
    }

    @Test func mixedTubeIsNotComplete() {
        let balls = [Ball(color: .red), Ball(color: .blue), Ball(color: .red), Ball(color: .blue)]
        let tube = Tube(capacity: 4, balls: balls)
        #expect(tube.isFull)
        #expect(!tube.isComplete)
        #expect(tube.topRunLength == 1)
    }

    @Test func canAcceptRules() {
        let empty = Tube(capacity: 4)
        let red = Ball(color: .red)
        let blue = Ball(color: .blue)
        #expect(empty.canAccept(red))

        var redTopped = Tube(capacity: 4, balls: [Ball(color: .red), Ball(color: .red)])
        #expect(redTopped.canAccept(red))
        #expect(!redTopped.canAccept(blue))

        // Full tube rejects everything.
        for _ in 0..<2 { redTopped.push(Ball(color: .red)) }
        #expect(redTopped.isFull)
        #expect(!redTopped.canAccept(red))
    }

    @Test func pushPopRoundTrip() {
        var tube = Tube(capacity: 4)
        let red = Ball(color: .red)
        let yellow = Ball(color: .yellow)
        tube.push(red)
        tube.push(yellow)
        #expect(tube.top?.color == .yellow)
        let popped = tube.popTop()
        #expect(popped?.color == .yellow)
        #expect(tube.top?.color == .red)
    }

    @Test func topRunLengthCountsContiguousColors() {
        let balls = [Ball(color: .blue), Ball(color: .red), Ball(color: .red), Ball(color: .red)]
        let tube = Tube(capacity: 4, balls: balls)
        #expect(tube.topRunLength == 3)
    }
}
