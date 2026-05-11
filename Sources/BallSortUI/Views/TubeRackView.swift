import SwiftUI
import BallSortKit

/// Lays out tubes in a responsive grid. Up to 6 per row on phone-portrait, more
/// on wider devices.
public struct TubeRackView: View {

    @Bindable public var model: BallSortViewModel
    @Environment(\.ballTheme) private var theme

    public init(model: BallSortViewModel) {
        self.model = model
    }

    public var body: some View {
        GeometryReader { proxy in
            let metrics = TubeRackMetrics(
                tubeCount: model.session.tubes.count,
                capacity: model.session.config.capacity,
                containerSize: proxy.size
            )
            ZStack(alignment: .topLeading) {
                rackLayout(metrics: metrics)
                if let inFlight = model.inFlightMove {
                    FlyingBallOverlay(inFlight: inFlight, metrics: metrics, tubes: model.session.tubes)
                        .transition(.opacity)
                }
                if model.isShowingCelebration {
                    CelebrationOverlay(
                        progress: model.celebrationProgress,
                        seed: model.celebrationSeed
                    )
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: model.isShowingCelebration) { _, showing in
                guard showing else { return }
                withAnimation(.easeOut(duration: 1.6)) {
                    model.celebrationProgress = 1
                }
            }
        }
    }

    @ViewBuilder
    private func rackLayout(metrics: TubeRackMetrics) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(model.session.tubes.enumerated()), id: \.element.id) { index, tube in
                let frame = metrics.frame(for: index)
                let hiddenTop: Int = {
                    guard let inFlight = model.inFlightMove,
                          inFlight.move.from == index else { return 0 }
                    return inFlight.move.count
                }()
                TubeView(
                    tube: tube,
                    ballDiameter: metrics.ballDiameter,
                    isSelected: model.selectedTubeIndex == index,
                    isLegalDestination: model.legalDestinations.contains(index),
                    isHintSource: model.isHintSource(index),
                    isHintDestination: model.isHintDestination(index),
                    hiddenTopCount: hiddenTop
                )
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
                .onTapGesture {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.74)) {
                        model.tap(tubeIndex: index)
                    }
                }
                .accessibilityLabel(Text("Tube \(index + 1) with \(tube.balls.count) of \(tube.capacity) balls"))
                .accessibilityAddTraits(.isButton)
            }
        }
    }
}

/// Geometry for the tube rack: tube width, ball diameter, per-tube frames.
struct TubeRackMetrics: Equatable {
    let containerSize: CGSize
    let tubeCount: Int
    let capacity: Int
    let columns: Int
    let rows: Int
    let tubeWidth: CGFloat
    let tubeHeight: CGFloat
    let ballDiameter: CGFloat
    let hSpacing: CGFloat
    let vSpacing: CGFloat
    let originX: CGFloat
    let originY: CGFloat

    init(tubeCount: Int, capacity: Int, containerSize: CGSize) {
        self.containerSize = containerSize
        self.tubeCount = tubeCount
        self.capacity = capacity

        // Pick a column count that keeps each tube reasonably wide on phone.
        let cols: Int
        switch tubeCount {
        case ...5: cols = tubeCount
        case 6, 7, 8: cols = min(tubeCount, 4)
        case 9, 10: cols = 5
        default: cols = 6
        }
        let rows = Int(ceil(Double(tubeCount) / Double(cols)))
        self.columns = cols
        self.rows = rows

        // Sizing pass.
        // Each "tube slot" reserves: tube body + small frame margin for badges.
        // hSpacing scales with width; we apportion width across cols.
        let hMargin: CGFloat = 12
        let vMargin: CGFloat = 18
        let usableW = max(40, containerSize.width - hMargin * 2)
        let usableH = max(80, containerSize.height - vMargin * 2)

        // Provisional ball diameter from width.
        let widthPerSlot = usableW / CGFloat(cols)
        let ballDiamW = widthPerSlot * 0.62
        // Provisional ball diameter from height.
        let perRowH = usableH / CGFloat(rows)
        let ballDiamH = (perRowH - 32) / (CGFloat(capacity) + 0.4)

        let ballDiam = max(14, min(ballDiamW, ballDiamH, 60))
        let tubeW = ballDiam * 1.18
        let tubeH = CGFloat(capacity) * ballDiam + ballDiam * 0.42

        // Recompute spacings using the chosen ball diameter.
        let totalTubeW = CGFloat(cols) * (tubeW + ballDiam * 0.18)
        let totalTubeH = CGFloat(rows) * (tubeH + ballDiam * 0.30)
        let extraW = max(0, usableW - totalTubeW)
        let extraH = max(0, usableH - totalTubeH)
        let hSp = extraW / CGFloat(max(1, cols + 1))
        let vSp = extraH / CGFloat(max(1, rows + 1))

        self.ballDiameter = ballDiam
        self.tubeWidth = tubeW + ballDiam * 0.18
        self.tubeHeight = tubeH + ballDiam * 0.30
        self.hSpacing = hSp
        self.vSpacing = vSp
        self.originX = hMargin + hSp
        self.originY = vMargin + vSp
    }

    func gridPosition(for index: Int) -> (row: Int, col: Int) {
        let row = index / columns
        let col = index % columns
        return (row, col)
    }

    func frame(for index: Int) -> CGRect {
        let (row, col) = gridPosition(for: index)
        // Distribute partial-row tubes evenly (center them).
        let isLastRow = row == rows - 1
        let tubesInRow = isLastRow ? (tubeCount - row * columns) : columns
        // Compute origin for this specific row taking last-row centering into account.
        let rowWidth = CGFloat(tubesInRow) * (tubeWidth + hSpacing) + hSpacing
        let rowOriginX = (containerSize.width - rowWidth) / 2 + hSpacing
        let colInRow = col
        let x = rowOriginX + CGFloat(colInRow) * (tubeWidth + hSpacing)
        let y = originY + CGFloat(row) * (tubeHeight + vSpacing)
        return CGRect(x: x, y: y, width: tubeWidth, height: tubeHeight)
    }

    /// Approximate point where the *top ball* sits for a given tube — used to
    /// position the flying-ball overlay's start and end.
    func topBallCenter(for index: Int, ballsInTube: Int) -> CGPoint {
        let f = frame(for: index)
        let interiorBottom = f.maxY - ballDiameter * 0.30
        let topBallY = interiorBottom - (CGFloat(ballsInTube) - 0.5) * ballDiameter
        return CGPoint(x: f.midX, y: topBallY)
    }

    /// Apex of the arc — point above the tube top where the ball lifts to.
    func liftPoint(for index: Int) -> CGPoint {
        let f = frame(for: index)
        return CGPoint(x: f.midX, y: f.minY - ballDiameter * 0.40)
    }
}

/// Transparent radial-burst overlay using the Celebration Metal shader.
private struct CelebrationOverlay: View {
    let progress: Double
    let seed: Double

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(Color.white.opacity(0.001))
                .colorEffect(
                    ShaderLibrary.bundle(.module).celebration(
                        .float2(proxy.size.width, proxy.size.height),
                        .float(Float(progress)),
                        .float(Float(seed))
                    )
                )
                .blendMode(.screen)
                .compositingGroup()
        }
    }
}
