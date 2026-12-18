//
//  CommunityListsScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import Testing
import XCUIAutomation

struct CommunityListsScreen: Screen {
    let app: XCUIApplication

    private let downloadTimeout: TimeInterval = 20

    func turnOn(_ name: String) throws {
        try self.step("Turn on Community List \(name)") {
            try self.open(.communityListsLink)
            try self.setSwitch(self.app.switches[name].firstMatch, isOn: true, timeout: self.downloadTimeout)
            self.backToHome()
        }
    }

    func subscribe(to url: String, expecting name: String) throws {
        try self.step("Subscribe to \(name)") {
            let sheet = try self.openSubscribeFromURL()
            try sheet.enterLink(url)
            try sheet.expectAccepted()
            try sheet.subscribe()

            let toggle = self.app.switches[name].firstMatch
            try #require(toggle.waitForExistence(timeout: 5), "\(name) is not in Community Lists")
            try #require(toggle.waitForValue("1"), "\(name) is not on after subscribing")
            self.backToHome()
        }
    }

    func remove(_ name: String) throws {
        try self.step("Remove Community List \(name)") {
            try self.open(.communityListsLink)
            let cell = self.app.collectionViews.cells.containing(.switch, identifier: name).firstMatch
            try #require(cell.waitForExistence(timeout: 5), "\(name) is not in Community Lists")
            self.swipeToDelete(cell)
            try #require(self.app.switches[name].firstMatch.waitForNonExistence(timeout: 5), "\(name) is still in Community Lists")
            self.backToHome()
        }
    }

    func openSubscribeFromURL() throws -> SubscribeSheet {
        try self.open(.communityListsLink)
        let sheet = SubscribeSheet(app: self.app)
        try self.tap(self.app.buttons[.addCommunityListButton], opening: sheet.urlField)
        return sheet
    }
}

struct SubscribeSheet: Screen {
    let app: XCUIApplication

    private let downloadTimeout: TimeInterval = 15

    var urlField: XCUIElement {
        return self.app.textFields[.communityListURLField]
    }

    private var subscribeButton: XCUIElement {
        return self.app.buttons[.subscribeCommunityListButton]
    }

    private var error: XCUIElement {
        return self.app.descendants(matching: .any)[.communityListError]
    }

    func enterLink(_ url: String) throws {
        try self.type(url, into: self.urlField)
    }

    func replaceLink(with url: String) {
        let currentLink = self.urlField.value as? String ?? ""
        let deletes = String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentLink.count)
        self.urlField.typeText(deletes + url)
    }

    func expectRefused() throws {
        try #require(self.error.waitForExistence(timeout: self.downloadTimeout), "No error for a file that isn't a filter list")
        try #require(!self.subscribeButton.isEnabled, "Subscribe is enabled for a file that isn't a filter list")
    }

    func expectAccepted() throws {
        try #require(self.subscribeButton.waitUntil(\.isEnabled, timeout: self.downloadTimeout), "Subscribe stayed disabled for a valid list")
        try #require(!self.error.exists, "An error is showing for a valid list")
    }

    func subscribe() throws {
        self.subscribeButton.tap()
        try #require(self.subscribeButton.waitForNonExistence(timeout: 10), "Subscribe from URL did not close")
    }
}
