import Foundation
import Network

final class InternetMonitor {
    private let pathMonitor = NWPathMonitor()
    private let shouldProbe: () -> Bool
    private let onLoss: () -> Void
    private let probe: () async -> Bool
    private var pathAvailable: Bool?
    private var noPathConfirmation: DispatchWorkItem?
    private var activeProbe: Task<Void, Never>?
    private var timer: Timer?
    private var failedProbes = 0

    init(
        shouldProbe: @escaping () -> Bool,
        onLoss: @escaping () -> Void,
        probe: @escaping () async -> Bool = InternetProbe().isReachable
    ) {
        self.shouldProbe = shouldProbe
        self.onLoss = onLoss
        self.probe = probe
    }

    func start() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            self?.pathChanged(available: path.status == .satisfied)
        }
        pathMonitor.start(queue: .main)
        let timer = Timer(timeInterval: 8, repeats: true) { [weak self] _ in self?.checkNow() }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func checkNow() {
        guard pathAvailable == true, activeProbe == nil else { return }
        guard shouldProbe() else {
            failedProbes = 0
            return
        }
        let probe = self.probe
        activeProbe = Task { @MainActor [weak self] in
            let reachable = await probe()
            guard !Task.isCancelled, let self else { return }
            self.activeProbe = nil
            if reachable {
                self.failedProbes = 0
            } else {
                self.failedProbes += 1
                if self.failedProbes == 2 {
                    self.failedProbes = 0
                    self.onLoss()
                }
            }
        }
    }

    private func pathChanged(available: Bool) {
        guard available != pathAvailable else { return }
        pathAvailable = available
        noPathConfirmation?.cancel()
        noPathConfirmation = nil
        activeProbe?.cancel()
        activeProbe = nil
        failedProbes = 0

        if available {
            checkNow()
        } else {
            let confirmation = DispatchWorkItem { [weak self] in
                guard let self, self.pathAvailable == false else { return }
                self.noPathConfirmation = nil
                self.onLoss()
            }
            noPathConfirmation = confirmation
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: confirmation)
        }
    }

    deinit {
        timer?.invalidate()
        noPathConfirmation?.cancel()
        activeProbe?.cancel()
        pathMonitor.cancel()
    }
}

struct InternetProbe {
    private let session: URLSession

    init() {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 4
        settings.timeoutIntervalForResource = 5
        settings.waitsForConnectivity = false
        settings.httpShouldSetCookies = false
        settings.urlCache = nil
        session = URLSession(configuration: settings)
    }

    func isReachable() async -> Bool {
        await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                await request("https://www.google.com/generate_204") { data, status in
                    status == 204 && data.isEmpty
                }
            }
            group.addTask {
                await request("https://captive.apple.com/hotspot-detect.html") { data, status in
                    status == 200 && String(decoding: data, as: UTF8.self).contains("<TITLE>Success</TITLE>")
                }
            }
            for await succeeded in group where succeeded {
                group.cancelAll()
                return true
            }
            return false
        }
    }

    private func request(_ address: String, accepts: (Data, Int) -> Bool) async -> Bool {
        guard let url = URL(string: address) else { return false }
        do {
            let (body, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.url == url else { return false }
            return accepts(body, http.statusCode)
        } catch {
            return false
        }
    }
}
