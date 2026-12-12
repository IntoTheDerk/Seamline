import AppKit
import CursorMotion
import SeamGeometry

/// The run-loop source and its owner both live on the main thread.
@MainActor
final class PointerMonitor {
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var previous: CGPoint?
    private var lastWarp: UInt64 = 0
    private var layout: Layout
    private let interrupted: (String) -> Void

    init(layout: Layout, interrupted: @escaping (String) -> Void) {
        self.layout = layout
        self.interrupted = interrupted
    }

    func preview(_ layout: Layout) {
        self.layout = layout
        previous = nil
    }

    func start() -> Bool {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: { _, type, event, context in
                if let context {
                    MainActor.assumeIsolated {
                        let monitor = Unmanaged<PointerMonitor>.fromOpaque(context).takeUnretainedValue()
                        monitor.receive(type, event)
                    }
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        guard let source = CFMachPortCreateRunLoopSource(nil, port, 0) else {
            CFMachPortInvalidate(port)
            return false
        }
        self.port = port
        self.source = source
        previous = CGEvent(source: nil)?.location
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port { CFMachPortInvalidate(port) }
        source = nil
        port = nil
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        guard let port else { return }
        if type == .tapDisabledByTimeout {
            previous = nil
            CGEvent.tapEnable(tap: port, enable: true)
            return
        }
        if type == .tapDisabledByUserInput {
            stop()
            interrupted("Pointer listener stopped by macOS")
            return
        }
        // Ignore moves queued before the last warp to avoid a second correction.
        guard event.timestamp > lastWarp else { return }
        let point = event.location
        let origin = previous
        previous = point
        guard let origin,
              let target = layout.correction(from: origin, to: point,
                                             deltaY: event.getIntegerValueField(.mouseEventDeltaY))
        else { return }
        if SeamlineMoveCursor(target) == .success {
            previous = target
            lastWarp = DispatchTime.now().uptimeNanoseconds
        } else {
            stop()
            interrupted("macOS could not move the pointer")
        }
    }
}
