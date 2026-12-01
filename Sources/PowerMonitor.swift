import AppKit
import IOKit
import IOKit.pwr_mgt
import os

enum ShutdownReason: String {
    case display = "Экран погас"
    case lid = "Крышка закрыта"
    case sleep = "Mac перешёл в сон"
    case internet = "Пропал интернет"
}

final class PowerMonitor {
    private let onEvent: (ShutdownReason) -> Void
    private let logger = Logger(subsystem: "local.claude-auto-quit", category: "power")
    private var workspaceObservers: [NSObjectProtocol] = []
    private var lidPort: IONotificationPortRef?
    private var lidNotification: io_object_t = 0
    private var lidClosed: Bool?
    private var powerPort: IONotificationPortRef?
    private var powerNotification: io_object_t = 0
    private var powerConnection: io_connect_t = 0

    init(onEvent: @escaping (ShutdownReason) -> Void) {
        self.onEvent = onEvent
    }

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(workspace.addObserver(
            forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.onEvent(.display) })

        let context = Unmanaged.passUnretained(self).toOpaque()
        powerConnection = IORegisterForSystemPower(context, &powerPort, { context, _, message, argument in
            guard let context else { return }
            let monitor = Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue()
            monitor.handlePowerMessage(message, argument: argument)
        }, &powerNotification)

        if powerConnection != 0, let powerPort {
            attachToMainRunLoop(powerPort)
            logger.info("Registered for pre-sleep notifications")
        } else {
            logger.error("Could not register for pre-sleep notifications; using NSWorkspace")
            workspaceObservers.append(workspace.addObserver(
                forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
            ) { [weak self] _ in self?.onEvent(.sleep) })
        }

        startLidMonitor(context: context)
    }

    private func startLidMonitor(context: UnsafeMutableRawPointer) {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard service != 0 else {
            logger.error("Could not open IOPMrootDomain")
            return
        }
        defer { IOObjectRelease(service) }
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        let result = IOServiceAddInterestNotification(port, service, kIOGeneralInterest, {
            context, _, message, argument in
            guard message == clamshellStateMessage(), let context else { return }
            let monitor = Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue()
            monitor.updateLid(closed: (Int(bitPattern: argument) & Int(kClamshellStateBit)) != 0)
        }, context, &lidNotification)
        guard result == KERN_SUCCESS else {
            IONotificationPortDestroy(port)
            logger.error("Could not register for lid notifications: \(result)")
            return
        }
        lidPort = port
        let value = IORegistryEntryCreateCFProperty(
            service, kAppleClamshellStateKey as CFString, kCFAllocatorDefault, 0
        )?.takeRetainedValue()
        if let closed = value as? Bool { updateLid(closed: closed) }
        attachToMainRunLoop(port)
        logger.info("Registered for lid notifications")
    }

    private func attachToMainRunLoop(_ port: IONotificationPortRef) {
        if let source = IONotificationPortGetRunLoopSource(port)?.takeUnretainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
    }

    private func updateLid(closed: Bool) {
        guard lidClosed != closed else { return }
        lidClosed = closed
        if closed { onEvent(.lid) }
    }

    private func handlePowerMessage(_ message: UInt32, argument: UnsafeMutableRawPointer?) {
        guard message == systemCanSleepMessage() || message == systemWillSleepMessage() else { return }
        defer { IOAllowPowerChange(powerConnection, Int(bitPattern: argument)) }
        if message == systemWillSleepMessage() { onEvent(.sleep) }
    }

    deinit {
        for observer in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        if lidNotification != 0 { IOObjectRelease(lidNotification) }
        if let lidPort { IONotificationPortDestroy(lidPort) }
        if powerNotification != 0 { IODeregisterForSystemPower(&powerNotification) }
        if powerConnection != 0 { IOServiceClose(powerConnection) }
        if let powerPort { IONotificationPortDestroy(powerPort) }
    }
}
