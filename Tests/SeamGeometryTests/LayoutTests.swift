import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import SeamGeometry
import Testing

private func panel(_ x: CGFloat, _ y: CGFloat, _ widthMM: CGFloat) -> Panel {
    Panel(frame: CGRect(x: x, y: y, width: 2560, height: 1440), widthMM: widthMM)
}

struct LayoutTests {
    private let upper = [panel(-1074, -1440, 600), panel(1486, -1440, 600), panel(4046, -1440, 600)]
    private let lower = [panel(0, 0, 700), panel(2560, 0, 700)]

    @Test func centersPhysicalRowsRegardlessOfEnumerationOrder() throws {
        let layout = try #require(Layout([lower[1], upper[1], upper[2], lower[0], upper[0]]))
        #expect(layout.upper == upper)
        #expect(layout.lower == lower)
        #expect(layout.seamY == 0)
        #expect(layout.mappedX(2766, fromUpper: true) == 2560)
        #expect(layout.mappedX(2560, fromUpper: false) == 2766)

        // The right edge of the center panel is 300 mm right of both rows' centers.
        let join = try #require(layout.mappedX(4046, fromUpper: true))
        #expect(abs(join - (2560 + 2560 * CGFloat(300) / 700)) < 1e-8)
    }

    @Test func fractionalCoordinatesRoundTripAcrossBothRows() throws {
        let layout = try #require(Layout(upper + lower))
        for x: CGFloat in [0, 0.125, 1200.625, 2559.75, 2560, 3156.25, 5119.875] {
            let top = try #require(layout.mappedX(x, fromUpper: false))
            let bottom = try #require(layout.mappedX(top, fromUpper: true))
            #expect(abs(bottom - x) < 1e-8)
        }
        #expect(layout.mappedX(-1074, fromUpper: true) == nil)
        #expect(layout.mappedX(6605.5, fromUpper: true) == nil)
        #expect(layout.mappedX(-0.125, fromUpper: false) == nil)
        #expect(layout.mappedX(5120, fromUpper: false) == nil)
    }

    @Test func positiveOffsetShiftsLowerRowRightAndEdgesAreHalfOpen() throws {
        let panels = [panel(0, 0, 600), panel(0, 1440, 600)]
        let layout = try #require(Layout(panels, lowerOffsetMM: 300))
        #expect(layout.seamY == 1440)
        #expect(layout.mappedX(1279.5, fromUpper: true) == nil)
        #expect(layout.mappedX(1280, fromUpper: true) == 0)
        #expect(layout.mappedX(0, fromUpper: false) == 1280)
        #expect(layout.mappedX(1279.5, fromUpper: false) == 2559.5)
        #expect(layout.mappedX(1280, fromUpper: false) == nil)
        #expect(layout.mappedX(2560, fromUpper: true) == nil)
    }

    @Test func negativeOffsetWorksAcrossDifferentLogicalResolutions() throws {
        let scaled = Panel(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), widthMM: 600)
        let layout = try #require(Layout([panel(0, -1440, 600), scaled], lowerOffsetMM: -150))
        #expect(layout.mappedX(960, fromUpper: false) == 640)
        #expect(layout.mappedX(1280, fromUpper: true) == 1440)
        #expect(layout.mappedX(1920, fromUpper: true) == nil)
    }

    @Test func mapsUsingIndividualPanelWidths() throws {
        let layout = try #require(Layout([
            panel(0, -1440, 300), panel(2560, -1440, 900),
            panel(0, 0, 600), panel(2560, 0, 600),
        ]))
        #expect(layout.mappedX(2560, fromUpper: true) == 1280)
        #expect(layout.mappedX(3840, fromUpper: true) == 3200)
        #expect(layout.mappedX(640, fromUpper: false) == 1280)
    }

    @Test func rejectsInvalidTopologyAndMeasurements() {
        #expect(Layout([]) == nil)
        #expect(Layout(upper) == nil)
        #expect(Layout(upper + lower + [panel(0, 1440, 600)]) == nil)
        #expect(Layout(upper + [panel(0, 1, 700)]) == nil)
        #expect(Layout(upper + [panel(0, -1, 700)]) == nil)
        #expect(Layout(upper + [lower[0], panel(2561, 0, 700)]) == nil)
        #expect(Layout(upper + [lower[0], panel(2559, 0, 700)]) == nil)
        #expect(Layout(upper + [Panel(frame: .zero, widthMM: 700)]) == nil)
        for width: CGFloat in [0, -1, .nan, .infinity] {
            #expect(Layout(upper + [panel(0, 0, width)]) == nil)
        }
        #expect(Layout(upper + lower, lowerOffsetMM: .nan) == nil)
    }
}
