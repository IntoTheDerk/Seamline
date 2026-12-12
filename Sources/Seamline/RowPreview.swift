import AppKit
import SeamGeometry

/// Draw the physical widths used by the mapper, independent of desktop pixels.
final class RowPreview: NSView {
    private let layout: Layout
    private let shift: CGFloat

    init(layout: Layout, shift: CGFloat) {
        self.layout = layout
        self.shift = shift
        super.init(frame: NSRect(x: 0, y: 0, width: 254, height: 108))
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Guide shift \(String(format: "%.1f", shift)) millimeters")
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let upper = layout.upper.reduce(0) { $0 + $1.widthMM }
        let lower = layout.lower.reduce(0) { $0 + $1.widthMM }
        let left = min(-upper / 2, shift - lower / 2)
        let right = max(upper / 2, shift + lower / 2)
        let scale = (bounds.width - 32) / (right - left)
        func row(_ panels: [Panel], start: CGFloat, y: CGFloat, color: NSColor) {
            var x = 16 + (start - left) * scale
            for panel in panels {
                let width = panel.widthMM * scale
                let rect = NSRect(x: x + 1.5, y: y, width: max(1, width - 3), height: 34)
                let outline = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
                color.withAlphaComponent(0.14).setFill()
                outline.fill()
                color.setStroke()
                outline.stroke()
                let label = NSAttributedString(string: "\(Int(panel.widthMM.rounded())) mm",
                    attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium),
                                 .foregroundColor: NSColor.labelColor])
                let size = label.size()
                if size.width + 6 <= rect.width {
                    label.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
                }
                x += width
            }
        }
        row(layout.upper, start: -upper / 2, y: 67, color: .systemTeal)
        row(layout.lower, start: shift - lower / 2, y: 27, color: .systemBlue)
        let caption = abs(shift) < 0.05 ? "Row centers aligned" : "Guides \(String(format: "%.1f", abs(shift))) mm \(shift > 0 ? "right" : "left")"
        let label = NSAttributedString(string: caption, attributes: [
            .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor
        ])
        label.draw(at: NSPoint(x: bounds.midX - label.size().width / 2, y: 5))
    }
}
