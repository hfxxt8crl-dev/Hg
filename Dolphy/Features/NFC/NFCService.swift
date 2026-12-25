import Foundation
import CoreNFC

struct NFCHistoryEntry: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var date: Date = Date()
    var identifier: String
    var technologies: [String]
    var records: [String]
}

final class NFCService: NSObject, ObservableObject {
    static let shared = NFCService()

    @Published private(set) var isScanning = false
    @Published private(set) var status = "Idle"
    @Published private(set) var lastEntry: NFCHistoryEntry?
    @Published private(set) var isWriting = false

    private var session: NFCNDEFReaderSession?
    private var pendingWrite: NFCNDEFMessage?

    var isAvailable: Bool { NFCNDEFReaderSession.readingAvailable }

    func beginScan() {
        guard NFCNDEFReaderSession.readingAvailable else {
            status = "NFC reading is unavailable on this device"
            return
        }
        isScanning = true
        isWriting = false
        pendingWrite = nil
        session = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: true)
        session?.alertMessage = "Hold the iPhone near an NDEF tag"
        session?.begin()
        status = "Scanning"
    }

    func beginWrite(message: NFCNDEFMessage) {
        guard NFCNDEFReaderSession.readingAvailable else {
            status = "NFC writing is unavailable on this device"
            return
        }
        pendingWrite = message
        isScanning = true
        isWriting = true
        session = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
        session?.alertMessage = "Hold the iPhone near the tag to write"
        session?.begin()
        status = "Writing"
    }

    func makeURLMessage(_ text: String) -> NFCNDEFMessage? {
        guard let url = URL(string: text) else { return nil }
        let payload = NFCNDEFPayload.wellKnownTypeURIPayload(url: url)
        return payload.map { NFCNDEFMessage(records: [$0]) }
    }

    func makeTextMessage(_ text: String) -> NFCNDEFMessage {
        let payload = NFCNDEFPayload.wellKnownTypeTextPayload(string: text, locale: Locale(identifier: "en"))!
        return NFCNDEFMessage(records: [payload])
    }

    private static func identifier(for tag: NFCNDEFTag) -> String {
        let data: Data?
        if let tag = tag as? NFCISO7816Tag {
            data = tag.identifier
        } else if let tag = tag as? NFCMiFareTag {
            data = tag.identifier
        } else if let tag = tag as? NFCISO15693Tag {
            data = tag.identifier
        } else if let tag = tag as? NFCFeliCaTag {
            data = tag.currentIDm
        } else {
            data = nil
        }
        return data?.map { String(format: "%02X", $0) }.joined() ?? "-"
    }
}

extension NFCService: NFCNDEFReaderSessionDelegate {
    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        DispatchQueue.main.async {
            self.isScanning = false
            if let nfcError = error as? NFCReaderError, nfcError.code == .readerSessionInvalidationErrorFirstNDEFTagRead {
                self.status = "Tag read complete"
            } else {
                self.status = error.localizedDescription
            }
        }
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        let records = messages.flatMap { $0.records }.map { record -> String in
            if let text = String(data: record.payload, encoding: .utf8) { return text }
            return record.payload.map { String(format: "%02X", $0) }.joined()
        }
        let entry = NFCHistoryEntry(identifier: "-", technologies: ["NDEF"], records: records)
        DispatchQueue.main.async {
            self.lastEntry = entry
            self.status = "Read \(records.count) record(s)"
        }
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        guard let tag = tags.first else { return }
        session.connect(to: tag) { error in
            if let error { session.invalidate(errorMessage: error.localizedDescription); return }

            tag.queryNDEFStatus { status, capacity, error in
                if let error { session.invalidate(errorMessage: error.localizedDescription); return }

                if let pending = self.pendingWrite {
                    guard status == .readWrite else {
                        session.invalidate(errorMessage: "Tag is read-only")
                        return
                    }
                    tag.writeNDEF(pending) { writeError in
                        if let writeError {
                            session.invalidate(errorMessage: writeError.localizedDescription)
                        } else {
                            session.alertMessage = "Write complete"
                            session.invalidate()
                        }
                    }
                    return
                }

                // Read path
                tag.readNDEF { message, readError in
                    if let readError {
                        session.invalidate(errorMessage: readError.localizedDescription)
                        return
                    }
                    let records = (message?.records ?? []).map { record -> String in
                        if let text = String(data: record.payload, encoding: .utf8) { return text }
                        return record.payload.map { String(format: "%02X", $0) }.joined()
                    }
                    let entry = NFCHistoryEntry(identifier: Self.identifier(for: tag),
                                                technologies: ["NDEF"],
                                                records: records)
                    DispatchQueue.main.async {
                        self.lastEntry = entry
                        self.status = "Read \(records.count) record(s), capacity \(capacity) bytes"
                    }
                    session.alertMessage = "Tag read"
                    session.invalidate()
                }
            }
        }
    }
}
