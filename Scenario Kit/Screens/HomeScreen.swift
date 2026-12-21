//
//  HomeScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import Testing
import XCTest

struct HomeScreen: Screen {
    let app: XCUIApplication

    func turnOn(_ smartFilter: SmartFilter) throws {
        try self.step("Turn on \(smartFilter.rawValue)") {
            try self.setSwitch(self.app.switches[smartFilter.element], isOn: true)
        }
    }

    func turnOff(_ smartFilter: SmartFilter) throws {
        try self.step("Turn off \(smartFilter.rawValue)") {
            try self.setSwitch(self.app.switches[smartFilter.element], isOn: false)
        }
    }

    func expect(_ smartFilter: SmartFilter, isEnabled: Bool) throws {
        let toggle = self.app.switches[smartFilter.element]
        try self.reveal(toggle)
        try #require(toggle.wait(for: \.isEnabled, toEqual: isEnabled, timeout: 5), "\(smartFilter.rawValue) is not \(isEnabled ? "enabled" : "disabled")")
    }

    func expectRow(_ link: TestIdentifier, isEnabled: Bool) throws {
        let row = self.app.buttons[link]
        try self.reveal(row)
        try #require(row.wait(for: \.isEnabled, toEqual: isEnabled, timeout: 5), "\(link.rawValue) is not \(isEnabled ? "enabled" : "disabled")")
    }

    func expect(_ smartFilter: SmartFilter, isOn: Bool) throws {
        let toggle = self.app.switches[smartFilter.element]
        try self.reveal(toggle)
        try #require(toggle.waitForValue(isOn ? "1" : "0"), "\(smartFilter.rawValue) is not \(isOn ? "on" : "off")")
    }

    func chooseShortSenderLength(_ length: Int) throws {
        try self.step("Choose \(length) as the short sender length") {
            let change = self.app.collectionViews.buttons["Change"].firstMatch
            try self.reveal(change)
            change.tap()
            let choice = self.app.buttons["\(length)"].firstMatch
            try #require(choice.waitForExistence(timeout: 5), "\(length) is not offered")
            choice.tap()
            let subtitle = self.app.staticTexts["At least \(length) characters"].firstMatch
            try #require(subtitle.waitForExistence(timeout: 5), "Block Short Senders does not say \(length) characters")
        }
    }

    func expectCount(_ link: TestIdentifier, _ countText: String) throws {
        let row = self.app.buttons[link]
        try self.reveal(row)
        let hasCount = NSPredicate { _, _ in
            return row.label.contains(countText)
        }
        let expectation = XCTNSPredicateExpectation(predicate: hasCount, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        try #require(result == .completed, "\(link.rawValue) reads \"\(row.label)\", not \"\(countText)\"")
    }

    func expectShown() throws {
        let menu = self.app.buttons[.appMenuButton]
        try #require(menu.waitUntil(\.isHittable, timeout: 5), "Home is not showing at the end of the test")
    }

    func addFromMenu(_ menuItem: String, text: String) throws {
        try self.step("Add \"\(text)\" with \(menuItem) from the Add Filter menu") {
            let menu = self.app.buttons[.addFilterMenuButton]
            try #require(menu.waitForExistence(timeout: 5), "The Add Filter menu is missing")
            menu.tap()
            let item = self.app.buttons[menuItem].firstMatch
            try #require(item.waitForExistence(timeout: 5), "\(menuItem) is not in the Add Filter menu")
            item.tap()
            let field = self.app.textFields[.filterText]
            try #require(field.waitForExistence(timeout: 5), "\(menuItem) did not open")
            self.recordOpening(of: FilterListScreen.editorViewModel)
            try self.type(text + "\n", into: field)
            try self.dismissKeyboard()
            let confirm = self.app.buttons[.addFilterConfirmButton]
            confirm.tap()
            try #require(confirm.waitForNonExistence(timeout: 5), "\(menuItem) did not close")
        }
    }

    func expectNothingNewToImportAlert() throws {
        try self.step("Home says there's nothing new to import") {
            let message = self.app.staticTexts["Nothing new to import."].firstMatch
            try #require(message.waitForExistence(timeout: 10), "No \"nothing new\" alert")
            self.app.alerts.buttons["Close"].firstMatch.tap()
            try #require(message.waitForNonExistence(timeout: 5), "The alert did not close")
        }
    }
}
