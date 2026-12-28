import SwiftUI

struct ConfigSyncView: View {
    @ObservedObject var store: MonitorStore

    @State private var urlInput: String = ""
    @State private var jsonInput: String = ""
    @State private var showExportSheet = false
    @State private var exportedJson: String = ""
    @FocusState private var focusedField: Field?

    private enum Field {
        case url
        case json
    }

    var body: some View {
        ZStack {
            AppBackdropView()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    remoteUrlSyncCard
                    manualJsonImportCard
                    backupAndRestoreCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Đồng bộ cấu hình")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    exportedJson = store.exportConfigJson()
                    showExportSheet = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Xuất cấu hình JSON")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        if let clip = UIPasteboard.general.string {
                            jsonInput = clip
                            store.showToast("Đã dán JSON từ khay nhớ tạm.", kind: .info, symbolName: "doc.on.clipboard")
                        } else {
                            store.showToast("Khay nhớ tạm chưa có văn bản.", kind: .error, symbolName: "doc.on.clipboard")
                        }
                    } label: {
                        Label("Dán JSON từ khay nhớ tạm", systemImage: "doc.on.clipboard")
                    }

                    Button {
                        UIPasteboard.general.string = store.exportConfigJson()
                        store.showToast("Đã sao chép JSON cấu hình.", kind: .success, symbolName: "checkmark.circle.fill")
                    } label: {
                        Label("Sao chép JSON hiện tại", systemImage: "doc.on.doc")
                    }

                    Divider()

                    Button {
                        Task { _ = await store.loadBundledConfig() }
                    } label: {
                        Label("Khôi phục cấu hình mặc định", systemImage: "arrow.uturn.backward")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Đồng bộ") {
                    focusedField = nil
                    Task { _ = await store.syncConfigFromUrl(urlInput, silent: false) }
                }
                .disabled(store.isSyncing)
            }
        }
        .onAppear {
            if urlInput.isEmpty {
                urlInput = store.configSyncUrl
            }
        }
        .sheet(isPresented: $showExportSheet) {
            ExportJsonSheet(jsonText: exportedJson, onCopy: {
                UIPasteboard.general.string = exportedJson
                store.showToast("Đã sao chép cấu hình JSON.", kind: .success, symbolName: "doc.on.doc.fill")
            })
        }
    }

    private var remoteUrlSyncCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Đồng bộ từ GitHub Gist / URL", systemImage: "icloud.and.arrow.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                if !store.lastSyncStatus.isEmpty {
                    Text(store.lastSyncStatus)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppPalette.emeraldAccent)
                }
            }

            Text("Tự động lấy danh sách máy tính, token, ứng dụng và liên kết từ file dashboard_config.json.")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.66))

            HStack(spacing: 8) {
                TextField("https://gist.githubusercontent.com/...", text: $urlInput)
                    .focused($focusedField, equals: .url)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .font(.caption.monospaced())
                    .foregroundStyle(.white)

                Button {
                    if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !clip.isEmpty {
                        urlInput = clip
                    }
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.skyAccent)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .flatInnerChipSurface(cornerRadius: 12)

            Toggle(isOn: Binding(
                get: { store.autoSyncOnlineConfig },
                set: { store.updateSettings(autoSync: $0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tự động đồng bộ khi mở app")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    Text("Cập nhật danh sách máy mới nhất từ URL ở trên.")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.58))
                }
            }
            .tint(AppPalette.skyAccent)

            LiquidGlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        focusedField = nil
                        Task { _ = await store.syncConfigFromUrl(urlInput, silent: false) }
                    } label: {
                        HStack(spacing: 6) {
                            if store.isSyncing {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(.white)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            Text(store.isSyncing ? "Đang đồng bộ..." : "Tải & Đồng bộ ngay")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                    }
                    .liquidGlassButton(prominent: true, tint: AppPalette.prominentBlue)
                    .disabled(store.isSyncing)

                    Button {
                        store.updateSettings(syncUrl: urlInput)
                        focusedField = nil
                        store.showToast("Đã lưu đường dẫn đồng bộ.", kind: .success, symbolName: "checkmark.circle.fill")
                    } label: {
                        Label("Lưu URL", systemImage: "bookmark")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.vertical, 4)
                    }
                    .liquidGlassButton(prominent: false)
                }
            }
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private var manualJsonImportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Nhập / Dán JSON trực tiếp", systemImage: "curlybraces")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            Text("Dán nội dung từ tệp dashboard_config.json của máy Windows để áp dụng ngay.")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.66))

            ZStack(alignment: .topLeading) {
                if jsonInput.isEmpty {
                    Text("{\n  \"token\": \"...\",\n  \"hosts\": [ ... ]\n}")
                        .font(.caption.monospaced())
                        .foregroundStyle(Color.white.opacity(0.28))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                }

                TextEditor(text: $jsonInput)
                    .focused($focusedField, equals: .json)
                    .scrollContentBackground(.hidden)
                    .font(.caption.monospaced())
                    .foregroundStyle(.white)
                    .frame(minHeight: 160, maxHeight: 220)
                    .padding(8)
            }
            .flatInnerChipSurface(cornerRadius: 12)

            LiquidGlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        if let clip = UIPasteboard.general.string {
                            jsonInput = clip
                        } else {
                            store.showToast("Khay nhớ tạm đang trống.", kind: .info, symbolName: "info.circle")
                        }
                    } label: {
                        Label("Dán", systemImage: "doc.on.clipboard")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .liquidGlassButton(prominent: false)

                    Button {
                        jsonInput = ""
                        focusedField = nil
                    } label: {
                        Label("Xóa", systemImage: "xmark.circle")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .liquidGlassButton(prominent: false)

                    Spacer()

                    Button {
                        focusedField = nil
                        let result = store.importConfigJson(jsonInput, showToastOnResult: true)
                        if result.success {
                            Task { await store.refreshAll() }
                        }
                    } label: {
                        Label("Áp dụng JSON", systemImage: "checkmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .liquidGlassButton(prominent: true, tint: AppPalette.prominentEmerald)
                    .disabled(jsonInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }

    private var backupAndRestoreCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Sao lưu & Khôi phục", systemImage: "externaldrive.badge.timemachine")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            LiquidGlassGroup(spacing: 10) {
                VStack(spacing: 10) {
                    Button {
                        Task { _ = await store.loadBundledConfig() }
                    } label: {
                        HStack {
                            Label("Tải cấu hình mặc định trong app", systemImage: "arrow.uturn.backward.circle")
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.5))
                        }
                        .foregroundStyle(.white)
                        .padding(.vertical, 4)
                    }
                    .liquidGlassButton(prominent: false)

                    Button {
                        exportedJson = store.exportConfigJson()
                        showExportSheet = true
                    } label: {
                        HStack {
                            Label("Xem & Sao chép JSON cấu hình hiện tại", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.5))
                        }
                        .foregroundStyle(.white)
                        .padding(.vertical, 4)
                    }
                    .liquidGlassButton(prominent: false, tint: AppPalette.indigoAccent)
                }
            }
        }
        .padding(16)
        .flatScrollCardSurface(cornerRadius: 18)
    }
}

private struct ExportJsonSheet: View {
    @Environment(\.dismiss) private var dismiss
    let jsonText: String
    let onCopy: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackdropView()

                ScrollView {
                    Text(jsonText)
                        .font(.caption.monospaced())
                        .foregroundStyle(.white.opacity(0.92))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .flatScrollCardSurface(cornerRadius: 16)
                        .padding(16)
                        .padding(.bottom, 24)
                }
            }
            .navigationTitle("Cấu hình JSON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: jsonText) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Sao chép") {
                        onCopy()
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
