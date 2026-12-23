//
//  BlockedLanguagesScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing
import XCTest

struct BlockedLanguagesScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "BlockedLanguagesView.ViewModel"

    private var addMenuButton: XCUIElement {
        return self.app.buttons[.addFilterMenuButton]
    }

    private var addLanguageMenuItem: XCUIElement {
        return self.app.buttons["Add Blocked Language"]
    }

    private var anyToggle: XCUIElement {
        let isLanguageToggle = NSPredicate(format: "identifier BEGINSWITH %@", TestIdentifier.blockedLanguageToggle.rawValue)
        return self.app.switches.matching(isLanguageToggle).firstMatch
    }

    func openFromHome() throws {
        try self.step("Open Blocked Languages") {
            try self.open(.denyLanguageLink)
            try self.expectOpened()
        }
    }

    func openFromAddMenu() throws {
        try self.step("Open Blocked Languages from the Add menu") {
            try #require(self.addMenuButton.waitForExistence(timeout: 5), "The add filter button is missing")
            self.addMenuButton.tap()
            try #require(self.addLanguageMenuItem.waitForExistence(timeout: 5), "The Add menu has no Add Blocked Language")
            self.addLanguageMenuItem.tap()
            try self.expectOpened()
        }
    }

    func leave() {
        self.step("Leave Blocked Languages") {
            self.backToHome()
        }
    }

    func set(_ language: String, isBlocked: Bool) throws {
        try self.step("\(isBlocked ? "Block" : "Unblock") \(language)") {
            try self.setSwitch(self.toggle(language), isOn: isBlocked)
            try self.expectFolderButton(of: language, exists: isBlocked)
        }
    }

    func expect(_ language: String, isBlocked: Bool) throws {
        try self.step("\(language) is \(isBlocked ? "" : "not ")blocked") {
            let toggle = self.toggle(language)
            try #require(toggle.waitForExistence(timeout: 5), "\(language) is not listed")
            try #require(toggle.waitForValue(isBlocked ? "1" : "0"), "\(language) is \(isBlocked ? "not " : "")blocked")
            try self.expectFolderButton(of: language, exists: isBlocked)
        }
    }

    func move(_ language: String, to folder: String) throws {
        try self.step("Move \(language) to \(folder)") {
            let row = self.folderButton(language)
            try #require(row.waitForExistence(timeout: 5), "\(language) is not blocked")
            row.tap()
            let option = self.app.buttons[folder].firstMatch
            try #require(option.waitForExistence(timeout: 5), "The folder picker has no \(folder)")
            option.tap()
            try #require(option.waitForNonExistence(timeout: 5), "The folder picker did not close")
        }
    }

    func expect(_ language: String, in folder: String) throws {
        try self.step("\(language) is in \(folder)") {
            let row = self.folderButton(language)
            let isInFolder = XCTWaiter.isMet(within: 5) {
                return row.exists && row.label.contains(folder)
            }
            try #require(isInFolder, "\(language) is not in \(folder)")
        }
    }


    //MARK: - Private -
    private func expectOpened() throws {
        try #require(self.anyToggle.waitForExistence(timeout: 5), "Blocked Languages did not open")
        self.recordOpening(of: Self.viewModel)
    }

    private func expectFolderButton(of language: String, exists: Bool) throws {
        let folderButton = self.folderButton(language)
        let isInState = XCTWaiter.isMet(within: 5) {
            return folderButton.exists == exists
        }
        try #require(isInState, "\(language)'s row \(exists ? "has no" : "still has a") folder")
    }

    private func toggle(_ language: String) -> XCUIElement {
        return self.app.switches.matching(self.isNamed(language, .blockedLanguageToggle)).firstMatch
    }

    private func folderButton(_ language: String) -> XCUIElement {
        return self.app.buttons.matching(self.isNamed(language, .blockedLanguageFolderButton)).firstMatch
    }

    private func isNamed(_ language: String, _ identifier: TestIdentifier) -> NSPredicate {
        return NSPredicate(format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@", identifier.rawValue, language)
    }
}
