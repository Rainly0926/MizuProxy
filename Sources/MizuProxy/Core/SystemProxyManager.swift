import Foundation

enum SystemProxyError: LocalizedError {
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .commandFailed(let message):
            return message
        }
    }
}

struct SystemProxyManager: Sendable {
    private let networkSetupPath = "/usr/sbin/networksetup"

    func activeNetworkServices() throws -> [String] {
        let output = try runNetworkSetup(["-listallnetworkservices"])
        let lines = output
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("An asterisk") && !$0.hasPrefix("*") }

        let preferred = lines.filter {
            $0.localizedCaseInsensitiveContains("Wi-Fi")
                || $0.localizedCaseInsensitiveContains("Ethernet")
                || $0.localizedCaseInsensitiveContains("USB")
                || $0.localizedCaseInsensitiveContains("Thunderbolt")
        }
        return preferred.isEmpty ? lines : preferred
    }

    func setProxy(enabled: Bool, host: String = "127.0.0.1", port: Int = 7890) throws {
        let services = try activeNetworkServices()
        let portString = String(port)

        for service in services {
            if enabled {
                _ = try runNetworkSetup(["-setwebproxy", service, host, portString])
                _ = try runNetworkSetup(["-setsecurewebproxy", service, host, portString])
                _ = try runNetworkSetup(["-setsocksfirewallproxy", service, host, portString])
                _ = try runNetworkSetup(["-setwebproxystate", service, "on"])
                _ = try runNetworkSetup(["-setsecurewebproxystate", service, "on"])
                _ = try runNetworkSetup(["-setsocksfirewallproxystate", service, "on"])
            } else {
                _ = try runNetworkSetup(["-setwebproxystate", service, "off"])
                _ = try runNetworkSetup(["-setsecurewebproxystate", service, "off"])
                _ = try runNetworkSetup(["-setsocksfirewallproxystate", service, "off"])
            }
        }
    }

    func isProxyEnabled() -> Bool {
        guard let services = try? activeNetworkServices(), let first = services.first else {
            return false
        }
        guard let output = try? runNetworkSetup(["-getwebproxy", first]) else {
            return false
        }
        return output.contains("Enabled: Yes")
    }

    private func runNetworkSetup(_ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: networkSetupPath)
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()
        process.waitUntilExit()

        let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

        if process.terminationStatus != 0 {
            let errText = String(data: errData, encoding: .utf8) ?? "networksetup failed"
            throw SystemProxyError.commandFailed(errText.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        return String(data: outData, encoding: .utf8) ?? ""
    }
}
