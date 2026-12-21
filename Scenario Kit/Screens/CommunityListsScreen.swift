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
            self.recordOpening(of: Self.viewModel)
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
            self.recordOpening(of: Self.viewModel)
            let cell = self.app.collectionViews.cells.containing(.switch, identifier: name).firstMatch
            try #require(cell.waitForExistence(timeout: 5), "\(name) is not in Community Lists")
            self.swipeToDelete(cell)
            try #require(self.app.switches[name].firstMatch.waitForNonExistence(timeout: 5), "\(name) is still in Community Lists")
            self.backToHome()
        }
    }

    func openSubscribeFromURL() throws -> SubscribeSheet {
        try self.open(.communityListsLink)
        self.recordOpening(of: Self.viewModel)
        return try self.openSubscribeFromURLHere()
    }

    static let viewModel = "CommunityListsView.ViewModel"
    static let rowViewModel = "CommunityListRowView.ViewModel"
    static let subscribeViewModel = "AddCommunityListView.ViewModel"
    static let refusedLinkError = "FilterListService.fetch"

    func open() throws {
        try self.step("Open Community Lists") {
            try self.open(.communityListsLink)
            self.recordOpening(of: Self.viewModel)
            try #require(self.app.switches[TestLists.curatedPromotions].firstMatch.waitForExistence(timeout: self.downloadTimeout), "Community Lists has no featured lists")
        }
    }

    func leave() throws {
        try self.step("Leave Community Lists") {
            guard self.usesSplitLayout else {
                self.backToHome()
                return
            }
            try self.open(.denyFiltersLink)
            self.recordOpening(of: FilterListScreen.viewModel)
            try #require(self.app.switches[TestLists.curatedPromotions].firstMatch.waitForNonExistence(timeout: 5), "Community Lists is still shown")
        }
    }

    func setListHere(_ name: String, isOn: Bool) throws {
        try self.step("Turn \(isOn ? "on" : "off") \(name) on the open Community Lists screen") {
            try self.setSwitch(self.app.switches[name].firstMatch, isOn: isOn)
        }
    }

    func expect(_ name: String, isOn: Bool) throws {
        let toggle = self.app.switches[name].firstMatch
        try #require(toggle.waitForExistence(timeout: self.downloadTimeout), "Community Lists has no \(name)")
        try #require(toggle.waitForValue(isOn ? "1" : "0"), "\(name) is not \(isOn ? "on" : "off")")
    }

    func setDetails(of name: String, isOpen: Bool) throws {
        try self.step("\(isOpen ? "Open" : "Close") the details of \(name)") {
            let row = self.app.collectionViews.cells.containing(.switch, identifier: name).firstMatch
            let expandButton = row.buttons[.communityListExpandButton]
            try #require(expandButton.waitForExistence(timeout: 5), "\(name) has no details button")
            expandButton.tap()
            let details = self.app.descendants(matching: .any)[.communityListDetails]
            if isOpen {
                try #require(details.waitForExistence(timeout: 5), "The details of \(name) did not open")
            } else {
                try #require(details.waitForNonExistence(timeout: 5), "The details of \(name) did not close")
            }
        }
    }

    func openGuideFromMenu() throws {
        try self.step("Open Create a List from the menu, in the in-app browser") {
            try self.openMenu()
            let guide = self.app.buttons["Create a List"].firstMatch
            try #require(guide.waitForExistence(timeout: 5), "Create a List is not in the menu")
            guide.tap()
            try #require(self.loadedInAppBrowser.waitForExistence(timeout: 15), "The in-app browser did not open over Community Lists")
        }
    }

    func closeGuide() throws {
        try self.step("Close the in-app browser back to Community Lists") {
            try self.closeInAppBrowser()
            try #require(self.navigationBar.waitForExistence(timeout: 5), "Community Lists is not shown after the in-app browser closed")
        }
    }

    func pullToRefreshUpdatesTheTime() throws {
        try self.step("Pull to refresh, and the footer shows a new update time") {
            try self.pullToRefreshUpdatesTheTime(of: self.list)
        }
    }

    func openSubscribeFromURLHere() throws -> SubscribeSheet {
        let sheet = SubscribeSheet(app: self.app)
        try self.tap(self.app.buttons[.addCommunityListButton].firstMatch, opening: sheet.urlField)
        self.recordOpening(of: Self.subscribeViewModel)
        return sheet
    }

    func removeWithEdit(_ name: String) throws {
        try self.step("Remove \(name) with Edit") {
            try self.openMenu()
            let edit = self.app.buttons["Edit"].firstMatch
            try #require(edit.waitForExistence(timeout: 5), "Edit is not in the menu")
            edit.tap()

            let row = self.app.collectionViews.cells.containing(.switch, identifier: name).firstMatch
            let deleteControl = row.images["minus.circle.fill"].firstMatch
            try #require(deleteControl.waitForExistence(timeout: 5), "\(name) has no delete control in Edit")
            deleteControl.tap()
            let confirm = self.app.collectionViews.buttons["Delete"].firstMatch
            try #require(confirm.waitForExistence(timeout: 5), "\(name) has no Delete button")
            confirm.tap()
            try #require(self.app.switches[name].firstMatch.waitForNonExistence(timeout: 5), "\(name) is still in Community Lists")
        }
    }

    func expectEditingEndedWithNoOwnLists() throws {
        try #require(self.menuButton.waitForExistence(timeout: 5), "Editing did not end after the last own list was removed")
        try #require(self.app.buttons[.addCommunityListButton].firstMatch.waitForExistence(timeout: 5), "The empty state did not come back")
    }


    //MARK: - Private -
    private var navigationBar: XCUIElement {
        return self.app.navigationBars["Community Lists"].firstMatch
    }

    private var list: XCUIElement {
        return self.app.collectionViews.containing(.switch, identifier: TestLists.curatedPromotions).firstMatch
    }

    private var menuButton: XCUIElement {
        return self.navigationBar.buttons["More options"].firstMatch
    }

    private func openMenu() throws {
        try #require(self.menuButton.waitForExistence(timeout: 5), "Community Lists has no menu")
        self.menuButton.tap()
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

    func close() throws {
        let closeButton = self.app.navigationBars["Subscribe from URL"].buttons["Close"].firstMatch
        try #require(closeButton.waitForExistence(timeout: 5), "Subscribe from URL has no close button")
        closeButton.tap()
        try #require(self.urlField.waitForNonExistence(timeout: 5), "Subscribe from URL did not close")
    }

    func subscribe() throws {
        self.subscribeButton.tap()
        try #require(self.subscribeButton.waitForNonExistence(timeout: 10), "Subscribe from URL did not close")
    }
}
