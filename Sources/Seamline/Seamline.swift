import AppKit
import OSLog
import SeamGeometry
import ServiceManagement

@main
@MainActor
final class Seamline: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let defaults = UserDefaults.standard
    private let log = Logger(subsystem: "io.github.intothederk.Seamline", category: "status")
    private var monitor: PointerMonitor?
    private var layout: Layout?
    private var needsAccess = false
    private var message = "Starting"
    private var alignment: Alignment?
    private var calibration: Calibration?
    private var paused: Bool { defaults.bool(forKey: "paused") }
    private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    static func main() {
        let app = NSApplication.shared
        let delegate = Seamline()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        item.button?.setAccessibilityLabel("Seamline")
        item.menu = menu
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(refresh), name: NSWorkspace.didWakeNotification, object: nil)
        DispatchQueue.main.async { self.refresh() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        calibrate()
        return true
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor?.stop()
    }

    @objc private func refresh() {
        calibration?.close()
        monitor?.stop()
        monitor = nil
        needsAccess = false
        layout = Displays.layout()
        if let base = layout {
            alignment = savedAlignment(for: base)
            layout = alignment?.applying(to: base) ?? base
        }
        guard !paused else { return update("Paused") }
        guard let layout else { return update("Waiting for two aligned display rows") }
        let listener = PointerMonitor(layout: layout) { [weak self] reason in
            self?.monitor = nil
            self?.update(reason)
        }
        guard listener.start() else {
            needsAccess = !CGPreflightListenEventAccess()
            return update(needsAccess ? "Input Monitoring permission needed" : "Could not start pointer listener")
        }
        monitor = listener
        update("Active · \(layout.upper.count) above, \(layout.lower.count) below")
    }

    private func update(_ status: String) {
        message = status
        let symbol = paused ? "pause.circle" : monitor == nil ? "exclamationmark.triangle" : "arrow.up.and.down.square"
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Seamline")
        item.button?.toolTip = "Seamline — " + status
        item.button?.setAccessibilityValue(status)
        log.info("\(status, privacy: .public)")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            entry.target = self
            return entry
        }
        menu.addItem(.sectionHeader(title: "Seamline"))
        menu.addItem(withTitle: message, action: nil, keyEquivalent: "")
        if let layout {
            let preview = NSMenuItem()
            preview.view = RowPreview(layout: layout, shift: alignment?.shift ?? 0)
            menu.addItem(preview)
        }
        menu.addItem(.separator())
        _ = add(paused ? "Resume Alignment" : "Pause Alignment", #selector(togglePause))
        if needsAccess { _ = add("Request Input Monitoring…", #selector(requestAccess)) }
        if monitor == nil && !paused { _ = add("Retry", #selector(refresh)) }
        if layout != nil { _ = add("Calibrate Displays…", #selector(calibrate)) }
        menu.addItem(.separator())
        let service = SMAppService.mainApp
        let login = add(service.status == .requiresApproval ? "Approve Login Item…" : "Launch at Login",
                        #selector(toggleLogin))
        login.state = service.status == .enabled ? .on : .off
        _ = add("Quit Seamline", #selector(quit), key: "q")
    }

    @objc private func togglePause() {
        defaults.set(!paused, forKey: "paused")
        refresh()
    }

    @objc private func requestAccess() {
        if !CGRequestListenEventAccess() {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
        }
        refresh()
    }

    private func savedAlignment(for base: Layout) -> Alignment {
        if let stored = defaults.object(forKey: base.profileKey) {
            if let data = stored as? Data, let saved = Alignment.restore(data, for: base) {
                return saved
            }
            return Alignment(base: base)
        }
        var profile = Alignment(base: base)
        if defaults.object(forKey: "lowerOffsetMM") != nil && !defaults.bool(forKey: "importedOffset") {
            profile.move(nil, to: -CGFloat(defaults.integer(forKey: "lowerOffsetMM")), in: base)
            if let data = try? JSONEncoder().encode(profile) {
                defaults.set(data, forKey: base.profileKey)
                defaults.set(true, forKey: "importedOffset")
            }
        }
        return profile
    }

    @objc private func calibrate() {
        if let calibration { return calibration.open() }
        guard let base = Displays.layout() else { return }
        let saved = savedAlignment(for: base)
        let session = Calibration(base: base, saved: saved, isLive: monitor != nil) { [weak self] preview in
            self?.monitor?.preview(preview)
        } finish: { [weak self] result in
            guard let self else { return }
            self.calibration = nil
            if let result, let data = try? JSONEncoder().encode(result) {
                self.defaults.set(data, forKey: base.profileKey)
            }
            self.alignment = result ?? saved
            let final = self.alignment?.applying(to: base) ?? base
            self.layout = final
            self.monitor?.preview(final)
        }
        calibration = session
        session.open()
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
