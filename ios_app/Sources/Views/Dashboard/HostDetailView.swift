import SwiftUI

struct HostDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ObservedObject var store: MonitorStore
    let host: HostModel

    @State private var showQuickControl = false
    @State private var pendingAction: QuickControlSheet.PowerAction? = nil
    @State private var showDeleteConfirm = false
    @State private var showRdpMissingAlert = false

    private var currentHost: HostModel {
        store.hosts.first(where: { $0.id == host.id }) ?? host
    }

    private var state: HostRuntimeState {
        store.state(for: currentHost.id)
    }

    var body: some View {
        ZStack {
            AppBackdropView()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    connectionHeaderCard

                    if let metrics = state.metrics, state.isOnline {
                        ringsSummaryCard(metrics)
                        storageAndNetworkCard(metrics)
                        if !metrics.gpus.isEmpty {
                            gpuSection(metrics.gpus)
                        }
                    } else {
                        offlineWarningCard
                    }

                    actionsCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(currentHost.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task { await store.refreshHost(currentHost) }
                    } label: {
                        Label("Làm mới thông số", systemImage: "arrow.clockwise")
                    }

                    Button {
                        showQuickControl = true
                    } label: {
                        Label("Mở bảng điều khiển nhanh", systemImage: "slider.horizontal.3")
                    }

                    Button {
                        launchRDP()
                    } label: {
                        Label("Kết nối Remote Desktop", systemImage: "rectangle.on.rectangle.angled")
                    }

                    Divider()

                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Xóa máy tính", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button {
                    Task { await store.refreshHost(currentHost) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .sheet(isPresented: $showQuickControl) {
            QuickControlSheet(store: store, host: currentHost)
        }
        .alert(
            "Xác nhận thao tác?",
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { if !$0 { pendingAction = nil } }
            ),
            presenting: pendingAction
        ) { action in
            Button(action.title, role: .destructive) {
                Task {
                    _ = await store.sendControl(for: currentHost, action: action.apiAction)
                }
                pendingAction = nil
            }
            Button("Hủy", role: .cancel) {
                pendingAction = nil
            }
        } message: { action in
            Text("Thực hiện trên \(currentHost.name) (\(currentHost.cleanIp)). \(action.confirmMessage)")
        }
        .alert("Xóa máy tính?", isPresented: $showDeleteConfirm) {
            Button("Xóa", role: .destructive) {
                store.deleteHost(id: currentHost.id)
                dismiss()
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Bạn có chắc muốn xóa \(currentHost.name) khỏi danh sách?")
        }
        .alert("Không mở được Remote Desktop", isPresented: $showRdpMissingAlert) {
            Button("Đã hiểu", role: .cancel) {}
        } message: {
            Text("Vui lòng cài ứng dụng Windows App (Microsoft Remote Desktop) trên iPhone để mở liên kết rdp://.")
        }
    }

    private var connectionHeaderCard: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(state.isOnline ? AppPalette.emeraldAccent : AppPalette.redAccent)
                .frame(width: 11, height: 11)
                .shadow(
                    color: (state.isOnline ? AppPalette.emeraldAccent : AppPalette.redAccent).opacity(0.6),
                    radius: 5
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(state.isOnline ? "Trực tuyến" : "Mất kết nối")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(state.isOnline ? AppPalette.emeraldAccent : AppPalette.redAccent)

                Text(currentHost.endpointUrl)
                    .font(.caption.monospaced())
                    .foregroundStyle(Color.white.opacity(0.66))

                if let metrics = state.metrics {
                    HStack(spacing: 8) {
                        if !metrics.hostname.isEmpty {
                            Text(metrics.hostname)
                                .font(.caption2)
                                .foregroundStyle(Color.white.opacity(0.56))
                        }
                        if !metrics.tailscaleIp.isEmpty {
                            Text("TS: \(metrics.tailscaleIp)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(AppPalette.skyAccent.opacity(0.9))
                        }
                    }
                }
            }

            Spacer()

            if let metrics = state.metrics, state.isOnline {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Hoạt động")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text(metrics.formattedUptime)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                }
            }
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private func ringsSummaryCard(_ metrics: MetricsModel) -> some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)

            RingGaugeView(
                title: "CPU",
                value: metrics.cpuPercent,
                subtitle: "\(metrics.cpuCount) luồng",
                baseColor: AppPalette.skyAccent,
                size: 76,
                lineWidth: 7
            )

            Spacer(minLength: 0)

            RingGaugeView(
                title: "RAM",
                value: metrics.ramPercent,
                subtitle: String(format: "%.1f / %.1f GB", metrics.ramUsedGb, metrics.ramTotalGb),
                baseColor: AppPalette.emeraldAccent,
                size: 76,
                lineWidth: 7
            )

            Spacer(minLength: 0)

            RingGaugeView(
                title: "Ổ đĩa",
                value: metrics.diskPercent,
                subtitle: String(format: "Còn %.1f GB", metrics.diskFreeGb),
                baseColor: AppPalette.indigoAccent,
                size: 76,
                lineWidth: 7
            )

            Spacer(minLength: 0)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private func storageAndNetworkCard(_ metrics: MetricsModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Mạng & Hệ thống", systemImage: "network")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Tải xuống", systemImage: "arrow.down.circle.fill")
                        .font(.caption)
                        .foregroundStyle(AppPalette.skyAccent)
                    Text(MetricsModel.formatSpeed(metrics.downloadBps))
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .flatInnerChipSurface(cornerRadius: 12)

                VStack(alignment: .leading, spacing: 4) {
                    Label("Tải lên", systemImage: "arrow.up.circle.fill")
                        .font(.caption)
                        .foregroundStyle(AppPalette.emeraldAccent)
                    Text(MetricsModel.formatSpeed(metrics.uploadBps))
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .flatInnerChipSurface(cornerRadius: 12)
            }
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private func gpuSection(_ gpus: [GpuMetric]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Đồ họa (GPU)", systemImage: "display")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            ForEach(gpus) { gpu in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(gpu.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        if gpu.temperature > 0 {
                            Text("\(Int(gpu.temperature.rounded()))°C")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(gpu.temperature >= 80 ? AppPalette.redAccent : AppPalette.amberAccent)
                        }
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Tải xử lý")
                                .font(.caption2)
                                .foregroundStyle(Color.white.opacity(0.6))
                            Text("\(Int(gpu.load.rounded()))%")
                                .font(.headline.weight(.bold).monospacedDigit())
                                .foregroundStyle(AppPalette.purpleAccent)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("VRAM")
                                .font(.caption2)
                                .foregroundStyle(Color.white.opacity(0.6))
                            Text(gpu.formattedVRAM)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
                .flatInnerChipSurface(cornerRadius: 12)
            }
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private var offlineWarningCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.title3)
                .foregroundStyle(AppPalette.redAccent)

            VStack(alignment: .leading, spacing: 3) {
                Text("Không đọc được thông số phần cứng")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(state.errorMessage ?? "Kiểm tra Agent trên máy đích hoặc bật lại Tailscale.")
                    .font(.caption)
                    .foregroundStyle(Color(red: 1.0, green: 0.75, blue: 0.75))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18, strokeColor: AppPalette.redAccent.opacity(0.32))
    }

    private var actionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Điều khiển & Kết nối", systemImage: "command")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            LiquidGlassGroup(spacing: 10) {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            launchRDP()
                        } label: {
                            Label("Remote Desktop", systemImage: "rectangle.on.rectangle.angled")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .liquidGlassButton(prominent: true, tint: AppPalette.prominentBlue)

                        Button {
                            showQuickControl = true
                        } label: {
                            Label("Ứng dụng & Web", systemImage: "square.grid.2x2")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .liquidGlassButton(prominent: false, tint: AppPalette.indigoAccent)
                    }

                    HStack(spacing: 10) {
                        Button {
                            pendingAction = .restart
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.subheadline.weight(.semibold))
                                Text("Khởi động lại")
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .liquidGlassButton(prominent: false, tint: AppPalette.amberAccent)

                        Button {
                            pendingAction = .sleep
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "moon.zzz.fill")
                                    .font(.subheadline.weight(.semibold))
                                Text("Ngủ")
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .liquidGlassButton(prominent: false, tint: AppPalette.purpleAccent)

                        Button {
                            pendingAction = .shutdown
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "power")
                                    .font(.subheadline.weight(.semibold))
                                Text("Tắt máy")
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .liquidGlassButton(prominent: false, tint: AppPalette.redAccent)
                    }
                }
            }
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private func launchRDP() {
        let encoded = "full-address=s:\(currentHost.cleanIp):3389"
        guard let url = URL(string: "rdp://\(encoded)") else {
            showRdpMissingAlert = true
            return
        }
        openURL(url) { accepted in
            if !accepted {
                showRdpMissingAlert = true
            }
        }
    }
}
