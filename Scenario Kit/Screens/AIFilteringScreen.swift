//
//  AIFilteringScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import Testing
import XCTest

struct AIFilteringScreen: Screen {
    let app: XCUIApplication

    private let downloadTimeout: TimeInterval = 20

    func turnOn(_ language: Language) throws {
        try self.step("Turn on AI Filtering for \(language)") {
            try self.setLanguage(language, isOn: true)
        }
    }

    func turnOff(_ language: Language) throws {
        try self.step("Turn off AI Filtering for \(language)") {
            try self.setLanguage(language, isOn: false)
        }
    }

    static let viewModel = "FilterListLanguagesView.ViewModel"
    static let improveViewModel = "EnableExtensionView.ViewModel"

    func open() throws {
        try self.step("Open AI Filtering") {
            try self.open(.filterListsLink)
            try #require(self.app.switches[Language.english.element].firstMatch.waitForExistence(timeout: self.downloadTimeout), "AI Filtering has no languages")
        }
    }

    func expectOfflineWithoutLists() throws {
        try self.step("Open AI Filtering offline, before any list was downloaded") {
            try self.open(.filterListsLink)
            let offlineTitle = self.app.staticTexts["You're Offline"].firstMatch
            try #require(offlineTitle.waitForExistence(timeout: 10), "AI Filtering does not say it's offline")
            try #require(!self.app.switches[Language.english.element].firstMatch.exists, "AI Filtering shows languages without lists")
        }
    }

    func pullToRefreshUpdatesTheTime() throws {
        try self.step("Pull to refresh, and the footer shows a new update time") {
            let isUpdatedFooter = NSPredicate(format: "label CONTAINS %@", "Updated ")
            let footer = self.app.staticTexts.matching(isUpdatedFooter).firstMatch
            try #require(footer.waitForExistence(timeout: self.downloadTimeout), "AI Filtering shows no update time")
            let timeBefore = footer.label
            try self.waitForTheNextMinute()

            let list = self.app.collectionViews.containing(.switch, identifier: Language.english.element).firstMatch
            let top = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            let bottom = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9))
            top.press(forDuration: 0.1, thenDragTo: bottom)

            let hasNewTime = NSPredicate { _, _ in
                return footer.exists && footer.label != timeBefore
            }
            let expectation = XCTNSPredicateExpectation(predicate: hasNewTime, object: nil)
            let result = XCTWaiter.wait(for: [expectation], timeout: self.downloadTimeout)
            try #require(result == .completed, "The update time did not change after pull to refresh")
        }
    }

    func setLanguageHere(_ language: Language, isOn: Bool) throws {
        try self.step("Turn \(isOn ? "on" : "off") \(language) on the open AI Filtering screen") {
            try self.setSwitch(self.app.switches[language.element].firstMatch, isOn: isOn)
        }
    }

    func expect(_ language: Language, isOn: Bool) throws {
        let toggle = self.app.switches[language.element].firstMatch
        let expectedValue = isOn ? "1" : "0"
        try #require(toggle.waitForExistence(timeout: self.downloadTimeout), "AI Filtering has no \(language) toggle")
        try #require(toggle.waitForValue(expectedValue), "\(language) is not \(isOn ? "on" : "off")")
    }

    func leave() throws {
        try self.step("Leave AI Filtering") {
            guard self.usesSplitLayout else {
                self.backToHome()
                return
            }
            try self.open(.denyFiltersLink)
            try #require(self.app.switches[Language.english.element].firstMatch.waitForNonExistence(timeout: 5), "AI Filtering is still shown")
        }
    }

    func openImproveAIFiltering() throws {
        try self.step("Open Improve AI Filtering") {
            let row = self.app.collectionViews.buttons["Improve AI Filtering"]
            try self.swipe(self.app.collectionViews.firstMatch, .up, until: row)
            row.tap()
            try #require(self.improveCancelButton.waitForExistence(timeout: 5), "Improve AI Filtering did not open")
        }
    }

    func closeImproveAIFiltering() throws {
        try self.step("Close Improve AI Filtering") {
            self.improveCancelButton.tap()
            try #require(self.improveCancelButton.waitForNonExistence(timeout: 5), "Improve AI Filtering did not close")
            try #require(self.app.navigationBars["AI Filtering"].waitForExistence(timeout: 5), "AI Filtering is not shown after Improve AI Filtering closed")
        }
    }

    //MARK: - Private -
    private func waitForTheNextMinute() throws {
        let minuteNow = Calendar.current.component(.minute, from: Date())
        let isNextMinute = NSPredicate { _, _ in
            return Calendar.current.component(.minute, from: Date()) != minuteNow
        }
        let expectation = XCTNSPredicateExpectation(predicate: isNextMinute, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 65)
        try #require(result == .completed, "The clock did not reach the next minute")
    }

    private var improveCancelButton: XCUIElement {
        return self.app.buttons[.cancelButton].firstMatch
    }

    private func setLanguage(_ language: Language, isOn: Bool) throws {
        try self.open(.filterListsLink)
        try self.setSwitch(self.app.switches[language.element].firstMatch, isOn: isOn, timeout: self.downloadTimeout)
        self.backToHome()
    }
}
