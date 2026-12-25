import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @State private var showResetConfirm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SectionHeader("Settings", subtitle: "Appearance, storage and diagnostics")

                    DolphyCard(title: "Appearance", systemImage: "paintpalette") {
                        Picker("Appearance", selection: $state.appearance) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    DolphyCard(title: "Feedback", systemImage: "hand.tap") {
                        Toggle("Haptic feedback", isOn: $state.hapticsEnabled)
                            .tint(DolphyTheme.accent)
                    }

                    DolphyCard(title: "Data", systemImage: "internaldrive") {
                        HStack {
                            Text("IR favorites").foregroundStyle(.white.opacity(0.8))
                            Spacer()
                            Text("\(state.irFavorites.count)").foregroundStyle(DolphyTheme.accent)
                        }
                        HStack {
                            Text("Recent commands").foregroundStyle(.white.opacity(0.8))
                            Spacer()
                            Text("\(state.recentCommands.count)").foregroundStyle(DolphyTheme.accent)
                        }
                        HStack {
                            Text("NFC history").foregroundStyle(.white.opacity(0.8))
                            Spacer()
                            Text("\(state.nfcHistory.count)").foregroundStyle(DolphyTheme.accent)
                        }
                        DolphyPrimaryButton(title: "Clear cached data", systemImage: "trash", tint: DolphyTheme.danger) {
                            showResetConfirm = true
                        }
                    }

                    DolphyCard(title: "About", systemImage: "info.circle") {
                        InfoRow(label: "Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.8.0")
                        InfoRow(label: "Platform", value: "iOS")
                        InfoRow(label: "Port", value: "Android 2.8 → iOS (full)")
                    }
                }
                .padding(16)
            }
            .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Clear cached data?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Clear", role: .destructive) {
                    state.irFavorites.removeAll()
                    state.recentCommands.removeAll()
                    state.nfcHistory.removeAll()
                    state.showToast("Cache cleared")
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label).foregroundStyle(.white.opacity(0.8))
            Spacer()
            Text(value).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
        }
        .font(.subheadline)
    }
}
