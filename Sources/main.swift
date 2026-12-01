import AppKit
import SwiftUI
import os

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let processes = ClaudeProcesses()
    private let logger = Logger(subsystem: "local.claude-auto-quit", category: "app")
    private var statusItem: NSStatusItem?
    private let status = StatusModel()
    private let popover = NSPopover()
    private var launchObserver: NSObjectProtocol?
    private lazy var power = PowerMonitor { [weak self] reason in self?.closeClaude(because: reason) }
    private lazy var internet = InternetMonitor(
        shouldProbe: { [weak self] in self?.processes.isRunning == true },
        onLoss: { [weak self] in self?.closeClaude(because: .internet) }
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenu()
        power.start()
        internet.start()
        launchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.bundleIdentifier == ClaudeProcesses.bundleID {
                self?.internet.checkNow()
            }
        }
        logger.info("Claude Auto Quit started")
    }

    private func configureMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let trayIcon = NSImage(size: NSSize(width: 19, height: 19), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            AppMark.draw(in: context, rect: rect.insetBy(dx: 0.5, dy: 0.5), color: NSColor.black.cgColor)
            return true
        }
        trayIcon.isTemplate = true
        item.button?.image = trayIcon
        item.button?.setAccessibilityLabel("Claude Auto Quit")
        item.button?.toolTip = "Claude Auto Quit"
        item.button?.target = self
        item.button?.action = #selector(togglePanel(_:))
        statusItem = item

        let appIcon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
            .flatMap { NSImage(contentsOf: $0) } ?? NSApp.applicationIconImage ?? trayIcon
        let panel = StatusPanel(model: status, icon: appIcon) {
            NSApp.terminate(nil)
        }
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: panel)
    }

    @objc private func togglePanel(_ button: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(button)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func closeClaude(because reason: ShutdownReason) {
        let count = processes.forceQuit()
        guard count > 0 else { return }
        status.lastEvent = (reason, .now)
        logger.notice("\(reason.rawValue, privacy: .public): sent SIGKILL to \(count) processes")
    }

    deinit {
        if let launchObserver { NSWorkspace.shared.notificationCenter.removeObserver(launchObserver) }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
