//
//  Probe.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

enum ProbeToast: String {
    case onClipboardSet
    case tipSuccessful
}

enum ProbeCounter: CustomStringConvertible {
    case alive(String)
    case started(String)
    case toastRequested(ProbeToast)
    case toastShown(ProbeToast)
    case toastDropped(ProbeToast)

    var key: String {
        switch self {
        case .alive(let viewModel):
            return "alive.\(viewModel)"
        case .started(let viewModel):
            return "started.\(viewModel)"
        case .toastRequested(let toast):
            return "toastRequested.\(toast.rawValue)"
        case .toastShown(let toast):
            return "toastShown.\(toast.rawValue)"
        case .toastDropped(let toast):
            return "toastDropped.\(toast.rawValue)"
        }
    }

    var description: String {
        return self.key
    }
}

@MainActor
struct Probe {
    let app: XCUIApplication

    static let simulatorLaunchErrors: Set<String> = ["SchedulingManager.scheduleFilterListsProcessing", "NetworkSyncManager.init"]

    private let settleTimeout: TimeInterval = 5
    private let loggedErrorPrefix = "loggedErrors."
    private let settledReads = 3
    private let maxSettleReads = 20
    private let settleReadInterval: TimeInterval = 0.5

    private var element: XCUIElement {
        return self.app.descendants(matching: .any)[.regressionProbe]
    }

    func expect(_ counter: ProbeCounter, toBe expected: Int) throws {
        let element = try self.probeElement()
        let reachedExpected = NSPredicate { _, _ in
            let counts = Probe.counts(in: element.value as? String)
            return counts[counter.key, default: 0] == expected
        }
        let expectation = XCTNSPredicateExpectation(predicate: reachedExpected, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: self.settleTimeout)
        let report = element.value as? String ?? ""
        try #require(result == .completed, "Probe \(counter) is not \(expected); the probe reads \"\(report)\"")
    }

    func settledCount(of counter: ProbeCounter) throws -> Int {
        let element = try self.probeElement()
        var count = Probe.counts(in: element.value as? String)[counter.key, default: 0]
        var unchangedReads = 0
        var reads = 0
        while unchangedReads < self.settledReads && reads < self.maxSettleReads {
            Thread.sleep(forTimeInterval: self.settleReadInterval)
            let current = Probe.counts(in: element.value as? String)[counter.key, default: 0]
            if current == count {
                unchangedReads += 1
            } else {
                count = current
                unchangedReads = 0
            }
            reads += 1
        }
        try #require(unchangedReads == self.settledReads, "Probe \(counter) did not settle; the probe reads \"\(element.value as? String ?? "")\"")
        return count
    }

    func expectNoErrorsLogged(except allowed: Set<String> = Probe.simulatorLaunchErrors) throws {
        let element = try self.probeElement()
        let report = element.value as? String ?? ""
        let counts = Probe.counts(in: report)
        var unexpected: [String] = []
        for (key, count) in counts where key.hasPrefix(self.loggedErrorPrefix) && count > 0 {
            let source = String(key.dropFirst(self.loggedErrorPrefix.count))
            if !allowed.contains(source) {
                unexpected.append(source)
            }
        }
        try #require(unexpected.isEmpty, "Errors were logged in \(unexpected.sorted()); the probe reads \"\(report)\"")
    }


    //MARK: - Private -
    private func probeElement() throws -> XCUIElement {
        let element = self.element
        try #require(element.waitForExistence(timeout: self.settleTimeout), "The regression probe is not on screen")
        return element
    }

    nonisolated private static func counts(in report: String?) -> [String: Int] {
        var counts: [String: Int] = [:]
        let pairs = (report ?? "").split(separator: ";")
        for pair in pairs {
            let parts = pair.split(separator: "=")
            guard parts.count == 2, let count = Int(parts[1]) else { continue }
            counts[String(parts[0])] = count
        }
        return counts
    }
}
