import SwiftUI
import CoreNFC

struct NFCHubView: View {
    @EnvironmentObject private var state: AppState
    @StateObject private var nfc = NFCService.shared
    @State private var writeText = "https://example.com"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SectionHeader("NFC", subtitle: nfc.status)

                    DolphyCard(title: "Read tag", systemImage: "wave.3.right") {
                        DolphyPrimaryButton(title: "Scan NDEF tag", systemImage: "dot.radiowaves.left.and.right") {
                            nfc.beginScan()
                        }
                        if let entry = nfc.lastEntry {
                            InfoRow(label: "UID", value: entry.identifier)
                            ForEach(Array(entry.records.enumerated()), id: \.offset) { _, record in
                                Text(record).font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(3)
                            }
                        }
                    }

                    DolphyCard(title: "Write tag", systemImage: "square.and.pencil") {
                        TextField("Text or URL", text: $writeText)
                            .textFieldStyle(.roundedBorder)
                        HStack(spacing: 10) {
                            DolphyPrimaryButton(title: "Write URL", systemImage: "link") {
                                if let message = nfc.makeURLMessage(writeText) { nfc.beginWrite(message: message) }
                            }
                            DolphyPrimaryButton(title: "Write text", systemImage: "textformat") {
                                nfc.beginWrite(message: nfc.makeTextMessage(writeText))
                            }
                        }
                    }

                    DolphyCard(title: "History", systemImage: "clock.arrow.circlepath") {
                        if state.nfcHistory.isEmpty {
                            Text("No scans yet").font(.footnote).foregroundStyle(.white.opacity(0.5))
                        } else {
                            ForEach(state.nfcHistory.prefix(20)) { entry in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.identifier).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                                    Text(entry.records.joined(separator: " · ")).font(.caption2).foregroundStyle(.white.opacity(0.45)).lineLimit(2)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
            .onChange(of: nfc.lastEntry) { _, entry in
                if let entry { state.addNFCHistory(entry) }
            }
        }
    }
}
