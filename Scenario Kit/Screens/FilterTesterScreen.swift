//
//  FilterTesterScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import Testing
import XCUIAutomation

struct FilterTesterScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "FilterTesterView.ViewModel"

    private let debounce: TimeInterval = 1.5

    private var bodyInput: XCUIElement {
        return self.app.textViews[.testBodyInput]
    }

    private var senderInput: XCUIElement {
        return self.app.textFields[.testSenderInput]
    }

    private var shownResult: XCUIElement {
        let identifiers = Verdict.allCases.map(\.element.rawValue)
        let predicate = NSPredicate(format: "identifier IN %@", identifiers)
        return self.app.descendants(matching: .any).matching(predicate).firstMatch
    }

    func open() throws {
        try self.step("Open Test Your Filters") {
            try self.openFilterTool(.testYourFilters)
            try #require(self.bodyInput.waitForExistence(timeout: 5), "Test Your Filters did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func expect(_ message: Message, toBe verdict: Verdict) throws {
        try self.step("\(message) is \(verdict.rawValue)") {
            try self.clear(self.bodyInput)
            try self.clear(self.senderInput)
            try #require(self.shownResult.waitForNonExistence(timeout: 5), "The previous result stayed after clearing")

            try self.type(message.body, into: self.bodyInput)
            try self.type(message.sender + "\n", into: self.senderInput)

            let result = self.app.descendants(matching: .any)[verdict.element]
            try #require(result.waitForExistence(timeout: 5), "\(message) is not \(verdict.rawValue)")
            try #require(!result.waitForNonExistence(timeout: self.debounce), "\(message) changed from \(verdict.rawValue) once fully typed")
        }
    }

    func close() throws {
        try self.step("Close Test Your Filters") {
            try self.dismissKeyboard()
            self.app.buttons[.closeButton].tap()
            try #require(self.bodyInput.waitForNonExistence(timeout: 5), "Test Your Filters did not close")
        }
    }
}
