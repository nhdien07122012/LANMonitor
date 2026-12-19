import SwiftUI

struct AddHostSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: MonitorStore

    @State private var name: String = ""
    @State private var ip: String = ""
    @State private var portText: String = "8765"
    @State private var token: String = ""

    private var isValid: Bool {
        !ip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackdropView()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Thông tin máy tính", systemImage: "desktopcomputer.and.arrow.down")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)

                            fieldRow(
                                title: "Tên hiển thị",
                                prompt: "VD: Máy cơ quan, Server TX3",
                                systemImage: "tag",
                                text: $name
                            )

                            fieldRow(
                                title: "Địa chỉ IP (LAN hoặc Tailscale)",
                                prompt: "VD: 100.66.18.111 hoặc 192.168.1.50",
                                systemImage: "network",
                                text: $ip,
                                keyboard: .URL
                            )

                            fieldRow(
                                title: "Cổng dịch vụ Agent",
                                prompt: "8765",
                                systemImage: "antenna.radiowaves.left.and.right",
                                text: $portText,
                                keyboard: .numberPad
                            )

                            fieldRow(
                                title: "Token riêng (để trống nếu dùng Token chung)",
                                prompt: "Mặc định dùng Token trong Cài đặt",
                                systemImage: "key",
                                text: $token
                            )
                        }
                        .padding(16)
                        .flatScrollCardSurface(cornerRadius: 18)

                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(AppPalette.skyAccent)
                            Text("Đảm bảo Agent (Windows hoặc Linux) đang chạy ở cổng 8765 và Tailscale đã được bật trên cả hai thiết bị.")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.72))
                        }
                        .padding(14)
                        .flatScrollCardSurface(cornerRadius: 14)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Thêm máy mới")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Thêm") {
                        let parsedPort = Int(portText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 8765
                        store.addHost(
                            name: name,
                            ip: ip,
                            port: parsedPort > 0 ? parsedPort : 8765,
                            token: token
                        )
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private func fieldRow(
        title: String,
        prompt: String,
        systemImage: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.68))

            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .foregroundStyle(AppPalette.skyAccent)
                    .frame(width: 18)

                TextField(prompt, text: text)
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .flatInnerChipSurface(cornerRadius: 12)
        }
    }
}
