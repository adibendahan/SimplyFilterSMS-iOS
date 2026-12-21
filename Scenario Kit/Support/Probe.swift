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
    static let appLifetimeViewModels: Set<String> = ["AppHomeView.ViewModel", "HomeSearchModifier.ViewModel", "SearchResultsView.ViewModel", "OverlayWindowModifier.ViewModel"]
    static let detailColumnViewModels: Set<String> = ["FiltersView.ViewModel", "CommunityListsView.ViewModel", "FilterListLanguagesView.ViewModel"]
    static let rowViewModels: Set<String> = ["FilterRowView.ViewModel", "CommunityListRowView.ViewModel"]

    private let settleTimeout: TimeInterval = 5
    private let loggedErrorPrefix = "loggedErrors."
    private let alivePrefix = "alive."
    private let startedPrefix = "started."
    private let finishTimeout: TimeInterval = 8
    private let detailScreenCopies = 2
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
        let counts = try self.settledCounts()
        return counts[counter.key, default: 0]
    }

    func settledCounts() throws -> [String: Int] {
        let element = try self.probeElement()
        var report = element.value as? String ?? ""
        var unchangedReads = 0
        var reads = 0
        while unchangedReads < self.settledReads && reads < self.maxSettleReads {
            Thread.sleep(forTimeInterval: self.settleReadInterval)
            let current = element.value as? String ?? ""
            if current == report {
                unchangedReads += 1
            } else {
                report = current
                unchangedReads = 0
            }
            reads += 1
        }
        try #require(unchangedReads == self.settledReads, "The probe did not settle; it reads \"\(report)\"")
        return Probe.counts(in: report)
    }

    func expectNothingLeftBehind(startedAtLaunch: [String: Int], openings: [String: Int], isSplitLayout: Bool) throws {
        let element = try self.probeElement()
        var problems: [String] = []
        let isClean = NSPredicate { _, _ in
            let counts = Probe.counts(in: element.value as? String)
            problems = self.leftovers(in: counts, isSplitLayout: isSplitLayout) + self.extraStarts(in: counts, since: startedAtLaunch, openings: openings)
            return problems.isEmpty
        }
        let expectation = XCTNSPredicateExpectation(predicate: isClean, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: self.finishTimeout)
        let report = element.value as? String ?? ""
        try #require(result == .completed, "Back on Home: \(problems.sorted()); test openings \(openings); the probe reads \"\(report)\"")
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
    private func leftovers(in counts: [String: Int], isSplitLayout: Bool) -> [String] {
        var leftovers: [String] = []
        var detailScreens: [String] = []
        var keptRows: [String] = []
        for (key, count) in counts where key.hasPrefix(self.alivePrefix) && count > 0 {
            let viewModel = String(key.dropFirst(self.alivePrefix.count))
            let isAppLifetime = Probe.appLifetimeViewModels.contains(viewModel)
            let isKeptRow = Probe.rowViewModels.contains(viewModel)
            let isDetailScreen = isSplitLayout && Probe.detailColumnViewModels.contains(viewModel) && count <= self.detailScreenCopies
            if isDetailScreen {
                detailScreens.append(viewModel)
            } else if isKeptRow {
                keptRows.append(viewModel)
            } else if !isAppLifetime {
                leftovers.append("\(viewModel) alive \(count)")
            }
        }
        if detailScreens.count > 1 {
            leftovers.append("\(detailScreens.sorted()) all alive")
        }
        if keptRows.count > 1 {
            leftovers.append("\(keptRows.sorted()) all alive")
        }
        return leftovers
    }

    private func extraStarts(in counts: [String: Int], since startedAtLaunch: [String: Int], openings: [String: Int]) -> [String] {
        var extraStarts: [String] = []
        for (key, count) in counts where key.hasPrefix(self.startedPrefix) {
            let viewModel = String(key.dropFirst(self.startedPrefix.count))
            let started = count - startedAtLaunch[key, default: 0]
            let opened = openings[viewModel, default: 0]
            if started > opened {
                extraStarts.append("\(viewModel) started \(started), opened \(opened)")
            }
        }
        return extraStarts
    }

    private func probeElement() throws -> XCUIElement {
        let element = self.element
        try #require(element.waitForExistence(timeout: self.settleTimeout), "The regression probe is not on screen")
        return element
    }

    private static func counts(in report: String?) -> [String: Int] {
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
