import SwiftUI

struct RingGaugeView: View {
    let title: String
    let value: Double
    let subtitle: String?
    let baseColor: Color
    var size: CGFloat = 62
    var lineWidth: CGFloat = 6

    private var clampedProgress: Double {
        min(max(value / 100.0, 0), 1.0)
    }

    private var activeColor: Color {
        if value >= 85 { return AppPalette.redAccent }
        if value >= 70 { return AppPalette.amberAccent }
        return baseColor
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: lineWidth)

                Circle()
                    .trim(from: 0, to: clampedProgress)
                    .stroke(
                        AngularGradient(
                            colors: [activeColor.opacity(0.75), activeColor],
                            center: .center,
                            startAngle: .degrees(-90),
                            endAngle: .degrees(270)
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.45), value: clampedProgress)

                Text("\(Int(value.rounded()))%")
                    .font(.system(size: size * 0.24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: size, height: size)

            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.72))
                .lineLimit(1)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}
