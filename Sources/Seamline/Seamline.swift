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
    private var offset: Double {
        Double(max(-2000, min(2000, defaults.integer(forKey: "lowerOffsetMM"))))
    }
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

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor?.stop()
    }

    @objc private func refresh() {
        monitor?.stop()
        monitor = nil
        needsAccess = false
        layout = Displays.layout(offset: offset)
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
            preview.view = RowPreview(layout: layout, offset: offset)
            menu.addItem(preview)
        }
        menu.addItem(.separator())
        _ = add(paused ? "Resume Alignment" : "Pause Alignment", #selector(togglePause))
        if needsAccess { _ = add("Request Input Monitoring…", #selector(requestAccess)) }
        if monitor == nil && !paused { _ = add("Retry", #selector(refresh)) }
        _ = add("Adjust Lower Row…", #selector(adjust))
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

    @objc private func adjust() {
        let alert = NSAlert()
        alert.messageText = "Align the lower row"
        alert.informativeText = "Enter how far the center of the lower row sits from the center of the upper row, in millimeters. Use a negative value for left, a positive value for right, or 0 for centered."
        let field = NSTextField(string: String(Int(offset)))
        field.frame.size = NSSize(width: 240, height: 24)
        field.setAccessibilityLabel("Lower row offset in millimeters")
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle: "Apply")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        while alert.runModal() == .alertFirstButtonReturn {
            if let mm = Int(field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)),
               (-2000...2000).contains(mm) {
                defaults.set(mm, forKey: "lowerOffsetMM")
                refresh()
                return
            }
            alert.informativeText = "Enter a whole number from −2000 to 2000 mm."
        }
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
