import SwiftUI

struct QuickControlSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ObservedObject var store: MonitorStore
    let host: HostModel

    @State private var showAddAppAlert = false
    @State private var newAppName = ""
    @State private var newAppPath = ""

    @State private var showAddLinkAlert = false
    @State private var newLinkName = ""
    @State private var newLinkUrl = ""

    @State private var pendingPowerAction: PowerAction? = nil
    @State private var showDeleteHostConfirm = false
    @State private var showRdpMissingAlert = false

    enum PowerAction: Identifiable {
        case restart
        case sleep
        case shutdown

        var id: String { apiAction }

        var title: String {
            switch self {
            case .restart: return "Khởi động lại"
            case .sleep: return "Chế độ ngủ"
            case .shutdown: return "Tắt nguồn"
            }
        }

        var apiAction: String {
            switch self {
            case .restart: return "restart"
            case .sleep: return "sleep"
            case .shutdown: return "shutdown"
            }
        }

        var confirmMessage: String {
            switch self {
            case .restart: return "Máy tính sẽ đóng tất cả ứng dụng và khởi động lại ngay."
            case .sleep: return "Máy tính sẽ chuyển sang trạng thái ngủ (Sleep)."
            case .shutdown: return "Máy tính sẽ tắt nguồn hoàn toàn."
            }
        }
    }

    private var state: HostRuntimeState {
        store.state(for: host.id)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackdropView()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        statusHeaderCard
                        remoteAndPowerSection
                        appsSection
                        linksSection
                        deleteHostButton
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle(host.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .alert("Thêm ứng dụng", isPresented: $showAddAppAlert) {
            TextField("Tên gợi nhớ (VD: Chrome)", text: $newAppName)
            TextField("Lệnh hoặc đường dẫn (.exe)", text: $newAppPath)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Hủy", role: .cancel) {
                newAppName = ""
                newAppPath = ""
            }
            Button("Thêm") {
                store.addCustomApp(name: newAppName, path: newAppPath)
                newAppName = ""
                newAppPath = ""
            }
        }
        .alert("Thêm liên kết web", isPresented: $showAddLinkAlert) {
            TextField("Tên gợi nhớ (VD: YouTube)", text: $newLinkName)
            TextField("URL (https://...)", text: $newLinkUrl)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Button("Hủy", role: .cancel) {
                newLinkName = ""
                newLinkUrl = ""
            }
            Button("Thêm") {
                store.addCustomLink(name: newLinkName, url: newLinkUrl)
                newLinkName = ""
                newLinkUrl = ""
            }
        }
        .alert(
            "Xác nhận thao tác?",
            isPresented: Binding(
                get: { pendingPowerAction != nil },
                set: { if !$0 { pendingPowerAction = nil } }
            ),
            presenting: pendingPowerAction
        ) { action in
            Button(action.title, role: .destructive) {
                Task {
                    let ok = await store.sendControl(for: host, action: action.apiAction)
                    if ok { dismiss() }
                }
                pendingPowerAction = nil
            }
            Button("Hủy", role: .cancel) {
                pendingPowerAction = nil
            }
        } message: { action in
            Text("Thực hiện trên \(host.name) (\(host.cleanIp)). \(action.confirmMessage)")
        }
        .alert("Xóa máy tính?", isPresented: $showDeleteHostConfirm) {
            Button("Xóa", role: .destructive) {
                store.deleteHost(id: host.id)
                dismiss()
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Bạn có chắc muốn xóa \(host.name) (\(host.cleanIp)) khỏi danh sách?")
        }
        .alert("Không mở được Remote Desktop", isPresented: $showRdpMissingAlert) {
            Button("Đã hiểu", role: .cancel) {}
        } message: {
            Text("Hãy cài đặt Microsoft Remote Desktop / Windows App từ App Store để sử dụng kết nối rdp://.")
        }
    }

    private var statusHeaderCard: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(state.isOnline ? AppPalette.emeraldAccent : AppPalette.redAccent)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(state.isOnline ? "Đang trực tuyến" : "Ngắt kết nối")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(host.endpointUrl)
                    .font(.caption.monospaced())
                    .foregroundStyle(Color.white.opacity(0.6))
            }

            Spacer()

            Button {
                Task { await store.refreshHost(host) }
            } label: {
                Label("Làm mới", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
            .liquidGlassButton(prominent: false, tint: AppPalette.skyAccent)
        }
        .padding(14)
        .flatScrollCardSurface(cornerRadius: 16)
    }

    private var remoteAndPowerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Điều khiển từ xa & Nguồn")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.6))
                .textCase(.uppercase)

            Button {
                launchRDP()
            } label: {
                HStack {
                    Image(systemName: "rectangle.on.rectangle.angled")
                    Text("Kết nối Remote Desktop (RDP)")
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .liquidGlassButton(prominent: true, tint: AppPalette.prominentBlue)

            HStack(spacing: 10) {
                powerChipButton(title: "Khởi động lại", systemImage: "arrow.triangle.2.circlepath", color: AppPalette.amberAccent) {
                    pendingPowerAction = .restart
                }
                powerChipButton(title: "Ngủ (Sleep)", systemImage: "moon.zzz.fill", color: AppPalette.purpleAccent) {
                    pendingPowerAction = .sleep
                }
                powerChipButton(title: "Tắt nguồn", systemImage: "power", color: AppPalette.redAccent) {
                    pendingPowerAction = .shutdown
                }
            }
        }
        .padding(14)
        .flatScrollCardSurface(cornerRadius: 16)
    }

    @ViewBuilder
    private func powerChipButton(
        title: String,
        systemImage: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color.opacity(0.14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(color.opacity(0.32), lineWidth: 0.8)
                    }
            )
        }
        .buttonStyle(.plain)
    }

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Mở ứng dụng nhanh")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .textCase(.uppercase)
                Spacer()
                Button {
                    showAddAppAlert = true
                } label: {
                    Label("Thêm", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.skyAccent)
                }
                .buttonStyle(.plain)
            }

            if store.sortedApps.isEmpty {
                Text("Chưa có ứng dụng nào được lưu.")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.5))
                    .padding(.vertical, 6)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(store.sortedApps, id: \.name) { item in
                        HStack(spacing: 8) {
                            Button {
                                Task {
                                    _ = await store.sendControl(
                                        for: host,
                                        action: "open_app",
                                        appPath: item.path
                                    )
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "app.fill")
                                        .font(.caption)
                                        .foregroundStyle(AppPalette.skyAccent)
                                    Text(item.name)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                store.removeCustomApp(name: item.name)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.38))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .flatInnerChipSurface(cornerRadius: 10)
                    }
                }
            }
        }
        .padding(14)
        .flatScrollCardSurface(cornerRadius: 16)
    }

    private var linksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Mở trang web nhanh")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .textCase(.uppercase)
                Spacer()
                Button {
                    showAddLinkAlert = true
                } label: {
                    Label("Thêm", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.emeraldAccent)
                }
                .buttonStyle(.plain)
            }

            if store.sortedLinks.isEmpty {
                Text("Chưa có liên kết nào được lưu.")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.5))
                    .padding(.vertical, 6)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(store.sortedLinks, id: \.name) { item in
                        HStack(spacing: 8) {
                            Button {
                                Task {
                                    _ = await store.sendControl(
                                        for: host,
                                        action: "open_url",
                                        urlString: item.url
                                    )
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "globe")
                                        .font(.caption)
                                        .foregroundStyle(AppPalette.emeraldAccent)
                                    Text(item.name)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                store.removeCustomLink(name: item.name)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.38))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .flatInnerChipSurface(cornerRadius: 10)
                    }
                }
            }
        }
        .padding(14)
        .flatScrollCardSurface(cornerRadius: 16)
    }

    private var deleteHostButton: some View {
        Button(role: .destructive) {
            showDeleteHostConfirm = true
        } label: {
            Label("Xóa máy tính khỏi danh sách", systemImage: "trash")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(AppPalette.redAccent)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AppPalette.redAccent.opacity(0.12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(AppPalette.redAccent.opacity(0.28), lineWidth: 0.8)
                        }
                )
        }
        .buttonStyle(.plain)
    }

    private func launchRDP() {
        let encoded = "full-address=s:\(host.cleanIp):3389"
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
