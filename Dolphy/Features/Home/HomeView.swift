import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ZStack {
            DolphyTheme.backgroundGradient.ignoresSafeArea()
            TabView(selection: $state.selectedTab) {
                IRRemotesView()
                    .tabItem { Label("Infrared", systemImage: "dot.radiowaves.left.and.right") }
                    .tag(DolphyTab.infrared)

                BluetoothHubView()
                    .tabItem { Label("Bluetooth", systemImage: "antenna.radiowaves.left.and.right") }
                    .tag(DolphyTab.bluetooth)

                NFCHubView()
                    .tabItem { Label("NFC", systemImage: "wave.3.right.circle") }
                    .tag(DolphyTab.nfc)

                NetworkHubView()
                    .tabItem { Label("Network", systemImage: "wifi.router") }
                    .tag(DolphyTab.network)

                ToolsHubView()
                    .tabItem { Label("Tools", systemImage: "square.grid.2x2") }
                    .tag(DolphyTab.tools)

                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(DolphyTab.settings)
            }
            .tint(DolphyTheme.accent)

            if let toast = state.toast {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 70)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .animation(.easeInOut, value: state.toast)
            }
        }
    }
}

struct SectionHeader: View {
    let title: String
    let subtitle: String?

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
