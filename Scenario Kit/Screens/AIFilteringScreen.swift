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
            self.recordOpening(of: Self.viewModel)
            try #require(self.app.switches[Language.english.element].firstMatch.waitForExistence(timeout: self.downloadTimeout), "AI Filtering has no languages")
        }
    }

    func expectOfflineWithoutLists() throws {
        try self.step("Open AI Filtering offline, before any list was downloaded") {
            try self.open(.filterListsLink)
            self.recordOpening(of: Self.viewModel)
            let offlineTitle = self.app.staticTexts["You're Offline"].firstMatch
            try #require(offlineTitle.waitForExistence(timeout: 10), "AI Filtering does not say it's offline")
            try #require(!self.app.switches[Language.english.element].firstMatch.exists, "AI Filtering shows languages without lists")
        }
    }

    func pullToRefreshUpdatesTheTime() throws {
        try self.step("Pull to refresh, and the footer shows a new update time") {
            let list = self.app.collectionViews.containing(.switch, identifier: Language.english.element).firstMatch
            try self.pullToRefreshUpdatesTheTime(of: list)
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
            self.recordOpening(of: FilterListScreen.viewModel)
            try #require(self.app.switches[Language.english.element].firstMatch.waitForNonExistence(timeout: 5), "AI Filtering is still shown")
        }
    }

    func openImproveAIFiltering() throws {
        try self.step("Open Improve AI Filtering") {
            let row = self.app.collectionViews.buttons["Improve AI Filtering"]
            try self.swipe(self.app.collectionViews.firstMatch, .up, until: row)
            row.tap()
            try #require(self.improveCancelButton.waitForExistence(timeout: 5), "Improve AI Filtering did not open")
            self.recordOpening(of: Self.improveViewModel)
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
    private var improveCancelButton: XCUIElement {
        return self.app.buttons[.cancelButton].firstMatch
    }

    private func setLanguage(_ language: Language, isOn: Bool) throws {
        try self.open(.filterListsLink)
        self.recordOpening(of: Self.viewModel)
        try self.setSwitch(self.app.switches[language.element].firstMatch, isOn: isOn, timeout: self.downloadTimeout)
        self.backToHome()
    }
}
