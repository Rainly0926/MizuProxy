import Foundation

enum ProxyMode: String, CaseIterable, Identifiable, Sendable {
    case rule
    case global
    case direct

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rule: return "規則"
        case .global: return "全局"
        case .direct: return "直連"
        }
    }
}

struct TrafficSample: Sendable, Codable {
    let up: Int64
    let down: Int64

    static let zero = TrafficSample(up: 0, down: 0)
}

struct ProxyDelayHistory: Sendable, Codable {
    let time: String?
    let delay: Int
}

struct RawProxyItem: Sendable, Codable {
    let name: String
    let type: String
    let now: String?
    let all: [String]?
    let history: [ProxyDelayHistory]?
    let udp: Bool?
}

struct RawProxiesResponse: Sendable, Codable {
    let proxies: [String: RawProxyItem]
}

struct ProxyNode: Identifiable, Sendable, Hashable {
    let id: String
    let name: String
    let type: String
    var delay: Int?

    init(name: String, type: String, delay: Int? = nil) {
        self.id = name
        self.name = name
        self.type = type
        self.delay = delay
    }
}

struct ProxyGroup: Identifiable, Sendable {
    let id: String
    let name: String
    let type: String
    var now: String
    var nodes: [ProxyNode]
}

struct DelayResponse: Sendable, Codable {
    let delay: Int
}

struct MihomoConfigPatch: Sendable, Codable {
    let mode: String
}

struct MihomoConfigResponse: Sendable, Codable {
    let mode: String
    let mixedPort: Int?

    enum CodingKeys: String, CodingKey {
        case mode
        case mixedPort = "mixed-port"
    }
}
