import Foundation

enum LanMonitorError: LocalizedError {
    case invalidURL
    case unauthorized
    case httpStatus(Int)
    case emptyPayload

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Địa chỉ IP hoặc cổng không hợp lệ."
        case .unauthorized:
            return "Sai mã Token xác thực (401)."
        case .httpStatus(let code):
            return "Máy chủ trả về lỗi HTTP \(code)."
        case .emptyPayload:
            return "Phản hồi từ máy chủ rỗng."
        }
    }
}

enum LanMonitorAPI {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6.0
        config.timeoutIntervalForResource = 8.0
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: config)
    }()

    static func fetchMetrics(for host: HostModel, globalToken: String) async throws -> MetricsModel {
        guard let url = URL(string: "\(host.endpointUrl)/metrics") else {
            throw LanMonitorError.invalidURL
        }

        let effectiveToken = host.token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? globalToken
            : host.token

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 6.0)
        request.httpMethod = "GET"
        request.setValue(effectiveToken, forHTTPHeaderField: "X-LAN-Monitor-Token")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("keep-alive", forHTTPHeaderField: "Connection")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LanMonitorError.emptyPayload
        }

        if http.statusCode == 200 {
            let decoder = JSONDecoder()
            return try decoder.decode(MetricsModel.self, from: data)
        } else if http.statusCode == 401 {
            throw LanMonitorError.unauthorized
        } else {
            throw LanMonitorError.httpStatus(http.statusCode)
        }
    }

    static func sendControl(
        for host: HostModel,
        globalToken: String,
        action: String,
        appPath: String? = nil,
        urlString: String? = nil
    ) async throws -> Bool {
        guard let url = URL(string: "\(host.endpointUrl)/control") else {
            throw LanMonitorError.invalidURL
        }

        let effectiveToken = host.token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? globalToken
            : host.token

        var payload: [String: String] = ["action": action]
        if let appPath, !appPath.isEmpty {
            payload["app_path"] = appPath
        }
        if let urlString, !urlString.isEmpty {
            payload["url"] = urlString
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 8.0)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(effectiveToken, forHTTPHeaderField: "X-LAN-Monitor-Token")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            return false
        }
        if http.statusCode == 401 {
            throw LanMonitorError.unauthorized
        }
        return http.statusCode == 200
    }

    static func fetchRemoteConfig(from urlString: String) async throws -> String {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            throw LanMonitorError.invalidURL
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 10.0)
        request.httpMethod = "GET"
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        request.setValue("application/json, text/plain", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LanMonitorError.emptyPayload
        }
        guard (200...299).contains(http.statusCode) else {
            throw LanMonitorError.httpStatus(http.statusCode)
        }
        guard let text = String(data: data, encoding: .utf8),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw LanMonitorError.emptyPayload
        }
        return text
    }

    static func formatError(_ error: Error) -> String {
        if let lanError = error as? LanMonitorError {
            return lanError.localizedDescription
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut:
                return "Quá thời gian chờ (6s). Kiểm tra Tailscale hoặc Agent trên máy đích."
            case .cannotConnectToHost, .networkConnectionLost:
                return "Không kết nối được cổng 8765. Agent chưa bật hoặc tường lửa chặn."
            case .notConnectedToInternet, .dataNotAllowed:
                return "Thiết bị iOS chưa có kết nối mạng."
            case .cannotFindHost, .dnsLookupFailed:
                return "Không tìm thấy địa chỉ máy chủ."
            default:
                return urlError.localizedDescription
            }
        }
        if error is DecodingError {
            return "Dữ liệu Agent trả về không đúng định dạng JSON."
        }
        return error.localizedDescription
    }
}
