import SwiftUI

struct DashboardView: View {
    @ObservedObject var store: MonitorStore
    var onOpenSyncTab: () -> Void = {}

    @State private var showAddHost = false
    @State private var quickControlHost: HostModel? = nil
    @State private var hostPendingDelete: HostModel? = nil

    var body: some View {
        ZStack {
            AppBackdropView()

            ScrollView {
                LazyVStack(spacing: 12) {
                    if store.hosts.isEmpty {
                        emptyAllHostsCard
                    } else if store.visibleHosts.isEmpty && store.hideOffline {
                        emptyFilteredOfflineCard
                    } else {
                        ForEach(store.visibleHosts) { host in
                            NavigationLink(value: host) {
                                HostCardView(
                                    host: host,
                                    state: store.state(for: host.id),
                                    onQuickControl: { quickControlHost = host },
                                    onRetry: { Task { await store.refreshHost(host) } }
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    quickControlHost = host
                                } label: {
                                    Label("Điều khiển nhanh", systemImage: "slider.horizontal.3")
                                }

                                Button {
                                    Task { await store.refreshHost(host) }
                                } label: {
                                    Label("Làm mới máy này", systemImage: "arrow.clockwise")
                                }

                                Divider()

                                Button(role: .destructive) {
                                    hostPendingDelete = host
                                } label: {
                                    Label("Xóa máy tính", systemImage: "trash")
                                }
                            }
                        }

                        if store.hideOffline && store.hiddenOfflineCount > 0 {
                            hiddenOfflineFooterButton
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .refreshable {
                await store.refreshAll(showToastOnFinish: true)
            }
            .safeAreaInset(edge: .top, spacing: 4) {
                floatingStatusStrip
            }
        }
        .navigationTitle("LAN Monitor")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: HostModel.self) { host in
            HostDetailView(store: store, host: host)
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarLeading) {
                Button {
                    Task { await store.refreshAll(showToastOnFinish: true) }
                } label: {
                    if store.isManualRefreshing {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .accessibilityLabel("Làm mới tất cả")

                Button {
                    Task { _ = await store.syncConfigFromUrl(nil, silent: false) }
                } label: {
                    if store.isSyncing {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                }
                .disabled(store.isSyncing)
                .accessibilityLabel("Đồng bộ cấu hình")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        store.toggleHideOffline()
                    } label: {
                        Label(
                            store.hideOffline ? "Hiện tất cả máy" : "Chỉ hiện máy Online",
                            systemImage: store.hideOffline ? "eye" : "eye.slash"
                        )
                    }

                    Button {
                        Task { await store.refreshAll(showToastOnFinish: true) }
                    } label: {
                        Label("Làm mới ngay", systemImage: "arrow.clockwise")
                    }

                    Button {
                        onOpenSyncTab()
                    } label: {
                        Label("Quản lý đồng bộ JSON", systemImage: "doc.badge.gearshape")
                    }

                    Divider()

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
                Button {
                    showAddHost = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Thêm máy tính")
            }
        }
        .sheet(isPresented: $showAddHost) {
            AddHostSheet(store: store)
        }
        .sheet(item: $quickControlHost) { host in
            QuickControlSheet(store: store, host: host)
        }
        .alert(
            "Xóa máy tính?",
            isPresented: Binding(
                get: { hostPendingDelete != nil },
                set: { if !$0 { hostPendingDelete = nil } }
            ),
            presenting: hostPendingDelete
        ) { target in
            Button("Xóa", role: .destructive) {
                store.deleteHost(id: target.id)
                hostPendingDelete = nil
            }
            Button("Hủy", role: .cancel) {
                hostPendingDelete = nil
            }
        } message: { target in
            Text("Bạn có chắc muốn xóa \(target.name) (\(target.cleanIp)) khỏi danh sách?")
        }
    }

    private var floatingStatusStrip: some View {
        LiquidGlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 10) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(AppPalette.emeraldAccent)
                            .frame(width: 7, height: 7)
                        Text("\(store.onlineCount) Online")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .fixedSize()
                    }

                    Text("•")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.35))

                    HStack(spacing: 5) {
                        Circle()
                            .fill(AppPalette.redAccent)
                            .frame(width: 7, height: 7)
                        Text("\(store.offlineCount) Offline")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .liquidGlassCapsule()

                Spacer(minLength: 4)

                Button {
                    store.toggleHideOffline()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.hideOffline ? "eye.slash.fill" : "eye")
                            .font(.caption.weight(.semibold))
                        Text(store.hideOffline ? "Đang ẩn" : "Tất cả")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .liquidGlassCapsule(
                    tint: store.hideOffline ? AppPalette.prominentBlue : nil,
                    interactive: true
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    private var emptyAllHostsCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "desktopcomputer")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(AppPalette.skyAccent.opacity(0.85))

            Text("Chưa có máy tính nào")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)

            Text("Thêm IP LAN / Tailscale của máy tính hoặc đồng bộ nhanh từ cấu hình Gist đã lưu.")
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.68))
                .multilineTextAlignment(.center)

            LiquidGlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        showAddHost = true
                    } label: {
                        Label("Thêm máy", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .liquidGlassButton(prominent: true, tint: AppPalette.prominentBlue)

                    Button {
                        onOpenSyncTab()
                    } label: {
                        Label("Đồng bộ", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .liquidGlassButton(prominent: false)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 20)
        .flatScrollCardSurface(cornerRadius: 20)
        .padding(.top, 20)
    }

    private var emptyFilteredOfflineCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "eye.slash")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(AppPalette.amberAccent)

            Text("Tất cả \(store.hosts.count) máy đang ngắt kết nối")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text("Chế độ lọc đang ẩn các máy không phản hồi để giữ danh sách gọn gàng.")
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.68))
                .multilineTextAlignment(.center)

            Button {
                store.toggleHideOffline()
            } label: {
                Label("Hiển thị lại tất cả", systemImage: "eye")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize()
            }
            .liquidGlassButton(prominent: true, tint: AppPalette.prominentBlue)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .padding(.horizontal, 20)
        .flatScrollCardSurface(cornerRadius: 20)
        .padding(.top, 20)
    }

    private var hiddenOfflineFooterButton: some View {
        Button {
            store.toggleHideOffline()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "eye.slash")
                    .font(.caption)
                Text("Đã ẩn \(store.hiddenOfflineCount) máy offline • Nhấn để hiện lại")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(Color.white.opacity(0.72))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .flatScrollCardSurface(cornerRadius: 12)
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
    }
}
