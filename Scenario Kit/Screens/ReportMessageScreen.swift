//
//  ReportMessageScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing
import XCTest

struct ReportMessageScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "ReportMessageView.ViewModel"

    private var senderInput: XCUIElement {
        return self.app.descendants(matching: .any)[.testSenderInput].firstMatch
    }

    private var bodyInput: XCUIElement {
        return self.app.descendants(matching: .any)[.testBodyInput].firstMatch
    }

    private var reportButton: XCUIElement {
        return self.app.buttons[.testYourFiltersButton].firstMatch
    }

    private var closeButton: XCUIElement {
        return self.app.navigationBars["Report Message"].buttons["Close"].firstMatch
    }

    func open() throws {
        try self.step("Open Report Message") {
            try self.openFilterTool(.reportMessage)
            try #require(self.reportButton.waitForExistence(timeout: 5), "Report Message did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func close() throws {
        try self.step("Close Report Message") {
            self.closeButton.tap()
            try #require(self.reportButton.waitForNonExistence(timeout: 5), "Report Message did not close")
        }
    }

    func report(_ message: Message, as kind: String) throws {
        try self.step("Report \(message) as \(kind)") {
            try #require(!self.reportButton.isEnabled, "Report is enabled before anything was typed")
            try self.type(message.body, into: self.bodyInput)
            try self.type(message.sender + "\n", into: self.senderInput)
            try #require(self.app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "The keyboard did not close after the sender")
            let segment = self.app.segmentedControls.buttons[kind].firstMatch
            try #require(segment.waitForExistence(timeout: 5), "Report Message has no \(kind) choice")
            segment.tap()
            try #require(segment.isSelected, "\(kind) is not selected after tapping it")
            try #require(self.reportButton.isEnabled, "Report stayed disabled with a message typed")
            self.reportButton.tap()
        }
    }

    func expectThanksThenClosed() throws {
        try self.step("The thank-you shows, then Report Message closes itself") {
            let thanks = self.app.staticTexts["Thank you for reporting!"].firstMatch
            try #require(thanks.waitForExistence(timeout: 10), "Report Message did not thank the user")
            try #require(self.reportButton.waitForNonExistence(timeout: 10), "Report Message did not close after the thank-you")
        }
    }
}
