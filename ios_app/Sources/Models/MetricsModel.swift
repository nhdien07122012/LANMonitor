import Foundation

struct GpuMetric: Codable, Equatable, Hashable, Sendable, Identifiable {
    var id: String { "\(name)-\(load)-\(memoryTotal)" }
    let name: String
    let load: Double
    let memoryUsed: Double
    let memoryTotal: Double
    let temperature: Double
    let memoryIsMegabytes: Bool

    init(
        name: String = "GPU",
        load: Double = 0,
        memoryUsed: Double = 0,
        memoryTotal: Double = 0,
        temperature: Double = 0,
        memoryIsMegabytes: Bool = true
    ) {
        self.name = name
        self.load = load
        self.memoryUsed = memoryUsed
        self.memoryTotal = memoryTotal
        self.temperature = temperature
        self.memoryIsMegabytes = memoryIsMegabytes
    }

    enum CodingKeys: String, CodingKey {
        case name
        case load, util
        case memoryUsed = "memory_used"
        case memUsedMb = "mem_used_mb"
        case memoryTotal = "memory_total"
        case memTotalMb = "mem_total_mb"
        case temperature
        case tempC = "temp_c"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = (try? container.decode(String.self, forKey: .name)) ?? "GPU"
        self.load = Self.decodeNumber(in: container, keys: [.util, .load]) ?? 0

        if let usedMb = Self.decodeNumber(in: container, keys: [.memUsedMb]),
           let totalMb = Self.decodeNumber(in: container, keys: [.memTotalMb]) {
            self.memoryUsed = usedMb
            self.memoryTotal = totalMb
            self.memoryIsMegabytes = true
        } else {
            self.memoryUsed = Self.decodeNumber(in: container, keys: [.memoryUsed, .memUsedMb]) ?? 0
            self.memoryTotal = Self.decodeNumber(in: container, keys: [.memoryTotal, .memTotalMb]) ?? 0
            self.memoryIsMegabytes = self.memoryTotal > 128
        }

        self.temperature = Self.decodeNumber(in: container, keys: [.tempC, .temperature]) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(load, forKey: .load)
        try container.encode(memoryUsed, forKey: .memoryUsed)
        try container.encode(memoryTotal, forKey: .memoryTotal)
        try container.encode(temperature, forKey: .temperature)
    }

    var formattedVRAM: String {
        guard memoryTotal > 0 else { return "--" }
        if memoryIsMegabytes {
            if memoryTotal >= 1024 {
                return String(format: "%.1f / %.1f GB", memoryUsed / 1024.0, memoryTotal / 1024.0)
            }
            return "\(Int(memoryUsed)) / \(Int(memoryTotal)) MB"
        }
        return String(format: "%.1f / %.1f GB", memoryUsed, memoryTotal)
    }

    private static func decodeNumber(
        in container: KeyedDecodingContainer<CodingKeys>,
        keys: [CodingKeys]
    ) -> Double? {
        for key in keys {
            if let value = try? container.decode(Double.self, forKey: key) {
                return value
            }
            if let intValue = try? container.decode(Int.self, forKey: key) {
                return Double(intValue)
            }
        }
        return nil
    }
}

struct MetricsModel: Codable, Equatable, Hashable, Sendable {
    let cpuPercent: Double
    let cpuCount: Int
    let ramPercent: Double
    let ramUsedGb: Double
    let ramTotalGb: Double
    let diskPercent: Double
    let diskFreeGb: Double
    let downloadBps: Double
    let uploadBps: Double
    let uptimeSec: Double
    let hostname: String
    let ip: String
    let tailscaleIp: String
    let gpus: [GpuMetric]

    enum CodingKeys: String, CodingKey {
        case cpuPercent = "cpu_percent"
        case cpuCount = "cpu_count"
        case ramPercent = "ram_percent"
        case ramUsedGb = "ram_used_gb"
        case ramTotalGb = "ram_total_gb"
        case diskPercent = "disk_percent"
        case diskFreeGb = "disk_free_gb"
        case downloadBps = "download_bps"
        case uploadBps = "upload_bps"
        case uptimeSec = "uptime_sec"
        case hostname
        case ip
        case tailscaleIp = "tailscale_ip"
        case gpus = "gpu"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.cpuPercent = Self.decodeNumber(in: container, key: .cpuPercent) ?? 0
        self.cpuCount = (try? container.decode(Int.self, forKey: .cpuCount)) ?? 1
        self.ramPercent = Self.decodeNumber(in: container, key: .ramPercent) ?? 0
        self.ramUsedGb = Self.decodeNumber(in: container, key: .ramUsedGb) ?? 0
        self.ramTotalGb = Self.decodeNumber(in: container, key: .ramTotalGb) ?? 0
        self.diskPercent = Self.decodeNumber(in: container, key: .diskPercent) ?? 0
        self.diskFreeGb = Self.decodeNumber(in: container, key: .diskFreeGb) ?? 0
        self.downloadBps = Self.decodeNumber(in: container, key: .downloadBps) ?? 0
        self.uploadBps = Self.decodeNumber(in: container, key: .uploadBps) ?? 0
        self.uptimeSec = Self.decodeNumber(in: container, key: .uptimeSec) ?? 0
        self.hostname = (try? container.decode(String.self, forKey: .hostname)) ?? ""
        self.ip = (try? container.decode(String.self, forKey: .ip)) ?? ""
        self.tailscaleIp = (try? container.decode(String.self, forKey: .tailscaleIp)) ?? ""
        self.gpus = (try? container.decode([GpuMetric].self, forKey: .gpus)) ?? []
    }

    var formattedUptime: String {
        let totalSeconds = max(0, Int(uptimeSec))
        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        if days > 0 {
            return "\(days)d \(hours)h"
        }
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    static func formatSpeed(_ bps: Double) -> String {
        if bps < 0.5 { return "0 B/s" }
        if bps < 1024 { return "\(Int(bps)) B/s" }
        if bps < 1024 * 1024 { return String(format: "%.1f KB/s", bps / 1024) }
        return String(format: "%.1f MB/s", bps / (1024 * 1024))
    }

    private static func decodeNumber(
        in container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> Double? {
        if let value = try? container.decode(Double.self, forKey: key) {
            return value
        }
        if let intValue = try? container.decode(Int.self, forKey: key) {
            return Double(intValue)
        }
        return nil
    }
}
