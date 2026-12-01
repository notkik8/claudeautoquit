import AppKit
import Darwin
import os

private struct ProcessIdentity: Equatable {
    let pid: pid_t
    let startSeconds: UInt64
    let startMicroseconds: UInt64

    var startTime: UInt64 { startSeconds * 1_000_000 + startMicroseconds }
}

final class ClaudeProcesses {
    static let bundleID = "com.anthropic.claudefordesktop"

    private let bundleID: String
    private let installedBundles: [URL]
    private let logger = Logger(subsystem: "local.claude-auto-quit", category: "process")

    init(
        bundleID: String = ClaudeProcesses.bundleID,
        installedBundles: [URL] = [
            URL(fileURLWithPath: "/Applications/Claude.app", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Applications/Claude.app", isDirectory: true)
        ]
    ) {
        self.bundleID = bundleID
        self.installedBundles = installedBundles
    }

    var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    @discardableResult
    func forceQuit() -> Int {
        let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        let appURLs = installedBundles.filter { Bundle(url: $0)?.bundleIdentifier == bundleID }
            + runningApps.compactMap(\.bundleURL)
        let executablePrefixes = Set(appURLs.flatMap { url in
            [url.standardizedFileURL.path, url.resolvingSymlinksInPath().path]
        }).map { $0 + "/Contents/" }

        // Take the snapshot before signalling, while children still point to their parents.
        var children: [pid_t: [ProcessIdentity]] = [:]
        var targets: [ProcessIdentity] = []
        let mainPIDs = Set(runningApps.map(\.processIdentifier))
        for pid in allPIDs() {
            guard let info = ownedProcess(pid) else { continue }
            let identity = identify(info)
            children[pid_t(info.pbi_ppid), default: []].append(identity)
            if mainPIDs.contains(pid) || isInBundle(pid, prefixes: executablePrefixes) {
                targets.append(identity)
            }
        }

        var targetPIDs = Set(targets.map(\.pid))
        var index = 0
        while index < targets.count {
            let parent = targets[index]
            for child in children[parent.pid, default: []] where child.startTime >= parent.startTime {
                if targetPIDs.insert(child.pid).inserted {
                    targets.append(child)
                }
            }
            index += 1
        }

        var signalled = 0
        for target in targets {
            if forceQuit(target) { signalled += 1 }
        }

        // Catch bundle helpers that started while the first snapshot was being read.
        if !targets.isEmpty {
            for pid in allPIDs() where !targetPIDs.contains(pid) {
                guard let info = ownedProcess(pid), isInBundle(pid, prefixes: executablePrefixes) else {
                    continue
                }
                if forceQuit(identify(info)) { signalled += 1 }
            }
        }
        return signalled
    }

    private func allPIDs() -> [pid_t] {
        let estimate = proc_listallpids(nil, 0)
        guard estimate > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(estimate) + 64)
        let count = pids.withUnsafeMutableBytes { buffer in
            proc_listallpids(buffer.baseAddress, Int32(buffer.count))
        }
        return Array(pids.prefix(Int(max(0, count))))
    }

    private func ownedProcess(_ pid: pid_t) -> proc_bsdinfo? {
        guard pid > 1, pid != getpid() else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size,
              info.pbi_uid == getuid(), info.pbi_ruid == getuid() else { return nil }
        return info
    }

    private func identify(_ info: proc_bsdinfo) -> ProcessIdentity {
        ProcessIdentity(
            pid: pid_t(info.pbi_pid),
            startSeconds: info.pbi_start_tvsec,
            startMicroseconds: info.pbi_start_tvusec
        )
    }

    private func isInBundle(_ pid: pid_t, prefixes: [String]) -> Bool {
        guard !prefixes.isEmpty else { return false }
        var path = [CChar](repeating: 0, count: Int(processPathBufferSize))
        guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { return false }
        let executable = String(cString: path)
        return prefixes.contains { executable.hasPrefix($0) }
    }

    private func forceQuit(_ target: ProcessIdentity) -> Bool {
        guard let current = ownedProcess(target.pid), identify(current) == target else { return false }
        if kill(target.pid, SIGKILL) == 0 { return true }
        if errno != ESRCH {
            logger.error("Could not terminate process \(target.pid): errno \(errno)")
        }
        return false
    }
}
