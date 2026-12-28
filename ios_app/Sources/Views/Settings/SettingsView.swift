import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: MonitorStore

    @State private var tokenInput: String = ""
    @State private var revealToken: Bool = false
    @FocusState private var isTokenFocused: Bool

    var body: some View {
        ZStack {
            AppBackdropView()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    securityCard
                    monitoringBehaviorCard
                    maintenanceCard
                    tailscaleGuideCard
                    versionFooterCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Cài đặt")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task { await store.refreshAll(showToastOnFinish: true) }
                    } label: {
                        Label("Làm mới thông số ngay", systemImage: "arrow.clockwise")
                    }

                    Button {
                        _ = store.clearMockHosts()
                    } label: {
                        Label("Dọn dẹp máy mẫu cũ", systemImage: "sparkles")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Lưu") {
                    saveToken()
                }
            }
        }
        .onAppear {
            tokenInput = store.globalToken
        }
        .onChange(of: store.globalToken) { _, newValue in
            if !isTokenFocused {
                tokenInput = newValue
            }
        }
    }

    private var securityCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Bảo mật & Xác thực Agent", systemImage: "key.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            Text("Mã X-LAN-Monitor-Token phải khớp với cấu hình trên Windows Agent và Linux Agent.")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.66))

            HStack(spacing: 8) {
                Group {
                    if revealToken {
                        TextField("Nhập Secret Token", text: $tokenInput)
                    } else {
                        SecureField("Nhập Secret Token", text: $tokenInput)
                    }
                }
                .focused($isTokenFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.subheadline.monospaced())
                .foregroundStyle(.white)

                Button {
                    revealToken.toggle()
                } label: {
                    Image(systemName: revealToken ? "eye.slash" : "eye")
                        .foregroundStyle(Color.white.opacity(0.66))
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .flatInnerChipSurface(cornerRadius: 12)

            Button {
                saveToken()
            } label: {
                Label("Lưu mã Token", systemImage: "checkmark.shield")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .liquidGlassButton(prominent: true, tint: AppPalette.prominentBlue)
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private var monitoringBehaviorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Tần suất & Hiển thị", systemImage: "gauge.with.dots.needle.33percent")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            Toggle(isOn: Binding(
                get: { store.isAutoRefresh },
                set: { store.updateSettings(autoRefresh: $0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tự động làm mới")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    Text("Cập nhật liên tục CPU, RAM, Ổ đĩa và tốc độ mạng.")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.58))
                }
            }
            .tint(AppPalette.skyAccent)

            VStack(alignment: .leading, spacing: 8) {
                Text("Chu kỳ cập nhật")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.68))

                LiquidGlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(MonitorStore.supportedIntervals, id: \.self) { sec in
                            let selected = store.refreshInterval == sec
                            Button {
                                store.updateSettings(interval: sec)
                            } label: {
                                Text("\(sec)s")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .liquidGlassButton(
                                prominent: selected,
                                tint: selected ? AppPalette.prominentBlue : nil
                            )
                        }
                    }
                }
            }

            Divider()
                .overlay(Color.white.opacity(0.08))

            Toggle(isOn: Binding(
                get: { store.hideOffline },
                set: { store.setHideOffline($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Chỉ hiện máy Online")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    Text("Ẩn các máy đang ngắt kết nối khỏi màn hình Giám sát.")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.58))
                }
            }
            .tint(AppPalette.emeraldAccent)
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private var maintenanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Quản lý danh sách", systemImage: "tray.full")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            Text("Loại bỏ các máy mẫu mặc định cũ (192.168.1.10, 100.100.100.100) nếu vẫn còn sót lại.")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.66))

            Button {
                _ = store.clearMockHosts()
            } label: {
                Label("Dọn dẹp máy mẫu cũ", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .liquidGlassButton(prominent: false, tint: AppPalette.amberAccent)
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private var tailscaleGuideCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Hướng dẫn kết nối Tailscale & LAN", systemImage: "network.badge.shield.half.filled")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            guideRow(
                step: 1,
                symbol: "desktopcomputer",
                title: "Khởi chạy Agent trên máy đích",
                detail: "Chạy LAN Monitor Agent (Windows hoặc Armbian Linux) và giữ cổng 8765/TCP hoạt động."
            )
            guideRow(
                step: 2,
                symbol: "lock.shield",
                title: "Bật Tailscale trên iPhone & Máy tính",
                detail: "Đăng nhập cùng tài khoản Tailnet để dùng địa chỉ IP 100.x.y.z ổn định mọi nơi."
            )
            guideRow(
                step: 3,
                symbol: "key",
                title: "Đồng bộ mã Token giống nhau",
                detail: "Đảm bảo X-LAN-Monitor-Token trong Cài đặt khớp với máy tính hoặc nhập qua Gist JSON."
            )
            guideRow(
                step: 4,
                symbol: "plus.circle",
                title: "Thêm máy hoặc Đồng bộ URL",
                detail: "Nhấn + ở tab Giám sát để thêm IP trực tiếp hoặc cập nhật hàng loạt ở tab Đồng bộ."
            )
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    @ViewBuilder
    private func guideRow(step: Int, symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(step)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(AppPalette.skyAccent)
                .frame(width: 24, height: 24)
                .background(Circle().fill(AppPalette.skyAccent.opacity(0.16)))

            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(Color.white.opacity(0.64))
            }
        }
        .padding(.vertical, 2)
    }

    private var versionFooterCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("LAN Monitor")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text("Native SwiftUI • iOS 26 Liquid Glass")
                    .font(.caption2)
                    .foregroundStyle(Color.white.opacity(0.56))
            }
            Spacer()
            Text("v1.3.1 (Build 26)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(AppPalette.skyAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .flatInnerChipSurface(cornerRadius: 8)
        }
        .padding(14)
        .flatScrollCardSurface(cornerRadius: 16)
    }

    private func saveToken() {
        store.updateSettings(token: tokenInput)
        isTokenFocused = false
        store.showToast("Đã lưu mã Token bảo mật.", kind: .success, symbolName: "checkmark.shield.fill")
        Task { await store.refreshAll() }
    }
}
