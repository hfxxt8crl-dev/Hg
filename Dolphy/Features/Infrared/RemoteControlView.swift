import SwiftUI

struct RemoteControlView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var library: IRLibrary
    @StateObject private var transmitter = IRTransmitter.shared
    let file: IRRemoteFile

    @State private var commands: [IRCommand] = []

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if commands.isEmpty {
                    Text("This remote has no transmittable records")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.5))
                        .padding(.top, 40)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                        ForEach(commands) { command in
                            button(for: command)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(file.model)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            commands = library.commands(for: file)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Text(transmitter.active.name).font(.caption2).foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    private func button(for command: IRCommand) -> some View {
        let fav = IRFavorite(category: file.category, brand: file.brand, model: file.model,
                             command: command.name, frequency: command.frequency, raw: command.raw)
        let isFav = state.isFavorite(fav)
        return Button {
            transmitter.send(command) { message in state.showToast(message) }
            state.markSent(fav)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(command.name)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: isFav ? "star.fill" : "star")
                        .font(.caption)
                        .foregroundStyle(isFav ? DolphyTheme.accent : .white.opacity(0.35))
                        .contentShape(Rectangle())
                        .onTapGesture { state.toggleFavorite(fav) }
                }
                Text("\(command.protocolName ?? "RAW") · \(command.prettyFrequency)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DolphyTheme.card())
        }
        .buttonStyle(.plain)
    }
}
