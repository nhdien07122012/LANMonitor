import Foundation
import SwiftUI

@MainActor
final class MonitorStore: ObservableObject {
    static let defaultConfigSyncUrl =
        "https://gist.githubusercontent.com/nhdien07122012/f540d4882c4c87e2dc799975faa57a03/raw/dashboard_config.json"

    static let supportedIntervals = [1, 2, 5, 10]

    private static let legacyMockNames: Set<String> = [
        "Máy cơ quan", "Talescale-Máy", "MyPC-Tailscale", "Server-LAN"
    ]
    private static let legacyMockIps: Set<String> = ["192.168.1.10", "100.100.100.100"]
    private static let legacyMockIds: Set<String> = ["1", "2", "host_lan"]

    private enum Keys {
        static let migratedFromFlutter = "lm_migrated_from_flutter_v1"
        static let globalToken = "lm_global_token"
        static let refreshInterval = "lm_refresh_interval"
        static let isAutoRefresh = "lm_is_auto_refresh"
        static let hideOffline = "lm_hide_offline"
        static let configSyncUrl = "lm_config_sync_url"
        static let autoSyncOnlineConfig = "lm_auto_sync_online_config"
        static let hostsList = "lm_hosts_list"
        static let customApps = "lm_custom_apps"
        static let customLinks = "lm_custom_links"
        static let extraConfig = "lm_extra_config"

        static let flutterPrefix = "flutter."
    }

    @Published var hosts: [HostModel] = []
    @Published var hostStates: [String: HostRuntimeState] = [:]
    @Published var globalToken: String = "LANMONITOR-CHANGE-ME"
    @Published var refreshInterval: Int = 2
    @Published var isAutoRefresh: Bool = true
    @Published var hideOffline: Bool = false
    @Published var configSyncUrl: String = MonitorStore.defaultConfigSyncUrl
    @Published var autoSyncOnlineConfig: Bool = true
    @Published var customApps: [String: String] = [
        "Chrome": "chrome.exe",
        "Notepad": "notepad.exe",
        "Task Manager": "taskmgr.exe",
        "Explorer": "explorer.exe"
    ]
    @Published var customLinks: [String: String] = [
        "Google": "https://google.com",
        "YouTube": "https://youtube.com",
        "GitHub": "https://github.com"
    ]

    @Published var isSyncing: Bool = false
    @Published var isRefreshing: Bool = false
    @Published var isManualRefreshing: Bool = false
    @Published var lastSyncStatus: String = ""
    @Published var toastBanner: ToastBanner? = nil

    private var extraConfig: [String: Any] = [
        "theme": "dark",
        "notify_offline": true,
        "minimal_style": "digital_pill",
        "minimal_layout": "vertical"
    ]

    private var isPolling = false
    private var hasStartedLifecycle = false
    private var pollingTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    init() {
        loadPersistedState()
    }

    deinit {
        pollingTask?.cancel()
        toastTask?.cancel()
    }

    // MARK: - Computed Metrics

    var onlineCount: Int {
        hosts.filter { hostStates[$0.id]?.isOnline == true }.count
    }

    var offlineCount: Int {
        max(0, hosts.count - onlineCount)
    }

    var visibleHosts: [HostModel] {
        if hideOffline {
            return hosts.filter { hostStates[$0.id]?.isOnline == true }
        }
        return hosts
    }

    var hiddenOfflineCount: Int {
        max(0, hosts.count - visibleHosts.count)
    }

    var sortedApps: [(name: String, path: String)] {
        customApps
            .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
            .map { (name: $0.key, path: $0.value) }
    }

    var sortedLinks: [(name: String, url: String)] {
        customLinks
            .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
            .map { (name: $0.key, url: $0.value) }
    }

    func state(for hostId: String) -> HostRuntimeState {
        hostStates[hostId] ?? HostRuntimeState()
    }

    // MARK: - Lifecycle & Polling

    func startIfNeeded() {
        guard !hasStartedLifecycle else { return }
        hasStartedLifecycle = true
        Task {
            await refreshAll()
            if autoSyncOnlineConfig && !configSyncUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                _ = await syncConfigFromUrl(nil, silent: true)
            }
            restartPollingTimer()
        }
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            if hasStartedLifecycle {
                Task { await refreshAll() }
                restartPollingTimer()
            } else {
                startIfNeeded()
            }
        case .background:
            pollingTask?.cancel()
            pollingTask = nil
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    func restartPollingTimer() {
        pollingTask?.cancel()
        pollingTask = nil
        guard isAutoRefresh else { return }

        let intervalSeconds = max(1, refreshInterval)
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(intervalSeconds))
                if Task.isCancelled { break }
                await self?.refreshAll()
            }
        }
    }

    func refreshAll(showToastOnFinish: Bool = false) async {
        guard !isPolling else {
            if showToastOnFinish {
                showToast("Đang cập nhật thông số...", kind: .info, symbolName: "arrow.clockwise")
            }
            return
        }
        isPolling = true
        isRefreshing = true
        if showToastOnFinish {
            isManualRefreshing = true
        }
        defer {
            isPolling = false
            isRefreshing = false
            isManualRefreshing = false
        }

        let snapshot = hosts
        let token = globalToken

        if snapshot.isEmpty {
            if showToastOnFinish {
                showToast("Chưa có máy tính nào trong danh sách.", kind: .info, symbolName: "info.circle.fill")
            }
            return
        }

        await withTaskGroup(of: (String, HostRuntimeState).self) { group in
            for host in snapshot {
                group.addTask {
                    do {
                        let metrics = try await LanMonitorAPI.fetchMetrics(for: host, globalToken: token)
                        return (
                            host.id,
                            HostRuntimeState(
                                isOnline: true,
                                isLoading: false,
                                errorMessage: nil,
                                metrics: metrics,
                                lastUpdated: Date()
                            )
                        )
                    } catch {
                        return (
                            host.id,
                            HostRuntimeState(
                                isOnline: false,
                                isLoading: false,
                                errorMessage: LanMonitorAPI.formatError(error),
                                metrics: nil,
                                lastUpdated: Date()
                            )
                        )
                    }
                }
            }

            for await (id, newState) in group {
                if hosts.contains(where: { $0.id == id }) {
                    hostStates[id] = newState
                }
            }
        }

        if showToastOnFinish {
            showToast(
                "Đã cập nhật \(onlineCount)/\(hosts.count) máy trực tuyến.",
                kind: .success,
                symbolName: "checkmark.circle.fill"
            )
        }
    }

    func refreshHost(_ host: HostModel) async {
        let token = globalToken
        var current = state(for: host.id)
        current.isLoading = true
        hostStates[host.id] = current

        do {
            let metrics = try await LanMonitorAPI.fetchMetrics(for: host, globalToken: token)
            hostStates[host.id] = HostRuntimeState(
                isOnline: true,
                isLoading: false,
                errorMessage: nil,
                metrics: metrics,
                lastUpdated: Date()
            )
        } catch {
            hostStates[host.id] = HostRuntimeState(
                isOnline: false,
                isLoading: false,
                errorMessage: LanMonitorAPI.formatError(error),
                metrics: nil,
                lastUpdated: Date()
            )
        }
    }

    // MARK: - Host Management

    func addHost(name: String, ip: String, port: Int = 8765, token: String = "") {
        let cleanIp = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanIp.isEmpty else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let host = HostModel(
            name: trimmedName.isEmpty ? cleanIp : trimmedName,
            ip: cleanIp,
            port: port,
            token: token.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        hosts.append(host)
        persistHosts()
        showToast("Đã thêm \(host.name).", kind: .success, symbolName: "plus.circle.fill")
        Task { await refreshHost(host) }
    }

    func deleteHost(id: String) {
        let removedName = hosts.first(where: { $0.id == id })?.name
        hosts.removeAll { $0.id == id }
        hostStates.removeValue(forKey: id)
        persistHosts()
        if let removedName {
            showToast("Đã xóa \(removedName).", kind: .info, symbolName: "trash.fill")
        }
    }

    @discardableResult
    func clearMockHosts() -> Int {
        let beforeCount = hosts.count
        let filtered = hosts.filter { !Self.isLegacyMockHost($0) }
        let removed = beforeCount - filtered.count
        if removed > 0 {
            let validIds = Set(filtered.map(\.id))
            hosts = filtered
            hostStates = hostStates.filter { validIds.contains($0.key) }
            persistHosts()
        }
        if removed > 0 {
            showToast("Đã dọn dẹp \(removed) máy mẫu cũ.", kind: .success, symbolName: "sparkles")
        } else {
            showToast("Không tìm thấy máy mẫu cũ nào.", kind: .info, symbolName: "checkmark.seal")
        }
        return removed
    }

    func toggleHideOffline() {
        hideOffline.toggle()
        UserDefaults.standard.set(hideOffline, forKey: Keys.hideOffline)
        showToast(
            hideOffline ? "Đang ẩn các máy ngắt kết nối." : "Đang hiển thị tất cả máy.",
            kind: .info,
            symbolName: hideOffline ? "eye.slash.fill" : "eye.fill"
        )
    }

    func setHideOffline(_ enabled: Bool) {
        hideOffline = enabled
        UserDefaults.standard.set(hideOffline, forKey: Keys.hideOffline)
    }

    // MARK: - Settings

    func updateSettings(
        token: String? = nil,
        interval: Int? = nil,
        autoRefresh: Bool? = nil,
        syncUrl: String? = nil,
        autoSync: Bool? = nil
    ) {
        let defaults = UserDefaults.standard
        if let token {
            let cleaned = token.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                globalToken = cleaned
                defaults.set(cleaned, forKey: Keys.globalToken)
            }
        }
        if let interval, Self.supportedIntervals.contains(interval) {
            refreshInterval = interval
            defaults.set(interval, forKey: Keys.refreshInterval)
            restartPollingTimer()
        }
        if let autoRefresh {
            isAutoRefresh = autoRefresh
            defaults.set(autoRefresh, forKey: Keys.isAutoRefresh)
            restartPollingTimer()
        }
        if let syncUrl {
            configSyncUrl = syncUrl.trimmingCharacters(in: .whitespacesAndNewlines)
            defaults.set(configSyncUrl, forKey: Keys.configSyncUrl)
        }
        if let autoSync {
            autoSyncOnlineConfig = autoSync
            defaults.set(autoSync, forKey: Keys.autoSyncOnlineConfig)
        }
    }

    // MARK: - Controls

    func sendControl(
        for host: HostModel,
        action: String,
        appPath: String? = nil,
        urlString: String? = nil
    ) async -> Bool {
        do {
            let ok = try await LanMonitorAPI.sendControl(
                for: host,
                globalToken: globalToken,
                action: action,
                appPath: appPath,
                urlString: urlString
            )
            if ok {
                showToast("Đã gửi lệnh thành công tới \(host.name).", kind: .success, symbolName: "checkmark.circle.fill")
            } else {
                showToast("Máy \(host.name) từ chối thực thi lệnh.", kind: .error, symbolName: "exclamationmark.triangle.fill")
            }
            return ok
        } catch {
            showToast(LanMonitorAPI.formatError(error), kind: .error, symbolName: "wifi.exclamationmark")
            return false
        }
    }

    func addCustomApp(name: String, path: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedPath.isEmpty else { return }
        customApps[trimmedName] = trimmedPath
        persistDictionaries()
        showToast("Đã thêm ứng dụng \(trimmedName).", kind: .success, symbolName: "app.badge.checkmark")
    }

    func removeCustomApp(name: String) {
        customApps.removeValue(forKey: name)
        persistDictionaries()
        showToast("Đã xóa ứng dụng \(name).", kind: .info, symbolName: "trash")
    }

    func addCustomLink(name: String, url: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var trimmedUrl = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedUrl.isEmpty else { return }
        if !trimmedUrl.lowercased().hasPrefix("http://") && !trimmedUrl.lowercased().hasPrefix("https://") {
            trimmedUrl = "https://\(trimmedUrl)"
        }
        customLinks[trimmedName] = trimmedUrl
        persistDictionaries()
        showToast("Đã thêm liên kết \(trimmedName).", kind: .success, symbolName: "link.badge.plus")
    }

    func removeCustomLink(name: String) {
        customLinks.removeValue(forKey: name)
        persistDictionaries()
        showToast("Đã xóa liên kết \(name).", kind: .info, symbolName: "trash")
    }

    // MARK: - Config Sync / Import / Export

    @discardableResult
    func syncConfigFromUrl(_ urlString: String? = nil, silent: Bool = false) async -> (success: Bool, message: String) {
        let targetUrl = (urlString ?? configSyncUrl).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !targetUrl.isEmpty else {
            return (false, "Chưa nhập đường dẫn JSON cấu hình.")
        }

        if let provided = urlString {
            configSyncUrl = provided.trimmingCharacters(in: .whitespacesAndNewlines)
            UserDefaults.standard.set(configSyncUrl, forKey: Keys.configSyncUrl)
        }

        isSyncing = true
        defer { isSyncing = false }

        do {
            let body = try await LanMonitorAPI.fetchRemoteConfig(from: targetUrl)
            let result = importConfigJson(body, showToastOnResult: !silent)
            if result.success {
                lastSyncStatus = Self.formattedNowString()
                await refreshAll()
            }
            return result
        } catch {
            let msg = "Lỗi đồng bộ: \(LanMonitorAPI.formatError(error))"
            if !silent {
                showToast(msg, kind: .error, symbolName: "arrow.triangle.2.circlepath.circle")
            }
            return (false, msg)
        }
    }

    @discardableResult
    func importConfigJson(_ jsonString: String, showToastOnResult: Bool = true) -> (success: Bool, message: String) {
        guard let data = jsonString.data(using: .utf8),
              let rawObject = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = rawObject as? [String: Any] else {
            let msg = "Nội dung không đúng chuẩn JSON dashboard_config.json."
            if showToastOnResult {
                showToast(msg, kind: .error, symbolName: "exclamationmark.triangle.fill")
            }
            return (false, msg)
        }

        let defaults = UserDefaults.standard

        if let token = dict["token"] as? String {
            let cleaned = token.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                globalToken = cleaned
                defaults.set(cleaned, forKey: Keys.globalToken)
            }
        }

        if let hideOfflineVal = dict["hide_offline"] as? Bool {
            hideOffline = hideOfflineVal
            defaults.set(hideOfflineVal, forKey: Keys.hideOffline)
        }

        for key in ["theme", "notify_offline", "minimal_style", "minimal_layout"] {
            if let value = dict[key] {
                extraConfig[key] = value
            }
        }
        persistExtraConfig()

        var importedHostsCount = 0
        if let rawHosts = dict["hosts"] as? [[String: Any]] {
            var newHosts: [HostModel] = []
            var seenIps = Set<String>()
            for (index, item) in rawHosts.enumerated() {
                let rawIp = (item["ip"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawIp.isEmpty else { continue }
                let rawName = (item["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let port = (item["port"] as? Int) ?? 8765
                let token = (item["token"] as? String) ?? ""

                // Preserve existing HostModel ID when clean IP matches so NavigationStack paths stay stable.
                let existingId = hosts.first(where: { $0.cleanIp == rawIp })?.id
                let id = (item["id"] as? String) ?? existingId ?? "sync_\(rawIp)_\(index)"
                if seenIps.insert("\(rawIp):\(port)").inserted {
                    newHosts.append(
                        HostModel(
                            id: id,
                            name: rawName.isEmpty ? rawIp : rawName,
                            ip: rawIp,
                            port: port,
                            token: token
                        )
                    )
                }
            }
            hosts = newHosts
            let validIds = Set(hosts.map(\.id))
            hostStates = hostStates.filter { validIds.contains($0.key) }
            persistHosts()
            importedHostsCount = hosts.count
        }

        if let apps = dict["apps"] as? [String: Any] {
            var mappedApps: [String: String] = [:]
            for (key, value) in apps {
                mappedApps[key] = "\(value)"
            }
            customApps = mappedApps
        }

        if let links = dict["links"] as? [String: Any] {
            var mappedLinks: [String: String] = [:]
            for (key, value) in links {
                mappedLinks[key] = "\(value)"
            }
            customLinks = mappedLinks
        }

        persistDictionaries()

        let msg = "Đã nhập \(importedHostsCount) máy, \(customApps.count) ứng dụng, \(customLinks.count) liên kết."
        if showToastOnResult {
            showToast(msg, kind: .success, symbolName: "checkmark.circle.fill")
        }
        return (true, msg)
    }

    @discardableResult
    func loadBundledConfig() async -> (success: Bool, message: String) {
        guard let url = Bundle.main.url(forResource: "dashboard_config", withExtension: "json"),
              let jsonText = try? String(contentsOf: url, encoding: .utf8) else {
            let msg = "Không tìm thấy tệp cấu hình mặc định trong ứng dụng."
            showToast(msg, kind: .error, symbolName: "doc.questionmark")
            return (false, msg)
        }
        let result = importConfigJson(jsonText, showToastOnResult: true)
        if result.success {
            await refreshAll()
        }
        return result
    }

    func exportConfigJson() -> String {
        var payload: [String: Any] = extraConfig
        payload["token"] = globalToken
        payload["hide_offline"] = hideOffline
        payload["hosts"] = hosts.map { host -> [String: Any] in
            var item: [String: Any] = [
                "name": host.name,
                "ip": host.cleanIp
            ]
            if host.port != 8765 {
                item["port"] = host.port
            }
            if !host.token.isEmpty {
                item["token"] = host.token
            }
            return item
        }
        payload["apps"] = customApps
        payload["links"] = customLinks

        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    // MARK: - Toast

    func showToast(_ message: String, kind: ToastBanner.Kind = .info, symbolName: String? = nil) {
        toastTask?.cancel()
        let icon: String
        if let symbolName {
            icon = symbolName
        } else {
            switch kind {
            case .success: icon = "checkmark.circle.fill"
            case .error: icon = "exclamationmark.triangle.fill"
            case .info: icon = "info.circle.fill"
            }
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            toastBanner = ToastBanner(message: message, symbolName: icon, kind: kind)
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.toastBanner = nil
                }
            }
        }
    }

    // MARK: - Persistence & Flutter Migration

    private func loadPersistedState() {
        let defaults = UserDefaults.standard
        let shouldCheckFlutter = !defaults.bool(forKey: Keys.migratedFromFlutter)

        if let token = defaults.string(forKey: Keys.globalToken), !token.isEmpty {
            globalToken = token
        } else if shouldCheckFlutter, let legacyToken = defaults.string(forKey: Keys.flutterPrefix + "global_token"), !legacyToken.isEmpty {
            globalToken = legacyToken
            defaults.set(legacyToken, forKey: Keys.globalToken)
        }

        if defaults.object(forKey: Keys.refreshInterval) != nil {
            let val = defaults.integer(forKey: Keys.refreshInterval)
            if Self.supportedIntervals.contains(val) { refreshInterval = val }
        } else if shouldCheckFlutter, defaults.object(forKey: Keys.flutterPrefix + "refresh_interval") != nil {
            let val = defaults.integer(forKey: Keys.flutterPrefix + "refresh_interval")
            if Self.supportedIntervals.contains(val) {
                refreshInterval = val
                defaults.set(val, forKey: Keys.refreshInterval)
            }
        }

        if defaults.object(forKey: Keys.isAutoRefresh) != nil {
            isAutoRefresh = defaults.bool(forKey: Keys.isAutoRefresh)
        } else if shouldCheckFlutter, defaults.object(forKey: Keys.flutterPrefix + "is_auto_refresh") != nil {
            isAutoRefresh = defaults.bool(forKey: Keys.flutterPrefix + "is_auto_refresh")
            defaults.set(isAutoRefresh, forKey: Keys.isAutoRefresh)
        }

        if defaults.object(forKey: Keys.hideOffline) != nil {
            hideOffline = defaults.bool(forKey: Keys.hideOffline)
        } else if shouldCheckFlutter, defaults.object(forKey: Keys.flutterPrefix + "hide_offline") != nil {
            hideOffline = defaults.bool(forKey: Keys.flutterPrefix + "hide_offline")
            defaults.set(hideOffline, forKey: Keys.hideOffline)
        }

        if let savedUrl = defaults.string(forKey: Keys.configSyncUrl), !savedUrl.isEmpty {
            configSyncUrl = savedUrl
        } else if shouldCheckFlutter, let legacyUrl = defaults.string(forKey: Keys.flutterPrefix + "config_sync_url"), !legacyUrl.isEmpty {
            configSyncUrl = legacyUrl
            defaults.set(legacyUrl, forKey: Keys.configSyncUrl)
        }

        if defaults.object(forKey: Keys.autoSyncOnlineConfig) != nil {
            autoSyncOnlineConfig = defaults.bool(forKey: Keys.autoSyncOnlineConfig)
        } else if shouldCheckFlutter, defaults.object(forKey: Keys.flutterPrefix + "auto_sync_online_config") != nil {
            autoSyncOnlineConfig = defaults.bool(forKey: Keys.flutterPrefix + "auto_sync_online_config")
            defaults.set(autoSyncOnlineConfig, forKey: Keys.autoSyncOnlineConfig)
        }

        let hostsRaw = defaults.string(forKey: Keys.hostsList)
            ?? (shouldCheckFlutter ? defaults.string(forKey: Keys.flutterPrefix + "hosts_list") : nil)

        if let hostsRaw, let hostsData = hostsRaw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([HostModel].self, from: hostsData) {
            hosts = decoded.filter { !Self.isLegacyMockHost($0) }
            persistHosts()
        } else {
            hosts = [
                HostModel(id: "host_pc_tailscale", name: "Máy tính (Tailscale)", ip: "100.66.18.111"),
                HostModel(id: "host_tx3_tailscale", name: "TX3 Mini (Armbian)", ip: "100.107.51.80")
            ]
            persistHosts()
        }

        let appsRaw = defaults.string(forKey: Keys.customApps)
            ?? (shouldCheckFlutter ? defaults.string(forKey: Keys.flutterPrefix + "custom_apps") : nil)
        if let appsRaw, let appsData = appsRaw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String: String].self, from: appsData) {
            customApps = decoded
        }

        let linksRaw = defaults.string(forKey: Keys.customLinks)
            ?? (shouldCheckFlutter ? defaults.string(forKey: Keys.flutterPrefix + "custom_links") : nil)
        if let linksRaw, let linksData = linksRaw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String: String].self, from: linksData) {
            customLinks = decoded
        }

        if let extraData = defaults.data(forKey: Keys.extraConfig),
           let decodedExtra = try? JSONSerialization.jsonObject(with: extraData, options: []) as? [String: Any] {
            extraConfig = decodedExtra
        }

        persistDictionaries()
        defaults.set(true, forKey: Keys.migratedFromFlutter)
    }

    private func persistHosts() {
        if let data = try? JSONEncoder().encode(hosts),
           let json = String(data: data, encoding: .utf8) {
            UserDefaults.standard.set(json, forKey: Keys.hostsList)
        }
    }

    private func persistDictionaries() {
        let encoder = JSONEncoder()
        if let appsData = try? encoder.encode(customApps),
           let appsJson = String(data: appsData, encoding: .utf8) {
            UserDefaults.standard.set(appsJson, forKey: Keys.customApps)
        }
        if let linksData = try? encoder.encode(customLinks),
           let linksJson = String(data: linksData, encoding: .utf8) {
            UserDefaults.standard.set(linksJson, forKey: Keys.customLinks)
        }
    }

    private func persistExtraConfig() {
        if let data = try? JSONSerialization.data(withJSONObject: extraConfig, options: []) {
            UserDefaults.standard.set(data, forKey: Keys.extraConfig)
        }
    }

    private static func isLegacyMockHost(_ host: HostModel) -> Bool {
        if legacyMockIds.contains(host.id) { return true }
        if legacyMockIps.contains(host.cleanIp) { return true }
        if legacyMockNames.contains(host.name) { return true }
        return false
    }

    private static func formattedNowString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: Date())
    }
}
