import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class ProxyStore {
    var isCoreRunning = false
    var isSystemProxyEnabled = false
    var hasMihomoBinary = false
    var currentMode: ProxyMode = .rule
    var traffic: TrafficSample = .zero
    var groups: [ProxyGroup] = []
    var statusMessage: String?
    var isTestingLatency = false
    var showLogs = false
    var expandedGroup: String? = "PROXY"

    private let processManager = MihomoProcessManager()
    private let systemProxy = SystemProxyManager()
    private let apiClient = MihomoAPIClient()
    private var trafficTask: Task<Void, Never>?

    var logs: [String] {
        processManager.logs
    }

    var configDirectoryURL: URL {
        processManager.configDirectory
    }

    init() {
        refreshEnvironment()
    }

    func refreshEnvironment() {
        hasMihomoBinary = processManager.findBinaryPath() != nil
        isSystemProxyEnabled = systemProxy.isProxyEnabled()
        Task {
            await syncFromRunningCore()
        }
    }

    func toggleCore() {
        if isCoreRunning {
            stopCore()
        } else {
            startCore()
        }
    }

    func startCore() {
        statusMessage = nil
        do {
            try processManager.start()
            isCoreRunning = true
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                await syncFromRunningCore()
                startTrafficStream()
            }
        } catch {
            statusMessage = error.localizedDescription
            isCoreRunning = false
        }
    }

    func stopCore() {
        trafficTask?.cancel()
        trafficTask = nil
        processManager.stop()
        isCoreRunning = false
        traffic = .zero

        if isSystemProxyEnabled {
            setSystemProxy(enabled: false)
        }
    }

    func toggleSystemProxy() {
        setSystemProxy(enabled: !isSystemProxyEnabled)
    }

    func setSystemProxy(enabled: Bool) {
        do {
            try systemProxy.setProxy(enabled: enabled)
            isSystemProxyEnabled = enabled
            statusMessage = nil
        } catch {
            statusMessage = "系統代理切換失敗：\(error.localizedDescription)"
        }
    }

    func setMode(_ mode: ProxyMode) {
        let previous = currentMode
        currentMode = mode
        Task {
            do {
                try await apiClient.setMode(mode)
                statusMessage = nil
            } catch {
                currentMode = previous
                statusMessage = "切換模式失敗：\(error.localizedDescription)"
            }
        }
    }

    func selectNode(group: String, node: String) {
        Task {
            do {
                try await apiClient.selectProxy(group: group, node: node)
                if let index = groups.firstIndex(where: { $0.name == group }) {
                    groups[index].now = node
                }
                statusMessage = nil
            } catch {
                statusMessage = "切換節點失敗：\(error.localizedDescription)"
            }
        }
    }

    func testGroupDelays(groupName: String) {
        guard let group = groups.first(where: { $0.name == groupName }) else { return }
        isTestingLatency = true

        Task {
            defer { isTestingLatency = false }
            await withTaskGroup(of: (String, Int?).self) { taskGroup in
                for node in group.nodes where node.name != "DIRECT" && node.name != "REJECT" {
                    taskGroup.addTask {
                        let delay = try? await self.apiClient.testDelay(node: node.name)
                        return (node.name, delay)
                    }
                }

                var results: [String: Int?] = [:]
                for await (name, delay) in taskGroup {
                    results[name] = delay
                }

                if let gIdx = groups.firstIndex(where: { $0.name == groupName }) {
                    for nIdx in groups[gIdx].nodes.indices {
                        let nodeName = groups[gIdx].nodes[nIdx].name
                        if let measured = results[nodeName] {
                            groups[gIdx].nodes[nIdx].delay = measured
                        }
                    }
                }
            }
        }
    }

    func syncFromRunningCore() async {
        do {
            let config = try await apiClient.fetchConfig()
            if let mode = ProxyMode(rawValue: config.mode.lowercased()) {
                currentMode = mode
            }
            groups = try await apiClient.fetchProxyGroups()
            isCoreRunning = true
            startTrafficStream()
            statusMessage = nil
        } catch {
            if !processManager.isRunning {
                isCoreRunning = false
            }
        }
    }

    func openConfigFolder() {
        try? processManager.ensureDefaultConfig()
        NSWorkspace.shared.open(processManager.configDirectory)
    }

    func quitApp() {
        stopCore()
        NSApplication.shared.terminate(nil)
    }

    private func startTrafficStream() {
        trafficTask?.cancel()
        trafficTask = Task {
            let stream = await apiClient.streamTraffic()
            for await sample in stream {
                if Task.isCancelled { break }
                traffic = sample
            }
        }
    }
}
