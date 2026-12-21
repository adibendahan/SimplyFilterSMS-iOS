//
//  BlockLanguageScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct BlockLanguageScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "BlockLanguageView.ViewModel"

    private var picker: XCUIElement {
        return self.app.navigationBars["Block a Language"]
    }

    private var addMenuButton: XCUIElement {
        return self.app.buttons[.addFilterMenuButton]
    }

    private var addLanguageMenuItem: XCUIElement {
        return self.app.buttons["Add Blocked Language"]
    }

    func openFromLanguageList() throws {
        try self.step("Open the language picker from Blocked Languages") {
            try self.open(.denyLanguageLink)
            self.recordOpening(of: FilterListScreen.viewModel)
            self.app.buttons[.addFilterButton].tap()
            try #require(self.picker.waitForExistence(timeout: 5), "The language picker did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func openFromAddMenu() throws {
        try self.step("Open the language picker from the Add menu") {
            try #require(self.addMenuButton.waitForExistence(timeout: 5), "The add filter button is missing")
            self.addMenuButton.tap()
            try #require(self.addLanguageMenuItem.waitForExistence(timeout: 5), "The Add menu has no Add Blocked Language")
            self.addLanguageMenuItem.tap()
            try #require(self.picker.waitForExistence(timeout: 5), "The language picker did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func block(_ language: String) throws {
        try self.step("Block \(language)") {
            let option = self.option(language)
            try #require(option.waitForExistence(timeout: 5), "\(language) is not offered")
            option.tap()
            try #require(self.picker.waitForNonExistence(timeout: 5), "The language picker did not close")
        }
    }

    func expectOffered(_ language: String, isOffered: Bool) throws {
        let option = self.option(language)
        let isInState = NSPredicate { _, _ in
            return option.exists == isOffered
        }
        let expectation = XCTNSPredicateExpectation(predicate: isInState, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        try #require(result == .completed, "\(language) is \(isOffered ? "not " : "")offered")
    }

    func expectListed(_ language: String) throws {
        let row = self.app.collectionViews.staticTexts[language]
        try #require(row.waitForExistence(timeout: 5), "\(language) is not in Blocked Languages")
    }

    func leaveBlockedLanguages() throws {
        try self.step("Leave Blocked Languages") {
            self.backToHome()
        }
    }

    func close() throws {
        try self.step("Close the language picker") {
            self.picker.buttons[.closeButton].tap()
            try #require(self.picker.waitForNonExistence(timeout: 5), "The language picker did not close")
        }
    }


    //MARK: - Private -
    private func option(_ language: String) -> XCUIElement {
        return self.app.collectionViews.buttons[language]
    }
}
