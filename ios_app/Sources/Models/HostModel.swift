import Foundation

struct HostModel: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var name: String
    var ip: String
    var port: Int
    var token: String

    init(
        id: String = UUID().uuidString,
        name: String,
        ip: String,
        port: Int = 8765,
        token: String = ""
    ) {
        self.id = id
        self.name = name
        self.ip = ip
        self.port = port
        self.token = token
    }

    enum CodingKeys: String, CodingKey {
        case id, name, ip, port, token
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedIp = (try? container.decode(String.self, forKey: .ip)) ?? ""
        let decodedName = (try? container.decode(String.self, forKey: .name)) ?? decodedIp
        self.id = (try? container.decode(String.self, forKey: .id)) ?? UUID().uuidString
        self.name = decodedName.isEmpty ? decodedIp : decodedName
        self.ip = decodedIp
        self.port = (try? container.decode(Int.self, forKey: .port)) ?? 8765
        self.token = (try? container.decode(String.self, forKey: .token)) ?? ""
    }

    var cleanIp: String {
        var clean = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.lowercased().hasPrefix("http://") {
            clean = String(clean.dropFirst(7))
        } else if clean.lowercased().hasPrefix("https://") {
            clean = String(clean.dropFirst(8))
        }
        if let slashIndex = clean.firstIndex(of: "/") {
            clean = String(clean[..<slashIndex])
        }
        return clean
    }

    var endpointUrl: String {
        "http://\(cleanIp):\(port)"
    }
}

struct HostRuntimeState: Equatable, Sendable {
    var isOnline: Bool = false
    var isLoading: Bool = false
    var errorMessage: String? = nil
    var metrics: MetricsModel? = nil
    var lastUpdated: Date? = nil
}

struct ToastBanner: Equatable, Identifiable {
    enum Kind {
        case info
        case success
        case error
    }

    let id = UUID()
    let message: String
    let symbolName: String
    let kind: Kind
}
