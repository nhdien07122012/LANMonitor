import SwiftUI

struct HostCardView: View {
    let host: HostModel
    let state: HostRuntimeState
    let onQuickControl: () -> Void
    let onRetry: () -> Void

    private var diskBarColor: Color {
        guard let metrics = state.metrics else { return AppPalette.skyAccent }
        if metrics.diskPercent >= 90 { return AppPalette.redAccent }
        if metrics.diskPercent >= 75 { return AppPalette.amberAccent }
        return AppPalette.skyAccent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerRow

            if state.isOnline, let metrics = state.metrics {
                onlineMetricsContent(metrics)
            } else if state.isLoading && state.metrics == nil {
                loadingRow
            } else {
                offlineContent
            }
        }
        .padding(14)
        .flatScrollCardSurface(
            cornerRadius: 18,
            strokeColor: state.isOnline
                ? Color.white.opacity(0.11)
                : AppPalette.redAccent.opacity(0.24)
        )
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(state.isOnline ? AppPalette.emeraldAccent : AppPalette.redAccent)
                        .frame(width: 9, height: 9)
                        .shadow(
                            color: (state.isOnline ? AppPalette.emeraldAccent : AppPalette.redAccent).opacity(0.65),
                            radius: 4
                        )

                    Text(host.name)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                HStack(spacing: 8) {
                    Text(host.cleanIp)
                        .font(.caption2.monospaced())
                        .foregroundStyle(Color.white.opacity(0.78))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .flatInnerChipSurface(cornerRadius: 6)

                    if state.isOnline, let metrics = state.metrics {
                        HStack(spacing: 3) {
                            Image(systemName: "clock")
                                .font(.system(size: 10))
                                .foregroundStyle(Color.white.opacity(0.55))
                            Text(metrics.formattedUptime)
                                .font(.caption2.weight(.medium).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.72))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                }
            }

            Spacer(minLength: 6)

            Button {
                onQuickControl()
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.78))
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Điều khiển nhanh \(host.name)")
        }
    }

    @ViewBuilder
    private func onlineMetricsContent(_ metrics: MetricsModel) -> some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(spacing: 10) {
                RingGaugeView(
                    title: "CPU",
                    value: metrics.cpuPercent,
                    subtitle: nil,
                    baseColor: AppPalette.skyAccent,
                    size: 54,
                    lineWidth: 5.5
                )

                RingGaugeView(
                    title: "RAM",
                    value: metrics.ramPercent,
                    subtitle: nil,
                    baseColor: AppPalette.emeraldAccent,
                    size: 54,
                    lineWidth: 5.5
                )
            }

            VStack(alignment: .leading, spacing: 9) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Label("Ổ đĩa", systemImage: "internaldrive")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.68))
                            .lineLimit(1)
                        Spacer()
                        Text("\(Int(metrics.diskPercent.rounded()))%")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(diskBarColor)
                                .frame(width: max(4, geo.size.width * min(max(metrics.diskPercent / 100.0, 0), 1)))
                        }
                    }
                    .frame(height: 5)
                }

                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(AppPalette.skyAccent)
                        Text(MetricsModel.formatSpeed(metrics.downloadBps))
                            .font(.caption2.weight(.medium).monospacedDigit())
                            .foregroundStyle(Color.white.opacity(0.88))
                            .lineLimit(1)
                            .allowsTightening(true)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(AppPalette.emeraldAccent)
                        Text(MetricsModel.formatSpeed(metrics.uploadBps))
                            .font(.caption2.weight(.medium).monospacedDigit())
                            .foregroundStyle(Color.white.opacity(0.88))
                            .lineLimit(1)
                            .allowsTightening(true)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }

        if let firstGpu = metrics.gpus.first {
            HStack(spacing: 10) {
                Label(firstGpu.name, systemImage: "display")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer()

                Text("\(Int(firstGpu.load.rounded()))%")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(AppPalette.purpleAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if firstGpu.temperature > 0 {
                    Text("\(Int(firstGpu.temperature.rounded()))°C")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(firstGpu.temperature >= 80 ? AppPalette.amberAccent : Color.white.opacity(0.72))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .flatInnerChipSurface(cornerRadius: 8)
        }
    }

    private var loadingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .tint(AppPalette.skyAccent)
            Text("Đang kiểm tra kết nối đến \(host.cleanIp)...")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.68))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .flatInnerChipSurface(cornerRadius: 10)
    }

    private var offlineContent: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(AppPalette.redAccent)

            Text(state.errorMessage ?? "Không thể kết nối đến Agent")
                .font(.caption)
                .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.72))
                .lineLimit(2)

            Spacer(minLength: 4)

            Button {
                onRetry()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(6)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Thử kết nối lại \(host.name)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(AppPalette.redAccent.opacity(0.11))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(AppPalette.redAccent.opacity(0.24), lineWidth: 0.7)
                }
        )
    }
}
