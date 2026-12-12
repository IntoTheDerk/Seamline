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

    private let upperEdgesMM: [CGFloat]
    private let lowerEdgesMM: [CGFloat]

    /// A positive offset moves the lower row's physical center to the right.
    public init?(_ panels: [Panel], lowerOffsetMM: CGFloat = 0) {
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

        self.upper = upper
        self.lower = lower
        seamY = top.frame.maxY
        upperEdgesMM = upperEdges
        lowerEdgesMM = lowerEdges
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

    /// Preserve physical X across the seam. Each panel owns its left edge only.
    public func mappedX(_ x: CGFloat, fromUpper: Bool) -> CGFloat? {
        let (source, sourceEdges) = fromUpper ? (upper, upperEdgesMM) : (lower, lowerEdgesMM)
        let (target, targetEdges) = fromUpper ? (lower, lowerEdgesMM) : (upper, upperEdgesMM)
        guard let i = source.firstIndex(where: { x >= $0.frame.minX && x < $0.frame.maxX })
        else { return nil }

        let fraction = (x - source[i].frame.minX) / source[i].frame.width
        // Rounding just inside a right edge must not move the pointer off the panel.
        let mm = min(sourceEdges[i] + fraction * source[i].widthMM, sourceEdges[i + 1].nextDown)
        guard let j = target.indices.first(where: { mm >= targetEdges[$0] && mm < targetEdges[$0 + 1] })
        else { return nil }

        let frame = target[j].frame
        let position = (mm - targetEdges[j]) / target[j].widthMM
        return min(frame.minX + position * frame.width, frame.maxX.nextDown)
    }
}
