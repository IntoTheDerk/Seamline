import CoreGraphics
import Foundation

/// Marker positions in millimeters from the center of the upper row.
/// The lower display's local coordinate is lower + the whole-row shift.
struct Guide: Codable, Equatable, Sendable {
    let upper: CGFloat
    var lower: CGFloat
}

public struct Alignment: Codable, Equatable, Sendable {
    public static let counts = 5...25
    public private(set) var shift: CGFloat
    // Store in insertion order so removing the newest point restores its old segment.
    private var points: [Guide]
    public var count: Int { points.count }
    public var isAutomatic: Bool { shift == 0 && points.allSatisfy { $0.upper == $0.lower } }

    public init(base: Layout) {
        shift = 0
        points = base.guidePairs
    }

    /// Convert the original five controls to their exact two-sided anchor positions.
    /// This preserves the full curve, including the two end segments.
    public static func restore(_ data: Data, for base: Layout) -> Alignment? {
        let decoder = JSONDecoder()
        if let saved = try? decoder.decode(Alignment.self, from: data) {
            return saved.applying(to: base) != nil ? saved : nil
        }
        struct Legacy: Decodable {
            let offset: CGFloat
            let adjustments: [CGFloat]
        }
        guard let old = try? decoder.decode(Legacy.self, from: data),
              let previous = Layout(base.upper + base.lower, lowerOffsetMM: old.offset,
                                    adjustmentsMM: old.adjustments) else { return nil }
        var saved = Alignment(base: previous)
        saved.shift = -old.offset
        return saved.applying(to: base) != nil ? saved : nil
    }

    private var order: [Int] { points.indices.sorted { points[$0].upper < points[$1].upper } }

    public func applying(to base: Layout) -> Layout? {
        guard Self.counts.contains(count), shift.isFinite,
              points.allSatisfy({ $0.upper.isFinite && $0.lower.isFinite }),
              var layout = Layout(base.upper + base.lower, lowerOffsetMM: -shift)
        else { return nil }
        let sorted = order.map { points[$0] }
        guard layout.setGuides(sorted) else { return nil }
        return layout
    }

    public func value(at selected: Int?) -> CGFloat {
        guard let selected, points.indices.contains(selected) else { return shift }
        let point = points[order[selected]]
        return point.lower - point.upper
    }

    /// A guide can move up to its neighbor or the screen edge. Keep a small gap
    /// so the mapping stays invertible and each number can still be read.
    public func range(at selected: Int?, in base: Layout) -> ClosedRange<CGFloat> {
        let sorted = order.map { points[$0] }
        let half = base.lowerWidth / 2
        let gap = min(12, base.lowerWidth / 100)
        let lo: CGFloat
        let hi: CGFloat
        if let i = selected, sorted.indices.contains(i) {
            let left = i > 0 ? sorted[i - 1].lower : -half - shift
            let right = i + 1 < count ? sorted[i + 1].lower : half - shift
            lo = left + gap - sorted[i].upper
            hi = right - gap - sorted[i].upper
        } else if let first = sorted.first, let last = sorted.last {
            lo = -half + gap - first.lower
            hi = half - gap - last.lower
        } else { return 0...0 }
        let current = value(at: selected)
        return min(current, lo)...max(current, hi)
    }

    public mutating func move(_ selected: Int?, to value: CGFloat, in base: Layout) {
        guard value.isFinite else { return }
        let bounds = range(at: selected, in: base)
        let clamped = max(bounds.lowerBound, min(bounds.upperBound, value))
        if let selected {
            guard points.indices.contains(selected) else { return }
            let index = order[selected]
            points[index].lower = points[index].upper + clamped
        } else {
            shift = clamped
        }
    }

    /// Split a wide interval on its existing straight line. The mapping doesn't
    /// change until the new guide is moved, even for a non-linear profile.
    public mutating func addGuide(in base: Layout) {
        guard count < Self.counts.upperBound else { return }
        let sorted = order.map { points[$0] }
        guard let first = sorted.first, let last = sorted.last else { return }
        let left = min(first.upper + base.upperWidth / 2, first.lower + shift + base.lowerWidth / 2)
        let right = min(base.upperWidth / 2 - last.upper, base.lowerWidth / 2 - last.lower - shift)
        let ends = [Guide(upper: first.upper - left, lower: first.lower - left)]
            + sorted + [Guide(upper: last.upper + right, lower: last.lower + right)]
        let segments = zip(ends, ends.dropFirst())
        func space(_ pair: (Guide, Guide)) -> CGFloat {
            min(pair.1.upper - pair.0.upper, pair.1.lower - pair.0.lower)
        }
        guard let pair = segments.max(by: { space($0) < space($1) }), space(pair) > 0 else { return }
        points.append(Guide(upper: (pair.0.upper + pair.1.upper) / 2,
                            lower: (pair.0.lower + pair.1.lower) / 2))
    }

    public mutating func removeGuide() {
        if count > Self.counts.lowerBound { points.removeLast() }
    }
}

extension Layout {
    public var upperWidth: CGFloat { upper.reduce(0) { $0 + $1.widthMM } }
    public var lowerWidth: CGFloat { lower.reduce(0) { $0 + $1.widthMM } }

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
