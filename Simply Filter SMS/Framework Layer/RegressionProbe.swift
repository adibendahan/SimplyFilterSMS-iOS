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
    }

    //MARK: - Initialization -
    private init() {
        self.isEnabled = ProcessInfo.processInfo.isUsingRegressionProbe
        guard self.isEnabled else { return }
        Log.observePersistedLines {
            RegressionProbe.recordFromAnyThread(.loggedError, subject: nil, change: 1)
        }
        Log.debug("regression probe on")
    }


    //MARK: - Public API -
    func record(_ counter: Counter, subject: String?, change: Int) {
        guard self.isEnabled else { return }
        let key: String
        if let subject {
            key = "\(counter.rawValue).\(subject)"
        } else {
            key = counter.rawValue
        }
        let count = self.counts[key, default: 0] + change
        self.counts[key] = count
        self.report = self.makeReport()
    }

    nonisolated static func recordFromAnyThread(_ counter: Counter, subject: String?, change: Int) {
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
    private var counts: [String: Int] = [:]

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
