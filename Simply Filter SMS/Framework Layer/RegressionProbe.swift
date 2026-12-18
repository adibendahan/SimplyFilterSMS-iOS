//
//  RegressionProbe.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

#if DEBUG
import Foundation
import Observation

@MainActor
@Observable
final class RegressionProbe {
    static let shared = RegressionProbe()

    let isEnabled: Bool
    private(set) var report = ""

    enum Counter: String {
        case viewModelStarted = "started"
        case viewModelAlive = "alive"
        case loggedError = "loggedErrors"
        case toastRequested = "toastRequested"
        case toastShown = "toastShown"
        case toastDropped = "toastDropped"
    }

    //MARK: - Initialization -
    private init() {
        self.isEnabled = ProcessInfo.processInfo.isUsingRegressionProbe
    }


    //MARK: - Public API -
    func start() {
        guard self.isEnabled else { return }
        Log.observePersistedLines { source in
            RegressionProbe.recordFromAnyThread(.loggedError, subject: source, change: 1)
        }
        Log.debug("regression probe on")
    }

    func record(_ counter: Counter, subject: String, change: Int) {
        guard self.isEnabled else { return }
        let key = "\(counter.rawValue).\(subject)"
        let count = self.counts[key, default: 0] + change
        self.counts[key] = count
        self.report = self.makeReport()
    }

    nonisolated static func recordFromAnyThread(_ counter: Counter, subject: String, change: Int) {
        Task { @MainActor in
            RegressionProbe.shared.record(counter, subject: subject, change: change)
        }
    }

    nonisolated static func subject(for type: Any.Type) -> String {
        let fullName = String(reflecting: type)
        let parts = fullName.split(separator: ".")
        let name = parts.dropFirst().joined(separator: ".")
        return name
    }


    //MARK: - Private -
    @ObservationIgnored private var counts: [String: Int] = [:]

    private func makeReport() -> String {
        let keys = self.counts.keys.sorted()
        let pairs = keys.map { key in
            return "\(key)=\(self.counts[key, default: 0])"
        }
        let report = pairs.joined(separator: ";")
        return report
    }
}
#endif // DEBUG
