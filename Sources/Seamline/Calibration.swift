import AppKit
import SeamGeometry
import Combine
import class SwiftUI.NSHostingView

@MainActor
final class Calibration: NSObject, ObservableObject, NSWindowDelegate {
    let base: Layout
    let isLive: Bool
    @Published private(set) var draft: SeamGeometry.Alignment
    @Published var selected: Int? { didSet { showGuides() } }
    @Published var guides = true { didSet { showGuides() } }
    private let overlay = GuideOverlay()
    private let preview: (Layout) -> Void
    private let finish: (SeamGeometry.Alignment?) -> Void
    private var window: NSWindow?
    private var saveOnClose = false

    init(base: Layout, saved: SeamGeometry.Alignment, isLive: Bool,
         preview: @escaping (Layout) -> Void, finish: @escaping (SeamGeometry.Alignment?) -> Void) {
        self.base = base
        self.draft = saved
        self.isLive = isLive
        self.preview = preview
        self.finish = finish
    }

    var layout: Layout { draft.applying(to: base) ?? base }

    func open() {
        if window == nil {
            let view = NSHostingView(rootView: CalibrationView(model: self))
            let panel = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize),
                                 styleMask: [.titled, .closable, .fullSizeContentView],
                                 backing: .buffered, defer: false)
            panel.title = "Seamline Calibration"
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            panel.isReleasedWhenClosed = false
            panel.level = .modalPanel
            panel.contentView = view
            panel.center()
            panel.delegate = self
            window = panel
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        showGuides()
    }

    func close(save: Bool = false) {
        saveOnClose = save
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        overlay.hide()
        window?.contentView = nil
        window = nil
        finish(saveOnClose ? draft : nil)
    }

    func reset() {
        selected = nil
        var next = SeamGeometry.Alignment(base: base)
        for _ in 0..<(draft.count - SeamGeometry.Alignment.counts.lowerBound) {
            next.addGuide(in: base)
        }
        apply(next)
    }

    func changeCount(by delta: Int) {
        selected = nil
        var next = draft
        if delta > 0 { next.addGuide(in: base) } else { next.removeGuide() }
        apply(next)
    }

    func moveRow(to mm: CGFloat) {
        if selected != nil { selected = nil }
        moveGuide(to: mm)
    }

    var value: CGFloat { draft.value(at: selected) }
    var range: ClosedRange<CGFloat> { draft.range(at: selected, in: base) }

    func moveGuide(to mm: CGFloat) {
        var next = draft
        next.move(selected, to: mm, in: base)
        apply(next)
    }

    private func apply(_ next: SeamGeometry.Alignment) {
        guard let layout = next.applying(to: base) else { return }
        draft = next
        preview(layout)
        showGuides()
    }

    private func showGuides() {
        guard guides, window != nil else { return overlay.hide() }
        overlay.show(layout, selected: selected)
    }
}
