//
//  Screen+Scenario.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 16/11/2026.
//

import Testing
import XCTest
import XCUIAutomation

extension Screen {
    func swipeToDelete(_ row: XCUIElement) {
        row.swipeLeft()
        self.app.collectionViews.buttons["Delete"].firstMatch.tap()
    }

    func dismissKeyboard() throws {
        let keyboard = self.app.keyboards.firstMatch
        guard keyboard.exists else { return }
        let done = self.app.buttons["Done"].firstMatch
        if done.exists {
            done.tap()
        }
        else {
            self.app.navigationBars.firstMatch.tap()
        }
        try #require(keyboard.waitForNonExistence(timeout: 5), "The keyboard did not close")
    }

    func expectCopiedToast(over screen: XCUIElement, named screenName: String) throws {
        let toast = self.app.descendants(matching: .any)[.toast]
        let window = self.app.windows.firstMatch
        let copiedText = "Copied to clipboard"
        let isShowing = NSPredicate { _, _ in
            guard toast.exists else { return false }
            let isOnScreen = window.frame.contains(toast.frame)
            return isOnScreen && toast.label.contains(copiedText)
        }
        let expectation = XCTNSPredicateExpectation(predicate: isShowing, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        try #require(result == .completed, "The copied toast did not show over \(screenName); the toast reads \"\(toast.label)\"")
        try #require(screen.exists, "\(screenName) closed when the toast showed")
    }

    var sheetSearchField: XCUIElement {
        let fields = self.app.searchFields.allElementsBoundByIndex
        let sheetField = fields.first { $0.isHittable }
        return sheetField ?? self.app.searchFields.firstMatch
    }

    func endSheetSearch(revealing closeButton: XCUIElement) throws {
        guard !closeButton.isHittable else { return }
        let isSearchClose = NSPredicate(format: "label == %@", "close")
        let searchClose = self.app.buttons.matching(isSearchClose).firstMatch
        try #require(searchClose.waitForExistence(timeout: 5), "The search has no close button")
        searchClose.tap()
        try #require(closeButton.waitForExistence(timeout: 5), "The close button did not come back after the search")
    }
}
