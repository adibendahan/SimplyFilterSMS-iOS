//
//  TipJarScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct TipJarScreen: Screen {
    enum Tip: String {
        case coffee = "Coffee"
        case pizza = "Pizza"
        case cocktail = "Cocktail"
    }

    let app: XCUIApplication

    static let viewModel = "TipJarView.ViewModel"
    static let enableFilteringViewModel = "EnableExtensionView.ViewModel"
    private let tipJarLink = URL(string: "simplyfiltersms://tip-jar")!

    private var menuItem: XCUIElement {
        return self.app.buttons["Tip Jar"].firstMatch
    }

    private var closeButton: XCUIElement {
        return self.app.navigationBars.buttons["Close"].firstMatch
    }

    private var tipButton: XCUIElement {
        let isTipButton = NSPredicate(format: "label BEGINSWITH %@", "Tip ")
        return self.app.buttons.matching(isTipButton).firstMatch
    }

    func open() throws {
        try self.step("Open Tip Jar") {
            self.app.buttons[.appMenuButton].tap()
            try #require(self.menuItem.waitForExistence(timeout: 5), "Tip Jar is not in the app menu")
            self.menuItem.tap()
            try #require(self.closeButton.waitForExistence(timeout: 5), "Tip Jar did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func openFromLinkAtLaunch() throws {
        try self.step("Quit, then open the app from the Tip Jar link") {
            self.app.terminate()
            self.app.open(self.tipJarLink)
            let setupCancel = self.app.buttons[.cancelButton].firstMatch
            try #require(setupCancel.waitForExistence(timeout: 15), "First-run setup did not open before Tip Jar")
            self.recordOpening(of: Self.enableFilteringViewModel)
            try #require(!self.option(.coffee).exists, "Tip Jar opened over first-run setup")
            setupCancel.tap()
            try #require(self.option(.coffee).waitForExistence(timeout: 10), "Tip Jar did not open after first-run setup closed")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func expectTipsLoaded() throws {
        try self.step("Expect the tips to load") {
            let option = self.option(.coffee)
            let isLoaded = NSPredicate { _, _ in
                return option.exists && option.isEnabled
            }
            let expectation = XCTNSPredicateExpectation(predicate: isLoaded, object: nil)
            let result = XCTWaiter.wait(for: [expectation], timeout: 10)
            try #require(result == .completed, "The tips did not finish loading")
        }
    }

    func choose(_ tip: Tip) throws {
        try self.step("Choose the \(tip.rawValue) tip") {
            let option = self.option(tip)
            try #require(option.waitForExistence(timeout: 5), "\(tip.rawValue) is not on Tip Jar")
            let price = try self.price(of: option)
            option.tap()

            let isCaption = NSPredicate(format: "label BEGINSWITH %@", "\(tip.rawValue) ·")
            let caption = self.app.staticTexts.matching(isCaption).firstMatch
            try #require(caption.waitForExistence(timeout: 5), "The caption did not change to \(tip.rawValue)")
            let tipButton = self.tipButton
            let showsPrice = NSPredicate { _, _ in
                return tipButton.exists && tipButton.label == "Tip \(price)"
            }
            let expectation = XCTNSPredicateExpectation(predicate: showsPrice, object: nil)
            let result = XCTWaiter.wait(for: [expectation], timeout: 5)
            try #require(result == .completed, "The tip button reads \"\(tipButton.label)\" instead of \"Tip \(price)\"")
        }
    }

    func buySelectedTip() throws {
        try self.step("Buy the selected tip") {
            try #require(self.tipButton.waitUntil(\.isEnabled, timeout: 5), "The Tip button is not enabled")
            self.tipButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 15), "Tip Jar did not close after the purchase")
        }
    }

    func close() throws {
        try self.step("Close Tip Jar") {
            self.closeButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 5), "Tip Jar did not close")
        }
    }


    //MARK: - Private -
    private func option(_ tip: Tip) -> XCUIElement {
        let isTip = NSPredicate(format: "label BEGINSWITH %@", "\(tip.rawValue), ")
        return self.app.segmentedControls.buttons.matching(isTip).firstMatch
    }

    private func price(of option: XCUIElement) throws -> String {
        let parts = option.label.components(separatedBy: ", ")
        try #require(parts.count == 2, "\"\(option.label)\" has no price")
        return parts[1]
    }
}
