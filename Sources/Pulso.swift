import AppKit
import SwiftUI
import ServiceManagement

@main
final class Pulso: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = DashboardModel()
    private let metrics = Metrics()
    private let processes = ProcessSampler()
    private let readings = DispatchQueue(label: "Pulso.indicators", qos: .utility)
    private let popover = NSPopover()
    private lazy var status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var timer: Timer?
    private var sleeping = false
    private var style = BarStyle(rawValue: UserDefaults.standard.integer(forKey: "barStyle")) ?? .full
    private var lastTitle = ""
    private var lastDismissal: TimeInterval = 0

    static func main() {
        let app = NSApplication.shared
        let delegate = Pulso()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        status.autosaveName = "Pulso"
        guard let button = status.button else { return }
        button.target = self
        button.action = #selector(pressed(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        popover.behavior = .transient
        popover.delegate = self
        popover.animates = false
        updateButton()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        beginSampling()
        #if INTEGRATION
        Integration.run(status, popover, model, processes, toggle: { self.pressed(button) })
        #endif
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.openPanel() }
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { openPanel() }
        return true
    }
    private func beginSampling() {
        timer?.invalidate()
        refresh()
        let interval = Timer(timeInterval: 3, repeats: true) { [weak self] _ in self?.refresh() }
        interval.tolerance = 0.4
        RunLoop.main.add(interval, forMode: .common)
        timer = interval
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.refresh() }
    }
    private func refresh() {
        guard !sleeping else { return }
        readings.async { [weak self] in
            guard let self else { return }
            let sample = self.metrics.read()
            DispatchQueue.main.async {
                self.model.record(sample)
                self.updateButton()
            }
        }
    }
    private func updateButton() {
        guard let button = status.button else { return }
        let r = model.latest
        let text = "CPU \(Format.percent(r.cpu))  ·  GPU \(Format.percent(r.gpu))  ·  RAM \(Format.percent(r.ram))"
        let title = "\(style.rawValue) \(text)"
        if lastTitle != title {
            button.image = style.image(r)
            button.setAccessibilityLabel("Pulso, \(text)")
            lastTitle = title
        }
        button.toolTip = text + "\nEstado térmico — \(r.thermal.rawValue)  ·  Pressão — \(r.pressure.rawValue)"
    }

    @objc private func pressed(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            settings()
        } else if popover.isShown {
            popover.performClose(nil)
        } else if ProcessInfo.processInfo.systemUptime - lastDismissal > 0.25 {
            openPanel()
        }
    }
    private func openPanel() {
        guard !popover.isShown, let button = status.button else { return }
        model.rankings = Rankings()
        let view = Dashboard(model: model, openSettings: { [weak self] in self?.settings() },
                             openMonitor: { [weak self] in self?.showActivityMonitor() })
        let controller = NSHostingController(rootView: view)
        popover.contentViewController = controller
        popover.contentSize = controller.view.fittingSize
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        guard popover.isShown else { return }
        processes.start { [weak self] result in self?.model.rankings = result }
    }
    func popoverWillClose(_ notification: Notification) {
        lastDismissal = ProcessInfo.processInfo.systemUptime
        processes.stop()
    }
    func popoverDidClose(_ notification: Notification) {
        popover.contentViewController = nil
        model.rankings = Rankings()
    }
    @objc private func sleep() {
        sleeping = true
        timer?.invalidate()
        popover.performClose(nil)
        processes.stop()
    }
    @objc private func wake() {
        sleeping = false
        beginSampling()
    }
    private func showActivityMonitor() {
        popover.performClose(nil)
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor")
            ?? URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.open(url)
    }
    private func settings() {
        let menu = NSMenu()
        if #available(macOS 14, *) { menu.addItem(.sectionHeader(title: "Na barra de menus")) }
        for mode in BarStyle.allCases {
            let item = menu.addItem(withTitle: mode.title, action: #selector(changeStyle(_:)), keyEquivalent: "")
            item.target = self
            item.tag = mode.rawValue
            item.state = mode == style ? .on : .off
        }
        menu.addItem(.separator())
        let login = SMAppService.mainApp.status
        let item = menu.addItem(withTitle: login == .requiresApproval ? "Autorizar nos Ajustes do Sistema…" : "Iniciar ao fazer login",
                                action: #selector(toggleLogin), keyEquivalent: "")
        item.target = self
        item.state = login == .enabled ? .on : .off
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: "Sair do Pulso", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
    @objc private func changeStyle(_ sender: NSMenuItem) {
        guard let next = BarStyle(rawValue: sender.tag) else { return }
        popover.performClose(nil)
        style = next
        UserDefaults.standard.set(style.rawValue, forKey: "barStyle")
        updateButton()
    }
    @objc private func toggleLogin() {
        popover.performClose(nil)
        Task { @MainActor in
            let service = SMAppService.mainApp
            do {
                switch service.status {
                case .enabled: try await service.unregister()
                case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
                default:
                    try service.register()
                    if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                }
            } catch {
                let message = NSAlert()
                message.messageText = "Não foi possível alterar o início automático"
                message.informativeText = error.localizedDescription
                message.runModal()
            }
        }
    }
    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        processes.stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NSStatusBar.system.removeStatusItem(status)
    }
}
