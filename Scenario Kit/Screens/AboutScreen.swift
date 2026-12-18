//
//  AboutScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCUIAutomation

struct AboutScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "AboutView.ViewModel"

    private var closeButton: XCUIElement {
        return self.app.buttons["AboutView.closeButton"].firstMatch
    }

    private var menuItem: XCUIElement {
        return self.app.images["info.circle"].firstMatch
    }

    func open() throws {
        try self.step("Open About") {
            self.app.buttons[.appMenuButton].tap()
            try #require(self.menuItem.waitForExistence(timeout: 5), "About is not in the app menu")
            self.menuItem.tap()
            try #require(self.closeButton.waitForExistence(timeout: 5), "About did not open")
        }
    }

    func close() throws {
        try self.step("Close About") {
            self.closeButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 5), "About did not close")
        }
    }
}
