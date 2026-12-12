import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import SeamGeometry
import Testing

struct CalibrationTests {
    // With a 200 mm offset the overlap is 1000 mm. Each millimeter spans
    // one lower point and two upper points, starting at x = 0 and x = 300.
    private let panels = [
        Panel(frame: CGRect(x: -100, y: -900, width: 2400, height: 900), widthMM: 1200),
        Panel(frame: CGRect(x: 0, y: 0, width: 1200, height: 900), widthMM: 1200),
    ]
    private let corrections: [CGFloat] = [-20, 40, -40, 0, 30]

    private func checkPair(_ layout: Layout, lower: CGFloat, upper: CGFloat) throws {
        let up = try #require(layout.mappedX(lower, fromUpper: false))
        let down = try #require(layout.mappedX(upper, fromUpper: true))
        #expect(abs(up - upper) < 1e-8)
        #expect(abs(down - lower) < 1e-8)
    }

    @Test func adjustmentsMoveOnlyUpperGuidesAndMapInBothDirections() throws {
        let layout = try #require(Layout(panels, lowerOffsetMM: 200, adjustmentsMM: corrections))
        let lower: [CGFloat] = [100, 300, 460, 700, 900]
        let upper: [CGFloat] = [460, 980, 1140, 1700, 2160]
        for i in lower.indices {
            let guide = try #require(layout.guide(at: i))
            #expect(abs(guide.lowerX - lower[i]) < 1e-8)
            #expect(abs(guide.upperX - upper[i]) < 1e-8)
            try checkPair(layout, lower: lower[i], upper: upper[i])
        }
        #expect(layout.guide(at: -1) == nil)
        #expect(layout.guide(at: 5) == nil)
    }

    @Test func interpolatesBetweenGuidesAndKeepsOuterAdjustmentsConstant() throws {
        let layout = try #require(Layout(panels, lowerOffsetMM: 200, adjustmentsMM: corrections))
        try checkPair(layout, lower: 200, upper: 720)
        try checkPair(layout, lower: 380, upper: 1060)
        try checkPair(layout, lower: 25, upper: 310)
        try checkPair(layout, lower: 969.25, upper: 2298.5)
        #expect(layout.mappedX(980, fromUpper: false) == nil)
        #expect(layout.mappedX(200, fromUpper: true) == nil)
    }

    @Test func automaticMappingAppliesOffsetOnceAndMatchesZeroAdjustments() throws {
        let automatic = try #require(Layout(panels, lowerOffsetMM: 200))
        let zero = try #require(Layout(panels, lowerOffsetMM: 200, adjustmentsMM: [0, 0, 0, 0, 0]))
        for layout in [automatic, zero] {
            try checkPair(layout, lower: 0, upper: 300)
            try checkPair(layout, lower: 415.25, upper: 1130.5)
            try checkPair(layout, lower: 999.75, upper: 2299.5)
            #expect(layout.mappedX(1000, fromUpper: false) == nil)
        }
    }

    @Test func limitsAdjustmentsByPhysicalOverlapAndAbsoluteCap() throws {
        let extreme: [CGFloat] = [-60, 60, -60, 60, -60]
        let layout = try #require(Layout(panels, lowerOffsetMM: 200, adjustmentsMM: extreme))
        #expect(layout.adjustmentLimitMM == 60)
        try checkPair(layout, lower: 380, upper: 1060)

        let wide = panels.map { Panel(frame: $0.frame, widthMM: 1800) }
        let capped = try #require(Layout(wide, adjustmentsMM: [80, 0, 0, 0, -80]))
        #expect(capped.adjustmentLimitMM == 80)
        #expect(Layout(wide, adjustmentsMM: [0, 81, 0, 0, 0]) == nil)
    }

    @Test func rejectsMalformedOrUnsafeAdjustments() {
        #expect(Layout(panels, adjustmentsMM: []) == nil)
        #expect(Layout(panels, adjustmentsMM: [0, 0, 0, 0, 0, 0]) == nil)
        for value: CGFloat in [.nan, .infinity, -.infinity, -60.01, 60.01] {
            #expect(Layout(panels, lowerOffsetMM: 200, adjustmentsMM: [0, 0, value, 0, 0]) == nil)
        }
    }
}
