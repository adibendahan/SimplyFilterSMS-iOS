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
    static let enableFilteringViewModel = "EnableExtensionView.ViewModel"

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
            self.recordOpening(of: Self.viewModel)
        }
    }

    func openEnableFiltering() throws {
        try self.step("Open Enable Filtering from Help") {
            try #require(self.enableFilteringRow.waitForExistence(timeout: 5), "Enable Filtering is not on Help")
            self.enableFilteringRow.tap()
            try #require(self.navigationBar.waitForNonExistence(timeout: 5), "Help did not close")
            try #require(self.setupCancelButton.waitForExistence(timeout: 5), "Enable Filtering did not open after Help closed")
            self.recordOpening(of: Self.enableFilteringViewModel)
        }
    }

    func closeEnableFiltering() throws {
        try self.step("Close Enable Filtering") {
            self.setupCancelButton.tap()
            try #require(self.setupCancelButton.waitForNonExistence(timeout: 5), "Enable Filtering did not close")
        }
    }

    func openSettingsFromEnableFiltering() throws {
        try self.step("Open Settings from Enable Filtering, which leaves the app and closes it") {
            let openSettings = self.app.buttons[.callToActionButton].firstMatch
            try #require(openSettings.waitForExistence(timeout: 5), "Enable Filtering has no Open Settings")
            openSettings.tap()
            try #require(self.app.wait(for: .runningBackground, timeout: 10), "Open Settings did not leave the app")
            self.app.activate()
            try #require(self.app.buttons[.appMenuButton].waitForExistence(timeout: 10), "Home is not shown on return")
            try #require(!openSettings.exists, "Enable Filtering is still open on return")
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

    func shortcutsLeavesTheApp() throws {
        try self.step("The Shortcuts link leaves the app, and Help is still open on return") {
            let isShortcuts = NSPredicate(format: "label CONTAINS[c] %@", "Shortcuts")
            let shortcutsLink = self.helpList.buttons.matching(isShortcuts).firstMatch
            try #require(shortcutsLink.waitForExistence(timeout: 5), "Help has no Shortcuts link")
            if !shortcutsLink.isHittable {
                self.helpList.swipeUp()
            }
            try #require(shortcutsLink.waitUntil(\.isHittable, timeout: 5), "The Shortcuts link can't be tapped")
            shortcutsLink.tap()
            try #require(self.app.wait(for: .runningBackground, timeout: 10), "The Shortcuts link did not leave the app")
            self.app.activate()
            try #require(self.navigationBar.waitForExistence(timeout: 5), "Help is not open after returning to the app")
        }
    }

    func close() throws {
        try self.step("Close Help") {
            self.closeButton.tap()
            try #require(self.navigationBar.waitForNonExistence(timeout: 5), "Help did not close")
        }
    }
}
