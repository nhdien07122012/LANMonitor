import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case dashboard
    case sync
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Giám sát"
        case .sync: return "Đồng bộ"
        case .settings: return "Cài đặt"
        }
    }

    var symbolName: String {
        switch self {
        case .dashboard: return "desktopcomputer"
        case .sync: return "arrow.triangle.2.circlepath"
        case .settings: return "gearshape"
        }
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = MonitorStore()
    @State private var selectedTab: AppTab = .dashboard

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                ForEach(AppTab.allCases) { tab in
                    Tab(tab.title, systemImage: tab.symbolName, value: tab) {
                        NavigationStack {
                            tabContent(for: tab)
                        }
                    }
                }
            }
            .tint(AppPalette.skyAccent)

            if let toast = store.toastBanner {
                toastOverlay(toast)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 92)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(50)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            store.startIfNeeded()
        }
        .onChange(of: scenePhase) { _, newPhase in
            store.handleScenePhase(newPhase)
        }
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .dashboard:
            DashboardView(store: store) {
                selectedTab = .sync
            }
        case .sync:
            ConfigSyncView(store: store)
        case .settings:
            SettingsView(store: store)
        }
    }

    @ViewBuilder
    private func toastOverlay(_ toast: ToastBanner) -> some View {
        let tintColor: Color = {
            switch toast.kind {
            case .success: return AppPalette.emeraldAccent
            case .error: return AppPalette.redAccent
            case .info: return AppPalette.skyAccent
            }
        }()

        HStack(spacing: 8) {
            Image(systemName: toast.symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tintColor)

            Text(toast.message)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .liquidGlassCapsule(tint: tintColor.opacity(0.45))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
    }
}
