import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public struct Panel: Equatable, Sendable {
    public let frame: CGRect
    public let widthMM: CGFloat

    public init(frame: CGRect, widthMM: CGFloat) {
        self.frame = frame
        self.widthMM = widthMM
    }
}

/// Two contiguous rows in Core Graphics coordinates, with Y increasing downward.
public struct Layout: Sendable {
    public let upper: [Panel]
    public let lower: [Panel]
    public let seamY: CGFloat
    public let adjustmentLimitMM: CGFloat

    private let upperEdgesMM: [CGFloat]
    private let lowerEdgesMM: [CGFloat]
    private var upperGuidesMM: [CGFloat]
    private var lowerGuidesMM: [CGFloat]

    /// A positive offset moves the lower row's physical center to the right.
    /// Each positive adjustment moves its matching upper guide to the right.
    public init?(
        _ panels: [Panel], lowerOffsetMM: CGFloat = 0,
        adjustmentsMM: [CGFloat] = [0, 0, 0, 0, 0]
    ) {
        guard lowerOffsetMM.isFinite, panels.allSatisfy({ panel in
            let frame = panel.frame
            return frame.origin.x.isFinite && frame.origin.y.isFinite &&
                frame.size.width > 0 && frame.size.height > 0 &&
                frame.maxX.isFinite && frame.maxY.isFinite &&
                frame.maxX > frame.minX && frame.maxY > frame.minY &&
                panel.widthMM.isFinite && panel.widthMM > 0
        }), let top = panels.min(by: { $0.frame.minY < $1.frame.minY }) else { return nil }

        let sorted = panels.sorted { $0.frame.minX < $1.frame.minX }
        let upper = sorted.filter { $0.frame.minY == top.frame.minY }
        let lower = sorted.filter { $0.frame.minY != top.frame.minY }
        guard lower.first?.frame.minY == top.frame.maxY,
              let upperEdges = Self.edgesMM(for: upper, center: 0),
              let lowerEdges = Self.edgesMM(for: lower, center: lowerOffsetMM)
        else { return nil }

        let left = max(upperEdges[0], lowerEdges[0])
        let right = min(upperEdges[upper.count], lowerEdges[lower.count])
        let overlap = max(0, right - left)
        // The middle guide avoids the center bezel. Even opposing adjustments
        // of 6% each leave a gap between the closest pair, spaced 16% apart.
        let fractions: [CGFloat] = [0.10, 0.30, 0.46, 0.70, 0.90]
        let limit = min(80, 0.06 * overlap)
        guard adjustmentsMM.count == fractions.count,
              adjustmentsMM.allSatisfy({ $0.isFinite && abs($0) <= limit }) else { return nil }

        self.upper = upper
        self.lower = lower
        seamY = top.frame.maxY
        upperEdgesMM = upperEdges
        lowerEdgesMM = lowerEdges
        adjustmentLimitMM = limit
        lowerGuidesMM = overlap > 0 ? fractions.map { left + $0 * overlap } : []
        upperGuidesMM = zip(lowerGuidesMM, adjustmentsMM).map(+)
    }

    private static func edgesMM(for row: [Panel], center: CGFloat) -> [CGFloat]? {
        guard let first = row.first else { return nil }
        let width = row.reduce(CGFloat.zero) { $0 + $1.widthMM }
        var edge = center - width / 2
        var edges = [edge]
        var nextX = first.frame.minX
        for panel in row {
            let nextEdge = edge + panel.widthMM
            guard panel.frame.minX == nextX, panel.frame.minY == first.frame.minY,
                  panel.frame.height == first.frame.height,
                  nextEdge.isFinite, nextEdge > edge else { return nil }
            edges.append(nextEdge)
            edge = nextEdge
            nextX = panel.frame.maxX
        }
        return edges
    }

    var guidePairs: [Guide] {
        zip(upperGuidesMM, lowerGuidesMM).map { Guide(upper: $0, lower: $1) }
    }

    public var guideCount: Int { upperGuidesMM.count }

    mutating func setGuides(_ pairs: [Guide]) -> Bool {
        guard Alignment.counts.contains(pairs.count),
              pairs.allSatisfy({ logicalX($0.upper, inUpper: true) != nil &&
                                 logicalX($0.lower, inUpper: false) != nil }),
              zip(pairs, pairs.dropFirst()).allSatisfy({ $0.upper < $1.upper && $0.lower < $1.lower })
        else { return false }
        upperGuidesMM = pairs.map(\.upper)
        lowerGuidesMM = pairs.map(\.lower)
        return true
    }

    /// Logical X coordinates for a pair of matching calibration marks.
    public func guide(at index: Int) -> (upperX: CGFloat, lowerX: CGFloat)? {
        guard lowerGuidesMM.indices.contains(index),
              let upperX = logicalX(upperGuidesMM[index], inUpper: true),
              let lowerX = logicalX(lowerGuidesMM[index], inUpper: false) else { return nil }
        return (upperX, lowerX)
    }

    /// Each panel owns its left edge only.
    public func mappedX(_ x: CGFloat, fromUpper: Bool) -> CGFloat? {
        let (source, sourceEdges) = fromUpper ? (upper, upperEdgesMM) : (lower, lowerEdgesMM)
        guard let i = source.firstIndex(where: { x >= $0.frame.minX && x < $0.frame.maxX })
        else { return nil }

        let fraction = (x - source[i].frame.minX) / source[i].frame.width
        // Rounding just inside a right edge must not move the pointer off the panel.
        let mm = min(sourceEdges[i] + fraction * source[i].widthMM, sourceEdges[i + 1].nextDown)
        let adjusted = calibratedMM(mm, fromUpper: fromUpper)
        let left = fromUpper ? lowerEdgesMM[0] : upperEdgesMM[0]
        // A fractional guide transform can round the inclusive edge just outside.
        // Match the exact inverse coordinate so nearby overhangs still return nil.
        if adjusted < left, upperGuidesMM != lowerGuidesMM,
           x == logicalX(calibratedMM(left, fromUpper: !fromUpper), inUpper: fromUpper) {
            return fromUpper ? lower[0].frame.minX : upper[0].frame.minX
        }
        return logicalX(adjusted, inUpper: !fromUpper)
    }

    private func calibratedMM(_ mm: CGFloat, fromUpper: Bool) -> CGFloat {
        guard upperGuidesMM != lowerGuidesMM else { return mm }
        // Swapping the same guide pairs gives the inverse mapping.
        let source = fromUpper ? upperGuidesMM : lowerGuidesMM
        let target = fromUpper ? lowerGuidesMM : upperGuidesMM
        if mm < source[0] { return mm + (target[0] - source[0]) }
        for i in 1..<source.count where mm < source[i] {
            let t = (mm - source[i - 1]) / (source[i] - source[i - 1])
            return target[i - 1] + t * (target[i] - target[i - 1])
        }
        let last = source.count - 1
        return mm + (target[last] - source[last])
    }

    private func logicalX(_ mm: CGFloat, inUpper: Bool) -> CGFloat? {
        let (target, targetEdges) = inUpper ? (upper, upperEdgesMM) : (lower, lowerEdgesMM)
        guard let j = target.indices.first(where: { mm >= targetEdges[$0] && mm < targetEdges[$0 + 1] })
        else { return nil }

        let frame = target[j].frame
        let position = (mm - targetEdges[j]) / target[j].widthMM
        return min(frame.minX + position * frame.width, frame.maxX.nextDown)
    }
}
