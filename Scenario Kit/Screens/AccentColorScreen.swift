//
//  AccentColorScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct AccentColorScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "ChooseAccentColorView.ViewModel"

    private var menuItem: XCUIElement {
        return self.app.images["paintpalette"].firstMatch
    }

    private var closeButton: XCUIElement {
        return self.app.navigationBars["Accent Color"].buttons["Close"].firstMatch
    }

    private var colorGrid: XCUIElement {
        return self.app.otherElements["Color Spectrum"].firstMatch
    }

    private var resetButton: XCUIElement {
        return self.app.buttons["Reset to Default"].firstMatch
    }

    private let gridCell = CGVector(dx: 0.1, dy: 0.5)

    func open() throws {
        try self.step("Open Accent Color") {
            self.app.buttons[.appMenuButton].tap()
            try #require(self.menuItem.waitForExistence(timeout: 5), "Accent Color is not in the app menu")
            self.menuItem.tap()
            try #require(self.closeButton.waitForExistence(timeout: 5), "Accent Color did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func pickColor() throws {
        try self.step("Pick a color from the grid") {
            try #require(self.colorGrid.waitForExistence(timeout: 5), "The color grid is not on Accent Color")
            self.colorGrid.coordinate(withNormalizedOffset: self.gridCell).tap()
            try self.expectReset(isEnabled: true)
        }
    }

    func expectCustomColor() throws {
        try self.step("Expect a custom color") {
            try self.expectReset(isEnabled: true)
        }
    }

    func resetColor() throws {
        try self.step("Reset to the default color") {
            self.resetButton.tap()
            try self.expectReset(isEnabled: false)
        }
    }

    func close() throws {
        try self.step("Close Accent Color") {
            self.closeButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 5), "Accent Color did not close")
        }
    }


    //MARK: - Private -
    private func expectReset(isEnabled: Bool) throws {
        let resetButton = self.resetButton
        let isInState = NSPredicate { _, _ in
            return resetButton.exists && resetButton.isEnabled == isEnabled
        }
        let expectation = XCTNSPredicateExpectation(predicate: isInState, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        try #require(result == .completed, "Reset to Default is not \(isEnabled ? "enabled" : "disabled")")
    }
}
