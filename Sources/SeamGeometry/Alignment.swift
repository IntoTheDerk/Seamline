import Foundation
import CoreGraphics

/// All-zero values use the reported panel widths and centered rows.
public struct Alignment: Codable, Equatable, Sendable {
    public var offset: CGFloat
    public var adjustments: [CGFloat]

    public init(offset: CGFloat = 0, adjustments: [CGFloat] = [0, 0, 0, 0, 0]) {
        self.offset = offset
        self.adjustments = adjustments
    }

    public func applying(to base: Layout) -> Layout? {
        guard offset.isFinite, abs(offset) <= base.offsetLimit else { return nil }
        return Layout(base.upper + base.lower, lowerOffsetMM: offset, adjustmentsMM: adjustments)
    }

    /// Keep point corrections unless a smaller overlap makes them invalid.
    public mutating func moveRow(to value: CGFloat, in base: Layout) {
        guard value.isFinite else { return }
        offset = min(base.offsetLimit, max(-base.offsetLimit, value))
        if let moved = Layout(base.upper + base.lower, lowerOffsetMM: offset) {
            let limit = moved.adjustmentLimitMM
            adjustments = adjustments.map { min(limit, max(-limit, $0)) }
        }
    }
}

extension Layout {
    public var upperWidth: CGFloat { upper.reduce(0) { $0 + $1.widthMM } }
    public var lowerWidth: CGFloat { lower.reduce(0) { $0 + $1.widthMM } }

    public var offsetLimit: CGFloat {
        abs(upperWidth - lowerWidth) / 2 + min(upperWidth, lowerWidth) / 5
    }

    /// Identical setups share a profile without storing display IDs or serial numbers.
    public var profileKey: String {
        func signature(_ panels: [Panel]) -> String {
            panels.map {
                "\($0.widthMM.rounded())-\($0.frame.width)x\($0.frame.height)"
            }.joined(separator: "_")
        }
        return "alignment.v1.\(signature(upper)).over.\(signature(lower))"
    }
}
