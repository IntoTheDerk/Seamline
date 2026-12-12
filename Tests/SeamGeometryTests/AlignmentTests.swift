import Foundation
import SeamGeometry
import Testing

struct AlignmentTests {
    private func panel(_ x: CGFloat, _ y: CGFloat, _ mm: CGFloat) -> Panel {
        Panel(frame: CGRect(x: x, y: y, width: 2560, height: 1440), widthMM: mm)
    }

    private var base: Layout {
        Layout([panel(-1280, -1440, 600), panel(1280, -1440, 600), panel(3840, -1440, 600),
                panel(0, 0, 700), panel(2560, 0, 700)])!
    }

    @Test func profileFollowsTheSetupAcrossDesktopOrigins() throws {
        let first = try #require(Layout([panel(0, 0, 600), panel(0, 1440, 700)]))
        let second = try #require(Layout([panel(0, 0, 700), panel(100, -1440, 600)]))
        let changed = try #require(Layout([panel(0, 0, 700), panel(0, 1440, 600)]))
        #expect(first.profileKey == second.profileKey)
        #expect(first.profileKey != changed.profileKey)
        var profile = Alignment(base: first)
        profile.move(nil, to: 12, in: first)
        profile.move(2, to: -3, in: first)
        profile.addGuide(in: first)
        let data = try JSONEncoder().encode(profile)
        #expect(Alignment.restore(data, for: second) == profile)
        #expect(Alignment.restore(Data("{}".utf8), for: first) == nil)
    }

    @Test func changingCountPreservesTheCurveAndRemovesNewestFirst() throws {
        let rows = base
        var profile = Alignment(base: rows)
        profile.move(1, to: 40, in: rows)
        profile.move(3, to: -120, in: rows)
        let before = profile
        let initial = try #require(profile.applying(to: rows))
        for n in 6...25 {
            profile.addGuide(in: rows)
            #expect(profile.count == n)
            let expanded = try #require(profile.applying(to: rows))
            for x in stride(from: 0, to: 5120, by: 23) {
                let a = try #require(initial.mappedX(CGFloat(x), fromUpper: false))
                let b = try #require(expanded.mappedX(CGFloat(x), fromUpper: false))
                #expect(abs(a - b) < 1e-8)
            }
        }
        profile.addGuide(in: rows)
        #expect(profile.count == 25)
        for _ in 0..<23 { profile.removeGuide() }
        #expect(profile == before)
    }

    @Test func allAndIndividualControlsMoveBlueRightAndKeepOrangeFixed() throws {
        let rows = base
        var profile = Alignment(base: rows)
        profile.move(nil, to: 50, in: rows)
        let moved = try #require(profile.applying(to: rows))
        profile.move(2, to: 35, in: rows)
        let fine = try #require(profile.applying(to: rows))
        for i in 0..<5 {
            let start = try #require(rows.guide(at: i))
            let group = try #require(moved.guide(at: i))
            let single = try #require(fine.guide(at: i))
            #expect(group.upperX == start.upperX && single.upperX == start.upperX)
            #expect(group.lowerX > start.lowerX)
            #expect(i == 2 ? single.lowerX > group.lowerX : single.lowerX == group.lowerX)
            let x = try #require(fine.mappedX(single.upperX, fromUpper: true))
            #expect(abs(x - single.lowerX) < 1e-8)
        }
    }

    @Test func previousCorrectionsSurviveAndBothRightGuidesHaveMoreTravel() throws {
        let rows = base
        let json = Data(#"{"offset":-10,"adjustments":[-20,10,30,80,80]}"#.utf8)
        var profile = try #require(Alignment.restore(json, for: rows))
        let old = try #require(Layout(rows.upper + rows.lower, lowerOffsetMM: -10,
                                      adjustmentsMM: [-20, 10, 30, 80, 80]))
        let updated = try #require(profile.applying(to: rows))
        for x in 0..<5120 {
            #expect(old.mappedX(CGFloat(x), fromUpper: false) == updated.mappedX(CGFloat(x), fromUpper: false))
        }
        for i in [3, 4] {
            #expect(profile.range(at: i, in: rows).lowerBound < -160)
            profile.move(i, to: -165, in: rows)
            #expect(profile.value(at: i) == -165)
        }
        #expect(profile.applying(to: rows) != nil)
    }

    @Test func extremeDragsCannotCrossOrLoseGuides() throws {
        let rows = base
        var profile = Alignment(base: rows)
        for _ in 0..<20 { profile.addGuide(in: rows) }
        for value: CGFloat in [10000, -10000] {
            for i in 0..<25 {
                profile.move(i, to: value, in: rows)
                let layout = try #require(profile.applying(to: rows))
                #expect(layout.guide(at: i) != nil)
            }
            profile.move(nil, to: value, in: rows)
            let layout = try #require(profile.applying(to: rows))
            for i in 0..<25 { #expect(layout.guide(at: i) != nil) }
        }
    }
}
