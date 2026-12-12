import CoreGraphics
import SeamGeometry
import Testing

struct CrossingTests {
    private let layout = Layout([
        Panel(frame: CGRect(x: -1280, y: -1440, width: 7680, height: 1440), widthMM: 1800),
        Panel(frame: CGRect(x: 0, y: 0, width: 5120, height: 1440), widthMM: 1400)
    ])!

    @Test func carriesOvershootInBothDirections() {
        let landing = layout.correction(from: CGPoint(x: 1810, y: -15),
                                        to: CGPoint(x: 1860, y: 35), deltaY: 50)
        #expect(landing == CGPoint(x: 1960, y: 35))
        #expect(layout.correction(from: CGPoint(x: 1960, y: 35),
                                  to: CGPoint(x: 1960, y: -2), deltaY: -37) == CGPoint(x: 1860, y: -2))
    }

    @Test func opensOnlyPhysicalOverlapAtClippedEdges() {
        for x: CGFloat in [-240, 5360] {
            let edge = CGPoint(x: x, y: -1)
            let landing = layout.correction(from: edge, to: edge, deltaY: 2)
            #expect(landing?.y == 1)
            #expect(landing?.x == (x < 0 ? 160 : 4960))
            #expect(layout.correction(from: edge, to: edge, deltaY: 0) == nil)
            #expect(layout.correction(from: edge, to: edge, deltaY: -1) == nil)
        }
        let outside = CGPoint(x: -1000, y: -1)
        #expect(layout.correction(from: outside, to: outside, deltaY: 1) == nil)
    }

    @Test func ignoresNonCrossingsAndUnrelatedWarps() {
        let a = CGPoint(x: 1200, y: -2)
        #expect(layout.correction(from: a, to: CGPoint(x: 1300, y: -1), deltaY: 1) == nil)
        #expect(layout.correction(from: a, to: CGPoint(x: 1300, y: 1), deltaY: 0) == nil)
        #expect(layout.correction(from: a, to: CGPoint(x: 1300, y: 1), deltaY: -1) == nil)
        #expect(layout.correction(from: a, to: CGPoint(x: 2560, y: 1), deltaY: 3) == nil)
        #expect(layout.correction(from: a, to: CGPoint(x: -1, y: 1), deltaY: 3) == nil)
    }

    @Test func bottomRowCanAlsoHaveAClippedEdge() throws {
        let reversed = try #require(Layout([
            Panel(frame: CGRect(x: 0, y: 0, width: 100, height: 100), widthMM: 300),
            Panel(frame: CGRect(x: -50, y: 100, width: 200, height: 100), widthMM: 400)
        ]))
        let edge = CGPoint(x: -10, y: 100)
        #expect(reversed.correction(from: edge, to: edge, deltaY: -1) == CGPoint(x: 10, y: 99))
    }

    @Test func everyLowerPixelHasAReturnPathWithFractionalPanelWidths() throws {
        let upper = [-1074, 1486, 4046].map {
            Panel(frame: CGRect(x: $0, y: -1440, width: 2560, height: 1440), widthMM: 602.074)
        }
        let lower = [0, 2560].map {
            Panel(frame: CGRect(x: $0, y: 0, width: 2560, height: 1440), widthMM: 699.183)
        }
        let rows = try #require(Layout(upper + lower))
        for x in 0..<5120 {
            let start = CGPoint(x: x, y: 2)
            let up = CGPoint(x: x, y: -1)
            let landing = rows.correction(from: start, to: up, deltaY: -3) ?? up
            let clipped = landing.x < 0 || landing.x >= 5120
            let down = CGPoint(x: landing.x, y: clipped ? -1 : 1)
            let end = rows.correction(from: landing, to: down, deltaY: 2) ?? down
            #expect(end.y >= 0 && abs(end.x - start.x) <= 1, "No return path at x = \(x)")
        }
    }
}
