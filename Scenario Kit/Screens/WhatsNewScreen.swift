//
//  WhatsNewScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct WhatsNewScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "WhatsNewView.ViewModel"
    static let tipJarViewModel = "TipJarView.ViewModel"

    private var menuItem: XCUIElement {
        return self.app.images["sparkles"].firstMatch
    }

    private var navigationBar: XCUIElement {
        return self.app.navigationBars["What's New"].firstMatch
    }

    private var continueButton: XCUIElement {
        return self.app.buttons[.callToActionButton].firstMatch
    }

    private var leaveATipButton: XCUIElement {
        return self.app.buttons["Leave a Tip"].firstMatch
    }

    private var tipJarCloseButton: XCUIElement {
        return self.app.navigationBars.buttons["Close"].firstMatch
    }

    func open() throws {
        try self.step("Open What's New") {
            self.app.buttons[.appMenuButton].tap()
            try #require(self.menuItem.waitForExistence(timeout: 5), "What's New is not in the app menu")
            self.menuItem.tap()
            try #require(self.continueButton.waitForExistence(timeout: 5), "What's New did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func tapContinue() throws {
        try self.step("Continue out of What's New") {
            self.continueButton.tap()
            try #require(self.continueButton.waitForNonExistence(timeout: 5), "What's New did not close")
        }
    }

    func leaveATip() throws {
        try self.step("Leave a Tip from What's New") {
            try self.scrollAboveContinue(self.leaveATipButton)
            self.leaveATipButton.tap()
            try #require(self.continueButton.waitForNonExistence(timeout: 5), "What's New did not close")
            try #require(self.tipJarCloseButton.waitForExistence(timeout: 5), "Tip Jar did not open after What's New closed")
            self.recordOpening(of: Self.tipJarViewModel)
        }
    }

    func closeTipJar() throws {
        try self.step("Close Tip Jar") {
            self.tipJarCloseButton.tap()
            try #require(self.tipJarCloseButton.waitForNonExistence(timeout: 5), "Tip Jar did not close")
        }
    }


    //MARK: - Private -
    private let maxScrolls = 12

    private func scrollAboveContinue(_ element: XCUIElement) throws {
        let notes = self.app.scrollViews.firstMatch
        var scrolls = 0
        while !self.isAboveContinue(element) && scrolls < self.maxScrolls {
            notes.swipeUp(velocity: .slow)
            scrolls += 1
        }
        try #require(self.isAboveContinue(element), "\(element) never cleared the Continue bar")
    }

    private func isAboveContinue(_ element: XCUIElement) -> Bool {
        guard element.exists, element.isHittable else { return false }
        let continueTop = self.continueButton.frame.minY
        return element.frame.maxY < continueTop
    }
}
