import Foundation
import SeamGeometry
import Testing

struct AlignmentTests {
    private func panel(_ x: CGFloat, _ y: CGFloat, _ mm: CGFloat) -> Panel {
        Panel(frame: CGRect(x: x, y: y, width: 2560, height: 1440), widthMM: mm)
    }

    @Test func profileFollowsTheSetupAcrossDesktopOrigins() throws {
        let first = try #require(Layout([panel(0, 0, 600), panel(0, 1440, 700)]))
        let second = try #require(Layout([panel(0, 0, 700), panel(100, -1440, 600)]))
        let changed = try #require(Layout([panel(0, 0, 700), panel(0, 1440, 600)]))
        #expect(first.profileKey == second.profileKey)
        #expect(first.profileKey != changed.profileKey)
        let profile = Alignment(offset: 12, adjustments: [0, 1, -2, 3, 0])
        let data = try JSONEncoder().encode(profile)
        let saved = try JSONDecoder().decode(Alignment.self, from: data)
        #expect(saved == profile)
        #expect(saved.applying(to: second) != nil)
        #expect(Alignment(offset: .infinity).applying(to: first) == nil)
        #expect(Alignment(adjustments: [1, 3]).applying(to: second) == nil)
    }

    @Test func rowDragKeepsFineAdjustmentsInsideTheNewOverlap() throws {
        let base = try #require(Layout([panel(0, 0, 600), panel(0, 1440, 600)]))
        var profile = Alignment(adjustments: [-36, 0, 36, -1, 1])
        profile.moveRow(to: 5000, in: base)
        #expect(profile.offset == base.offsetLimit)
        let result = try #require(profile.applying(to: base))
        #expect(profile.adjustments == [-result.adjustmentLimitMM, 0, result.adjustmentLimitMM, -1, 1])
        profile.moveRow(to: -5000, in: base)
        #expect(profile.offset == -base.offsetLimit)
        #expect(profile.applying(to: base) != nil)
    }
}
