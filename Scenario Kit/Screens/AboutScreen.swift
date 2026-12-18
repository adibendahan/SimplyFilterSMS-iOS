//
//  AboutScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct AboutScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "AboutView.ViewModel"
    static let tipJarViewModel = "TipJarView.ViewModel"

    private var closeButton: XCUIElement {
        return self.app.buttons["AboutView.closeButton"].firstMatch
    }

    private var menuItem: XCUIElement {
        return self.app.images["info.circle"].firstMatch
    }

    private var versionButton: XCUIElement {
        let isVersion = NSPredicate(format: "label BEGINSWITH %@", "Version ")
        return self.app.buttons.matching(isVersion).firstMatch
    }

    private var toast: XCUIElement {
        return self.app.descendants(matching: .any)[.toast]
    }

    private var gitHubRow: XCUIElement {
        let isGitHub = NSPredicate(format: "label BEGINSWITH %@", "GitHub,")
        return self.app.links.matching(isGitHub).firstMatch
    }

    private var browser: XCUIElement {
        let isBrowser = NSPredicate(format: "identifier BEGINSWITH %@", "BrowserView")
        return self.app.descendants(matching: .any).matching(isBrowser).firstMatch
    }

    private var loadedBrowser: XCUIElement {
        let isLoadedBrowser = NSPredicate(format: "identifier BEGINSWITH %@", "BrowserView?IsPageLoaded=true")
        return self.app.descendants(matching: .any).matching(isLoadedBrowser).firstMatch
    }

    private var browserCloseButton: XCUIElement {
        return self.browser.buttons.matching(identifier: "Close").firstMatch
    }

    private var aboutList: XCUIElement {
        let isVersion = NSPredicate(format: "label BEGINSWITH %@", "Version ")
        return self.app.collectionViews.containing(isVersion).firstMatch
    }

    private var tipJarRow: XCUIElement {
        return self.app.buttons["Tip Jar"].firstMatch
    }

    private var tipJarCloseButton: XCUIElement {
        let isTipJarClose = NSPredicate(format: "label == %@ AND identifier != %@", "Close", "AboutView.closeButton")
        return self.app.navigationBars.buttons.matching(isTipJarClose).firstMatch
    }

    private let copiedToastText = "Copied to clipboard"

    func open() throws {
        try self.step("Open About") {
            self.app.buttons[.appMenuButton].tap()
            try #require(self.menuItem.waitForExistence(timeout: 5), "About is not in the app menu")
            self.menuItem.tap()
            try #require(self.closeButton.waitForExistence(timeout: 5), "About did not open")
        }
    }

    func copyVersion() throws {
        try self.step("Copy the version") {
            try #require(self.versionButton.waitForExistence(timeout: 5), "The version button is not on About")
            self.versionButton.tap()
            try self.expectCopiedToast()
        }
    }

    func openGitHub() throws {
        try self.step("Open GitHub in the in-app browser") {
            try #require(self.gitHubRow.waitForExistence(timeout: 5), "The GitHub row is not on About")
            self.gitHubRow.tap()
            try #require(self.loadedBrowser.waitForExistence(timeout: 15), "The in-app browser did not open over About")
        }
    }

    func closeBrowser() throws {
        try self.step("Close the in-app browser") {
            self.browserCloseButton.tap()
            try #require(self.browser.waitForNonExistence(timeout: 5), "The in-app browser did not close")
            try #require(self.closeButton.exists, "About is not open after the in-app browser closed")
        }
    }

    func openTipJar() throws {
        try self.step("Open Tip Jar over About") {
            try self.swipe(self.aboutList, .up, until: self.tipJarRow)
            self.tipJarRow.tap()
            try #require(self.tipJarCloseButton.waitForExistence(timeout: 5), "Tip Jar did not open")
        }
    }

    func closeTipJar() throws {
        try self.step("Close Tip Jar back to About") {
            self.tipJarCloseButton.tap()
            try #require(self.tipJarCloseButton.waitForNonExistence(timeout: 5), "Tip Jar did not close")
            try #require(self.closeButton.exists, "About is not open after Tip Jar closed")
        }
    }

    func close() throws {
        try self.step("Close About") {
            self.closeButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 5), "About did not close")
        }
    }


    //MARK: - Private -
    private func expectCopiedToast() throws {
        let toast = self.toast
        let window = self.app.windows.firstMatch
        let copiedText = self.copiedToastText
        let isShowing = NSPredicate { _, _ in
            guard toast.exists else { return false }
            let isOnScreen = window.frame.contains(toast.frame)
            return isOnScreen && toast.label.contains(copiedText)
        }
        let expectation = XCTNSPredicateExpectation(predicate: isShowing, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        try #require(result == .completed, "The copied toast did not show over About; the toast reads \"\(toast.label)\"")
        try #require(self.closeButton.exists, "About closed when the toast showed")
    }
}
