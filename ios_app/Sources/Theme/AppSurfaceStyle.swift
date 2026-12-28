import SwiftUI

enum AppPalette {
    static let canvasBase = Color(red: 0.045, green: 0.068, blue: 0.115)
    static let canvasDeep = Color(red: 0.025, green: 0.038, blue: 0.072)

    static let skyAccent = Color(red: 0.22, green: 0.74, blue: 0.97)
    static let emeraldAccent = Color(red: 0.06, green: 0.73, blue: 0.51)
    static let amberAccent = Color(red: 0.96, green: 0.62, blue: 0.04)
    static let redAccent = Color(red: 0.94, green: 0.27, blue: 0.27)
    static let purpleAccent = Color(red: 0.66, green: 0.33, blue: 0.97)
    static let indigoAccent = Color(red: 0.39, green: 0.40, blue: 0.95)
    static let prominentBlue = Color(red: 0.04, green: 0.48, blue: 0.86)
    static let prominentEmerald = Color(red: 0.04, green: 0.56, blue: 0.40)
}

struct AppBackdropView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.canvasBase, AppPalette.canvasDeep],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    AppPalette.skyAccent.opacity(0.14),
                    AppPalette.indigoAccent.opacity(0.06),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 360
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    AppPalette.emeraldAccent.opacity(0.09),
                    .clear
                ],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 320
            )
            .ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }
}

extension View {
    /// Non-glass translucent card surface for scrolled list items (avoids nested glass).
    func flatScrollCardSurface(
        cornerRadius: CGFloat = 16,
        strokeColor: Color = Color.white.opacity(0.08),
        fillOpacity: Double = 0.92
    ) -> some View {
        self.background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(white: 0.12).opacity(fillOpacity))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(strokeColor, lineWidth: 0.8)
                }
        )
    }

    func flatInnerChipSurface(cornerRadius: CGFloat = 10) -> some View {
        self.background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.07), lineWidth: 0.6)
                }
        )
    }
}
