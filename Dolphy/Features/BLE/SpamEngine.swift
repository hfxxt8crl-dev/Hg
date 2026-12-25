import Foundation
import Combine

enum SpamMode: String, CaseIterable, Identifiable {
    case apple, fastPair, easySetup, swiftPair, vivo, xiaomi, beacon, tracker, mixed
    var id: String { rawValue }

    var title: String {
        switch self {
        case .apple: return "Apple Continuity"
        case .fastPair: return "Google Fast Pair"
        case .easySetup: return "Google Easy Setup"
        case .swiftPair: return "Microsoft Swift Pair"
        case .vivo: return "Vivo Quick"
        case .xiaomi: return "Xiaomi Quick Connect"
        case .beacon: return "iBeacon"
        case .tracker: return "Tracker"
        case .mixed: return "Mixed storm"
        }
    }
}

final class SpamEngine: ObservableObject {
    static let shared = SpamEngine()

    @Published private(set) var isRunning = false
    @Published private(set) var cycles = 0
    @Published private(set) var currentTitle = "-"
    @Published var mode: SpamMode = .mixed { didSet { if isRunning { restart() } } }
    @Published var intervalMs: Int = 120

    private var timer: Timer?
    private var index = 0
    private var payloads: [BLEAdvertisement] = []

    private init() {}

    func payloads(for mode: SpamMode) -> [BLEAdvertisement] {
        let all = BLEAdvertisementBuilder.catalogue()
        switch mode {
        case .apple: return all.filter { $0.title.hasPrefix("Apple") }
        case .fastPair: return all.filter { $0.title.hasPrefix("Fast Pair") }
        case .easySetup: return all.filter { $0.title.contains("Easy Setup") }
        case .swiftPair: return all.filter { $0.title.contains("Swift Pair") }
        case .vivo: return all.filter { $0.title.contains("Vivo") }
        case .xiaomi: return all.filter { $0.title.contains("Xiaomi") }
        case .beacon: return all.filter { $0.title.contains("iBeacon") }
        case .tracker: return all.filter { $0.title.contains("Tracker") }
        case .mixed: return all
        }
    }

    func start() {
        guard !isRunning else { return }
        payloads = payloads(for: mode)
        guard !payloads.isEmpty else { return }
        index = 0
        cycles = 0
        isRunning = true
        BLEController.shared.activate()
        BLEController.shared.updateStateName("Advertising \(mode.title)")
        schedule()
    }

    func stop() {
        isRunning = false
        timer?.invalidate()
        timer = nil
        BLEController.shared.stopAdvertising()
        BLEController.shared.updateStateName("Idle")
    }

    private func restart() {
        stop()
        start()
    }

    private func schedule() {
        timer?.invalidate()
        let interval = max(0.05, Double(intervalMs) / 1000.0)
        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer = newTimer
        RunLoop.main.add(newTimer, forMode: .common)
    }

    private func tick() {
        guard isRunning, !payloads.isEmpty else { return }
        let payload = payloads[index % payloads.count]
        BLEController.shared.startAdvertising(payload, name: payload.localName)
        currentTitle = payload.title
        index += 1
        if index % payloads.count == 0 { cycles += 1 }
    }
}
