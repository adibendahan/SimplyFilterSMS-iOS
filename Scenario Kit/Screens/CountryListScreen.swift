//
//  CountryListScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct CountryListScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "CountryListView.ViewModel"

    private var allowByCountrySwitch: XCUIElement {
        return self.app.switches[.countryAllowlistToggle]
    }

    private var changeButton: XCUIElement {
        return self.app.buttons[.countryAllowlistButton].firstMatch
    }

    private var closeButton: XCUIElement {
        return self.app.buttons[.closeButton].firstMatch
    }

    private var countryList: XCUIElement {
        return self.app.collectionViews.containing(.button, identifier: TestIdentifier.countryRow.rawValue).firstMatch
    }

    func open() throws {
        try self.step("Open the country list from Allow by Country") {
            try self.setSwitch(self.allowByCountrySwitch, isOn: true)
            try #require(self.changeButton.waitForExistence(timeout: 5), "Allow by Country has no Change button")
            self.changeButton.tap()
            try #require(self.closeButton.waitForExistence(timeout: 5), "The country list did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func toggle(_ country: String, toBeAllowed isAllowed: Bool) throws {
        try self.step("\(isAllowed ? "Allow" : "Stop allowing") \(country)") {
            let row = self.row(country)
            try self.swipe(self.countryList, .up, until: row)
            row.tap()
            try self.expect(country, isAllowed: isAllowed)
        }
    }

    func expect(_ country: String, isAllowed: Bool) throws {
        let row = self.row(country)
        let isInState = NSPredicate { _, _ in
            return row.exists && row.isSelected == isAllowed
        }
        let expectation = XCTNSPredicateExpectation(predicate: isInState, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        try #require(result == .completed, "\(country) is \(isAllowed ? "not " : "")allowed")
    }

    func search(_ query: String, finds country: String, notFinding other: String) throws {
        try self.step("Search the countries for \"\(query)\"") {
            try #require(self.sheetSearchField.waitForExistence(timeout: 5), "The country list has no search field")
            try self.type(query, into: self.sheetSearchField)
            try #require(self.row(country).waitForExistence(timeout: 5), "Searching \"\(query)\" did not find \(country)")
            try #require(self.row(other).waitForNonExistence(timeout: 5), "Searching \"\(query)\" still shows \(other)")
        }
    }

    func close() throws {
        try self.step("Close the country list") {
            try self.endSheetSearch(revealing: self.closeButton)
            self.closeButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 5), "The country list did not close")
        }
    }


    //MARK: - Private -
    private func row(_ country: String) -> XCUIElement {
        let isCountry = NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", TestIdentifier.countryRow.rawValue, country)
        return self.app.buttons.matching(isCountry).firstMatch
    }
}
