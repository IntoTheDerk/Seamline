import AppKit
import SeamGeometry

/// The two colors meet at the real screen edges. They never take clicks or focus.
@MainActor
final class GuideOverlay {
    private var windows = [NSPanel]()

    func show(_ layout: Layout, selected: Int?) {
        let seam = CGDisplayBounds(CGMainDisplayID()).height - layout.seamY
        if windows.count != layout.guideCount * 2 {
            hide()
            windows.removeAll()
            for i in 0..<(layout.guideCount * 2) {
                let panel = GuidePanel(contentRect: NSRect(x: 0, y: 0, width: 52, height: 88),
                                    styleMask: [.borderless, .nonactivatingPanel],
                                    backing: .buffered, defer: false)
                panel.backgroundColor = .clear
                panel.isOpaque = false
                panel.hasShadow = false
                panel.ignoresMouseEvents = true
                panel.hidesOnDeactivate = false
                panel.animationBehavior = .none
                panel.level = .floating
                panel.contentView = Mark(number: i / 2 + 1, upper: i.isMultiple(of: 2))
                windows.append(panel)
            }
        }
        for (i, panel) in windows.enumerated() {
            guard selected == nil || selected == i / 2,
                  let mark = layout.guide(at: i / 2) else {
                panel.orderOut(nil)
                continue
            }
            let upper = i.isMultiple(of: 2)
            let height = (upper ? layout.upper : layout.lower)[0].frame.height
            let x = upper ? mark.upperX : mark.lowerX
            panel.setFrame(NSRect(x: x.rounded() - 26, y: upper ? seam : seam - height,
                                  width: 52, height: height), display: true)
            if !panel.isVisible { panel.orderFrontRegardless() }
        }
    }

    func hide() {
        windows.forEach { $0.orderOut(nil) }
    }
}

// The lines must reach the screen edge, including the menu bar area.
private final class GuidePanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class Mark: NSView {
    let number: Int
    let upper: Bool

    init(number: Int, upper: Bool) {
        self.number = number
        self.upper = upper
        super.init(frame: NSRect(x: 0, y: 0, width: 52, height: 88))
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let color = upper ? NSColor.systemOrange : NSColor.systemCyan
        let y: CGFloat = upper ? 48 : bounds.height - 48
        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: 26, y: 0))
        stem.line(to: NSPoint(x: 26, y: bounds.height))
        NSColor.black.withAlphaComponent(0.85).setStroke()
        stem.lineWidth = 5
        stem.stroke()
        color.setStroke()
        stem.lineWidth = 2
        stem.stroke()
        let badge = NSBezierPath(ovalIn: NSRect(x: 9, y: y - 17, width: 34, height: 34))
        NSColor.black.setFill()
        badge.fill()
        badge.lineWidth = 3
        badge.stroke()
        let label = NSAttributedString(string: String(number), attributes: [
            .font: NSFont.systemFont(ofSize: 18, weight: .bold), .foregroundColor: NSColor.white
        ])
        label.draw(at: NSPoint(x: 26 - label.size().width / 2, y: y - label.size().height / 2))
    }
}
