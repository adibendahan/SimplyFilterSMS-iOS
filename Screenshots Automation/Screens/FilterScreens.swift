//
//  FilterScreens.swift
//  Screenshots Automation
//
//  Created by Adi Ben-Dahan on 16/11/2026.
//

import Testing
import XCTest

struct FilterListScreen: Screen {
    let app: XCUIApplication
    let link: TestIdentifier

    func show() throws {
        let link = self.app.buttons[self.link]
        try self.reveal(link)
        link.tap()
        try #require(self.app.buttons[.addFilterButton].waitForExistence(timeout: 5), "\(self.link.rawValue) did not open")
        try self.revealTopOfHome()
    }

    func showAddFilter(_ text: String, folder: Folder, target: Target, matching: Matching, letterCase: LetterCase) throws {
        try self.show()
        self.app.buttons[.addFilterButton].tap()
        self.showAllOptions(probe: target.element)
        try self.select(folder.element)
        try self.select(target.element)
        try self.select(matching.element)
        try self.select(letterCase.element)
        let field = self.app.textFields[.filterText]
        try self.type(text, into: field)
        try self.hideKeyboard(from: field)
    }

    //MARK: - Private -
    private func showAllOptions(probe option: TestIdentifier) {
        if !self.app.segmentedControls.buttons[option].waitForExistence(timeout: 3) {
            self.app.buttons[.expandButton].tap()
        }
    }

    private func select(_ identifier: TestIdentifier) throws {
        let option = self.app.segmentedControls.buttons[identifier]
        option.tap()
        try #require(option.waitUntil(\.isSelected, timeout: 5), "\(identifier.rawValue) was not selected")
    }
}

struct BlockedLanguagesScreen: Screen {
    let app: XCUIApplication

    func show() throws {
        let link = self.app.buttons[.denyLanguageLink]
        try self.reveal(link)
        link.tap()
        let isLanguageToggle = NSPredicate(format: "identifier BEGINSWITH %@", TestIdentifier.blockedLanguageToggle.rawValue)
        let toggle = self.app.switches.matching(isLanguageToggle).firstMatch
        try #require(toggle.waitForExistence(timeout: 5), "Blocked Languages did not open")
        try self.revealTopOfHome()
    }
}

struct CountriesScreen: Screen {
    let app: XCUIApplication

    func show() throws {
        self.app.buttons[.countryAllowlistButton].tap()
        try #require(self.app.buttons[.closeButton].waitForExistence(timeout: 5), "The country list did not open")
    }
}

struct FilterTesterScreen: Screen {
    let app: XCUIApplication

    func show(_ message: Message) throws {
        try self.openFilterTool(.testYourFilters)
        try self.type(message.body, into: self.app.textViews[.testBodyInput])
        try self.waitForVerdict(on: message)
        let senderField = self.app.textFields[.testSenderInput]
        try self.type(message.sender, into: senderField)
        try self.waitForVerdict(on: message)
        try self.hideKeyboard(from: senderField)
    }

    //MARK: - Private -
    private func waitForVerdict(on message: Message) throws {
        let identifiers = [Verdict.allowed, .junk, .promotion, .transaction].map(\.element.rawValue)
        let isVerdict = NSPredicate(format: "identifier IN %@", identifiers)
        let verdict = self.app.descendants(matching: .any).matching(isVerdict).firstMatch
        try #require(verdict.waitForExistence(timeout: 10), "\(message) shows no verdict")
    }
}
