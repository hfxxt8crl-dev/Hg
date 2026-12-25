import SwiftUI

@main
struct DolphyApp: App {
    @StateObject private var state = AppState.shared
    @StateObject private var irLibrary = IRLibrary.shared
    @StateObject private var bleController = BLEController.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .environmentObject(irLibrary)
                .environmentObject(bleController)
                .preferredColorScheme(state.colorScheme.swiftUIValue)
                .tint(DolphyTheme.accent)
                .onAppear {
                    state.bootstrap()
                    irLibrary.loadIfNeeded()
                }
                .onOpenURL { url in
                    state.handleDeepLink(url)
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var state: AppState
    @State private var showSplash = true

    var body: some View {
        ZStack {
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .task {
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        withAnimation(.easeOut(duration: 0.5)) { showSplash = false }
                    }
            } else {
                HomeView()
            }
        }
    }
}

struct SplashView: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        ZStack {
            DolphyTheme.backgroundGradient.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 72, weight: .thin))
                    .foregroundStyle(DolphyTheme.accent)
                    .scaleEffect(1 + 0.08 * sin(phase))
                Text("Dolphy")
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Text("IR · BLE · NFC · Network · Plugins")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { phase = .pi }
        }
    }
}
