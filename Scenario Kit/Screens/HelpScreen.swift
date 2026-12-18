//
//  HelpScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct HelpScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "HelpView.ViewModel"
    static let faqViewModel = "FAQView.ViewModel"

    private var menuItem: XCUIElement {
        return self.app.images["questionmark.circle"].firstMatch
    }

    private var navigationBar: XCUIElement {
        return self.app.navigationBars["Help"].firstMatch
    }

    private var closeButton: XCUIElement {
        return self.navigationBar.buttons["Close"].firstMatch
    }

    private var helpList: XCUIElement {
        return self.app.collectionViews.firstMatch
    }

    private var enableFilteringRow: XCUIElement {
        let isEnableFiltering = NSPredicate(format: "label BEGINSWITH %@", "Enable Filtering")
        return self.app.buttons.matching(isEnableFiltering).firstMatch
    }

    private var setupCancelButton: XCUIElement {
        return self.app.buttons[.cancelButton].firstMatch
    }

    private var emailRow: XCUIElement {
        let isEmail = NSPredicate(format: "label BEGINSWITH %@", "Email")
        return self.app.buttons.matching(isEmail).firstMatch
    }

    private var siriTips: XCUIElement {
        let isSiriTip = NSPredicate(format: "label BEGINSWITH %@", "Say ")
        return self.app.scrollViews.containing(isSiriTip).firstMatch
    }

    func open() throws {
        try self.step("Open Help") {
            self.app.buttons[.appMenuButton].tap()
            try #require(self.menuItem.waitForExistence(timeout: 5), "Help is not in the app menu")
            self.menuItem.tap()
            try #require(self.navigationBar.waitForExistence(timeout: 5), "Help did not open")
        }
    }

    func openEnableFiltering() throws {
        try self.step("Open Enable Filtering from Help") {
            try #require(self.enableFilteringRow.waitForExistence(timeout: 5), "Enable Filtering is not on Help")
            self.enableFilteringRow.tap()
            try #require(self.navigationBar.waitForNonExistence(timeout: 5), "Help did not close")
            try #require(self.setupCancelButton.waitForExistence(timeout: 5), "Enable Filtering did not open after Help closed")
        }
    }

    func closeEnableFiltering() throws {
        try self.step("Close Enable Filtering") {
            self.setupCancelButton.tap()
            try #require(self.setupCancelButton.waitForNonExistence(timeout: 5), "Enable Filtering did not close")
        }
    }

    func copyEmail() throws {
        try self.step("Copy the support email") {
            try self.swipe(self.helpList, .up, until: self.emailRow)
            self.emailRow.tap()
            try self.expectCopiedToast(over: self.navigationBar, named: "Help")
        }
    }

    func dismissSiriTips() throws {
        try self.step("Dismiss the Siri tips") {
            try #require(self.siriTips.waitForExistence(timeout: 5), "Help shows no Siri tips")
            let closeButtons = self.siriTips.buttons.matching(identifier: "xmark").allElementsBoundByIndex
            let visibleClose = closeButtons.first { $0.isHittable }
            let tipClose = try #require(visibleClose, "The visible Siri tip has no close button")
            tipClose.tap()
            try #require(self.siriTips.waitForNonExistence(timeout: 5), "The Siri tips are still showing")
        }
    }

    func expectNoSiriTips() throws {
        try self.step("Expect no Siri tips") {
            let siriSection = self.app.staticTexts["Siri & Shortcuts"].firstMatch
            try #require(siriSection.waitForExistence(timeout: 5), "Help has no Siri & Shortcuts section")
            try #require(!self.siriTips.exists, "The dismissed Siri tips came back")
        }
    }

    func close() throws {
        try self.step("Close Help") {
            self.closeButton.tap()
            try #require(self.navigationBar.waitForNonExistence(timeout: 5), "Help did not close")
        }
    }
}
