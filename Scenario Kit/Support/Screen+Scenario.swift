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
    func recordOpening(of viewModel: String) {
        Openings.record(viewModel)
    }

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

    var inAppBrowser: XCUIElement {
        let isBrowser = NSPredicate(format: "identifier BEGINSWITH %@", "BrowserView")
        return self.app.descendants(matching: .any).matching(isBrowser).firstMatch
    }

    var loadedInAppBrowser: XCUIElement {
        let isLoadedBrowser = NSPredicate(format: "identifier BEGINSWITH %@", "BrowserView?IsPageLoaded=true")
        return self.app.descendants(matching: .any).matching(isLoadedBrowser).firstMatch
    }

    func closeInAppBrowser() throws {
        self.inAppBrowser.buttons.matching(identifier: "Close").firstMatch.tap()
        try #require(self.inAppBrowser.waitForNonExistence(timeout: 5), "The in-app browser did not close")
    }

    func pullToRefreshUpdatesTheTime(of list: XCUIElement) throws {
        let isUpdatedFooter = NSPredicate(format: "label CONTAINS %@", "Updated ")
        let footer = self.app.staticTexts.matching(isUpdatedFooter).firstMatch
        try #require(footer.waitForExistence(timeout: 20), "The screen shows no update time")
        let timeBefore = footer.label
        try self.waitForTheNextMinute()

        let top = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let bottom = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9))
        top.press(forDuration: 0.1, thenDragTo: bottom)

        let hasNewTime = NSPredicate { _, _ in
            return footer.exists && footer.label != timeBefore
        }
        let expectation = XCTNSPredicateExpectation(predicate: hasNewTime, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 20)
        try #require(result == .completed, "The update time did not change after pull to refresh")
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


    //MARK: - Private -
    private func waitForTheNextMinute() throws {
        let minuteNow = Calendar.current.component(.minute, from: Date())
        let isNextMinute = NSPredicate { _, _ in
            return Calendar.current.component(.minute, from: Date()) != minuteNow
        }
        let expectation = XCTNSPredicateExpectation(predicate: isNextMinute, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 65)
        try #require(result == .completed, "The clock did not reach the next minute")
    }
}
