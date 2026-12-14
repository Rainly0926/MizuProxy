import Foundation

@MainActor
final class MihomoProcessManager {
    private var process: Process?
    private(set) var logs: [String] = []

    let configDirectory: URL
    let configFileURL: URL

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.configDirectory = home.appendingPathComponent(".config/mizuproxy", isDirectory: true)
        self.configFileURL = configDirectory.appendingPathComponent("config.yaml")
    }

    var isRunning: Bool {
        process?.isRunning ?? false
    }

    func findBinaryPath() -> String? {
        let candidates = [
            "/opt/homebrew/bin/mihomo",
            "/usr/local/bin/mihomo",
            "/usr/bin/mihomo",
            Bundle.main.resourceURL?.appendingPathComponent("mihomo").path ?? "",
            configDirectory.appendingPathComponent("mihomo").path
        ]

        return candidates.first { path in
            !path.isEmpty && FileManager.default.isExecutableFile(atPath: path)
        }
    }

    func ensureDefaultConfig() throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: configDirectory.path) {
            try fm.createDirectory(at: configDirectory, withIntermediateDirectories: true)
        }
        if !fm.fileExists(atPath: configFileURL.path) {
            let starterConfig = """
            mixed-port: 7890
            allow-lan: false
            mode: rule
            log-level: info
            external-controller: 127.0.0.1:9090

            proxies: []

            proxy-groups:
              - name: PROXY
                type: select
                proxies:
                  - DIRECT

            rules:
              - MATCH,PROXY
            """
            try starterConfig.write(to: configFileURL, atomically: true, encoding: .utf8)
        }
    }

    func start() throws {
        guard !isRunning else { return }
        guard let binaryPath = findBinaryPath() else {
            throw NSError(
                domain: "MizuProxy",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "未找到 mihomo 核心，請先執行 brew install mihomo"]
            )
        }

        try ensureDefaultConfig()

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: binaryPath)
        proc.arguments = ["-d", configDirectory.path]

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let line = String(data: data, encoding: .utf8) else { return }
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            Task { @MainActor [weak self] in
                self?.appendLog(trimmed)
            }
        }

        proc.terminationHandler = { [weak self] _ in
            pipe.fileHandleForReading.readabilityHandler = nil
            Task { @MainActor [weak self] in
                self?.process = nil
            }
        }

        try proc.run()
        self.process = proc
        appendLog("[MizuProxy] mihomo started (\(binaryPath))")
    }

    func stop() {
        guard let proc = process, proc.isRunning else {
            process = nil
            return
        }
        proc.terminate()
        process = nil
        appendLog("[MizuProxy] mihomo stopped")
    }

    private func appendLog(_ text: String) {
        let lines = text.components(separatedBy: .newlines).filter { !$0.isEmpty }
        logs.append(contentsOf: lines)
        if logs.count > 120 {
            logs.removeFirst(logs.count - 120)
        }
    }
}
