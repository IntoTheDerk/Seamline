import AppKit
import SeamGeometry

@MainActor
enum Displays {
    static func layout(offset: CGFloat) -> Layout? {
        var panels = [Panel]()
        for screen in NSScreen.screens {
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else { return nil }
            let id = number.uint32Value
            guard CGDisplayIsInMirrorSet(id) == 0, CGDisplayIsActive(id) != 0 else { return nil }
            let frame = CGDisplayBounds(id)
            let size = CGDisplayScreenSize(id)
            let rotated = abs(CGDisplayRotation(id)).truncatingRemainder(dividingBy: 180) == 90
            panels.append(Panel(frame: frame, widthMM: rotated ? size.height : size.width))
        }
        return Layout(panels, lowerOffsetMM: offset)
    }
}
