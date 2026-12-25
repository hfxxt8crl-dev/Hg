import SwiftUI

struct IRRemotesView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var library: IRLibrary
    @StateObject private var transmitter = IRTransmitter.shared
    @State private var showTransmitterSetup = false
    @State private var path: [IRRemoteFile] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    header

                    if !state.irFavorites.isEmpty {
                        favoritesSection
                    }
                    if !state.recentCommands.isEmpty {
                        recentsSection
                    }
                    if !library.searchText.isEmpty {
                        searchSection
                    } else {
                        browseSection
                    }
                }
                .padding(16)
            }
            .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $library.searchText, prompt: "Search brand or model")
            .navigationDestination(for: IRRemoteFile.self) { file in
                RemoteControlView(file: file)
            }
            .sheet(isPresented: $showTransmitterSetup) {
                TransmitterSetupView(transmitter: transmitter)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            SectionHeader("Infrared", subtitle: "\(library.fileCount) remotes · \(library.categories.count) categories")
            HStack(spacing: 10) {
                StatusPill(text: transmitter.active.isReady ? "\(transmitter.active.name) ready" : "\(transmitter.active.name) idle",
                           active: transmitter.active.isReady)
                Spacer()
                Button {
                    showTransmitterSetup = true
                } label: {
                    Label("Output", systemImage: "slider.horizontal.3")
                        .font(.caption.weight(.semibold))
                }
                .tint(DolphyTheme.accent)
            }
        }
    }

    private var favoritesSection: some View {
        DolphyCard(title: "Favorites", systemImage: "star.fill") {
            ForEach(state.irFavorites.prefix(6)) { fav in
                Button {
                    let cmd = IRCommand(name: fav.command, kind: .raw, frequency: fav.frequency,
                                        dutyCycle: 0.33, raw: fav.raw)
                    transmitter.send(cmd) { message in state.showToast(message) }
                    state.markSent(fav)
                } label: {
                    HStack {
                        Text("\(fav.brand) · \(fav.command)")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Image(systemName: "paperplane.fill").foregroundStyle(DolphyTheme.accent)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var recentsSection: some View {
        DolphyCard(title: "Recent", systemImage: "clock.arrow.circlepath") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(state.recentCommands.prefix(10)) { item in
                        Text("\(item.brand) \(item.command)")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
        }
    }

    private var searchSection: some View {
        DolphyCard(title: "Results", systemImage: "magnifyingglass") {
            if library.searchResults.isEmpty {
                Text("Nothing matched that search").font(.footnote).foregroundStyle(.white.opacity(0.5))
            } else {
                ForEach(library.searchResults.prefix(60)) { file in
                    NavigationLink(value: file) {
                        ModelRow(file: file)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var browseSection: some View {
        VStack(spacing: 16) {
            ForEach(library.categories, id: \.self) { category in
                NavigationLink {
                    BrandListView(category: category)
                } label: {
                    HStack {
                        Image(systemName: icon(for: category))
                            .foregroundStyle(DolphyTheme.accent)
                            .frame(width: 26)
                        Text(category).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                        Spacer()
                        Text("\(library.brands(in: category).count)")
                            .font(.caption).foregroundStyle(.white.opacity(0.45))
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.white.opacity(0.35))
                    }
                    .padding(14)
                    .background(DolphyTheme.card())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func icon(for category: String) -> String {
        let lower = category.lowercased()
        if lower.contains("tv") { return "tv" }
        if lower.contains("ac") || lower.contains("condition") { return "wind" }
        if lower.contains("audio") { return "hifispeaker" }
        if lower.contains("fan") { return "fanblades" }
        if lower.contains("light") { return "lightbulb" }
        return "dot.radiowaves.left.and.right"
    }
}

struct ModelRow: View {
    let file: IRRemoteFile

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(file.model).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                Text("\(file.category) · \(file.brand)").font(.caption2).foregroundStyle(.white.opacity(0.45))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.white.opacity(0.3))
        }
        .padding(.vertical, 4)
    }
}

struct BrandListView: View {
    @EnvironmentObject private var library: IRLibrary
    let category: String

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(library.brands(in: category), id: \.self) { brand in
                    NavigationLink {
                        ModelListView(category: category, brand: brand)
                    } label: {
                        HStack {
                            Text(brand).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.9))
                            Spacer()
                            Text("\(library.models(category: category, brand: brand).count)")
                                .font(.caption).foregroundStyle(.white.opacity(0.45))
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.white.opacity(0.3))
                        }
                        .padding(14)
                        .background(DolphyTheme.card())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(category)
    }
}

struct ModelListView: View {
    @EnvironmentObject private var library: IRLibrary
    let category: String
    let brand: String

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(library.models(category: category, brand: brand)) { file in
                    NavigationLink(value: file) {
                        HStack {
                            Text(file.model).font(.subheadline).foregroundStyle(.white.opacity(0.9))
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.white.opacity(0.3))
                        }
                        .padding(14)
                        .background(DolphyTheme.card())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(brand)
    }
}

struct TransmitterSetupView: View {
    @ObservedObject var transmitter: IRTransmitter
    @Environment(\.dismiss) private var dismiss
    @State private var hostInput: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Output") {
                    ForEach(Array(transmitter.transports.enumerated()), id: \.offset) { index, transport in
                        Button {
                            transmitter.activeIndex = index
                        } label: {
                            HStack {
                                Text(transport.name)
                                Spacer()
                                if transmitter.activeIndex == index {
                                    Image(systemName: "checkmark").foregroundStyle(DolphyTheme.accent)
                                }
                            }
                        }
                    }
                }
                Section("iTach host") {
                    TextField("192.168.1.50", text: $hostInput)
                        .keyboardType(.numbersAndPunctuation)
                        .onAppear { hostInput = transmitter.iTach()?.host ?? "" }
                    Button("Save host") {
                        transmitter.iTach()?.configure(host: hostInput.trimmingCharacters(in: .whitespaces))
                    }
                }
                Section {
                    Text(transmitter.lastResult.isEmpty ? "No command sent yet" : transmitter.lastResult)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("IR output")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
