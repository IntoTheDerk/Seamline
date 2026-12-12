import CoreGraphics

extension Layout {
    /// Returns a correction only for motion through a horizontal seam.
    /// A nil result leaves macOS in charge of the pointer.
    public func correction(from previous: CGPoint, to point: CGPoint, deltaY: Int64) -> CGPoint? {
        let down = previous.y < seamY
        let source = down ? upper : lower
        let destination = down ? lower : upper
        guard (down ? deltaY > 0 : deltaY < 0),
              source.contains(where: { $0.frame.contains(previous) }) else { return nil }

        let crossed = down != (point.y < seamY)
        var y = point.y
        if crossed {
            guard destination.contains(where: { $0.frame.contains(point) }) else { return nil }
        } else {
            // At a desktop overhang, macOS clips Y even when a panel physically
            // continues below or above. Never pull a stationary cursor off an edge.
            guard source.contains(where: { $0.frame.contains(point) }),
                  down ? point.y >= seamY - 1 : point.y <= seamY + 1,
                  !destination.contains(where: { $0.frame.minX <= point.x && point.x < $0.frame.maxX })
            else { return nil }
            y = seamY + (down ? 1 : -1)
        }

        guard let x = mappedX(point.x, fromUpper: down),
              let panel = destination.first(where: { $0.frame.minX <= x && x < $0.frame.maxX })
        else { return nil }
        // A fractional point at the very end can round onto a missing display.
        var pixel = min(x.rounded(), panel.frame.maxX - 1)
        // Rounding outward can strand the cursor just beyond the physical overlap.
        if mappedX(pixel, fromUpper: !down) == nil {
            pixel += pixel < x ? 1 : -1
            guard mappedX(pixel, fromUpper: !down) != nil else { return nil }
        }
        let target = CGPoint(x: pixel, y: y)
        guard panel.frame.contains(target), !crossed || abs(target.x - point.x) >= 1 else { return nil }
        return target
    }
}
