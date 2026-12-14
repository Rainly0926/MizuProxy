import Foundation

enum MihomoAPIError: LocalizedError {
    case invalidURL
    case httpError(Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "無效的 Mihomo API 位址"
        case .httpError(let code):
            return "Mihomo API 錯誤（HTTP \(code)）"
        }
    }
}

actor MihomoAPIClient {
    private let baseURL: String
    private let session: URLSession

    init(baseURL: String = "http://127.0.0.1:9090") {
        self.baseURL = baseURL
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6
        self.session = URLSession(configuration: config)
    }

    func fetchConfig() async throws -> MihomoConfigResponse {
        let data = try await request(path: "/configs", method: "GET")
        return try JSONDecoder().decode(MihomoConfigResponse.self, from: data)
    }

    func setMode(_ mode: ProxyMode) async throws {
        let body = try JSONEncoder().encode(MihomoConfigPatch(mode: mode.rawValue))
        _ = try await request(path: "/configs", method: "PATCH", body: body)
    }

    func fetchProxyGroups() async throws -> [ProxyGroup] {
        let data = try await request(path: "/proxies", method: "GET")
        let decoded = try JSONDecoder().decode(RawProxiesResponse.self, from: data)
        let rawMap = decoded.proxies

        let groupTypes: Set<String> = ["Selector", "URLTest", "Fallback", "LoadBalance"]
        var groups: [ProxyGroup] = []

        for (name, item) in rawMap {
            guard groupTypes.contains(item.type), let allNames = item.all else { continue }
            let nodes = allNames.map { nodeName -> ProxyNode in
                let rawNode = rawMap[nodeName]
                let latestDelay = rawNode?.history?.last?.delay
                return ProxyNode(
                    name: nodeName,
                    type: rawNode?.type ?? "Unknown",
                    delay: (latestDelay ?? 0) > 0 ? latestDelay : nil
                )
            }
            groups.append(ProxyGroup(
                id: name,
                name: name,
                type: item.type,
                now: item.now ?? nodes.first?.name ?? "DIRECT",
                nodes: nodes
            ))
        }

        return groups.sorted { lhs, rhs in
            if lhs.name == "PROXY" { return true }
            if rhs.name == "PROXY" { return false }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    func selectProxy(group: String, node: String) async throws {
        let encodedGroup = group.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? group
        let body = try JSONEncoder().encode(["name": node])
        _ = try await request(path: "/proxies/\(encodedGroup)", method: "PUT", body: body)
    }

    func testDelay(node: String, testURL: String = "https://www.gstatic.com/generate_204", timeout: Int = 5000) async throws -> Int {
        let encodedNode = node.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? node
        var components = URLComponents(string: "\(baseURL)/proxies/\(encodedNode)/delay")
        components?.queryItems = [
            URLQueryItem(name: "url", value: testURL),
            URLQueryItem(name: "timeout", value: String(timeout))
        ]
        guard let url = components?.url else { throw MihomoAPIError.invalidURL }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw MihomoAPIError.httpError(http.statusCode)
        }
        let result = try JSONDecoder().decode(DelayResponse.self, from: data)
        return result.delay
    }

    func streamTraffic() -> AsyncStream<TrafficSample> {
        AsyncStream { continuation in
            let task = Task {
                guard let url = URL(string: "\(baseURL)/traffic") else {
                    continuation.finish()
                    return
                }
                do {
                    let (bytes, _) = try await session.bytes(from: url)
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        if let data = line.data(using: .utf8),
                           let sample = try? JSONDecoder().decode(TrafficSample.self, from: data) {
                            continuation.yield(sample)
                        }
                    }
                } catch {
                    // Stream ended or core stopped
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func request(path: String, method: String, body: Data? = nil) async throws -> Data {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            throw MihomoAPIError.invalidURL
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.httpBody = body
        if body != nil {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw MihomoAPIError.httpError(http.statusCode)
        }
        return data
    }
}
