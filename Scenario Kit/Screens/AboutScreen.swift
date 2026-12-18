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

    private var closeButton: XCUIElement {
        return self.app.buttons["AboutView.closeButton"].firstMatch
    }

    private var versionButton: XCUIElement {
        let isVersion = NSPredicate(format: "label BEGINSWITH %@", "Version ")
        return self.app.buttons.matching(isVersion).firstMatch
    }

    private var toast: XCUIElement {
        return self.app.descendants(matching: .any)[.toast]
    }

    private var notesButton: XCUIElement {
        return self.app.buttons["Developer Notes"].firstMatch
    }

    private var notesText: XCUIElementQuery {
        let isNotes = NSPredicate(format: "label CONTAINS %@", self.notesExcerpt)
        return self.app.staticTexts.matching(isNotes)
    }

    private var aboutList: XCUIElement {
        let isNotesRow = NSPredicate(format: "label == %@ OR label CONTAINS %@", "Developer Notes", self.notesExcerpt)
        return self.app.collectionViews.containing(isNotesRow).firstMatch
    }

    private let notesExcerpt = "This project started as a personal quest"
    private let peekMaxHeight: CGFloat = 60
    private let versionLabelPattern = #"^Version \d+(\.\d+)+$"#
    private let copiedToastText = "Copied to clipboard"

    private var menuItem: XCUIElement {
        return self.app.images["info.circle"].firstMatch
    }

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
            let label = self.versionButton.label
            let isReadable = label.range(of: self.versionLabelPattern, options: .regularExpression) != nil
            try #require(isReadable, "VoiceOver reads the version as \"\(label)\"")
            self.versionButton.tap()
            try #require(self.toast.waitForExistence(timeout: 5), "No toast showed over About")
            try #require(self.toast.label.contains(self.copiedToastText), "The toast showing is not the copied toast: \(self.toast.label)")
            try #require(self.closeButton.exists, "About closed when the toast showed")
        }
    }

    func expectNotesCollapsed() throws {
        try self.step("Developer Notes are collapsed to a short peek") {
            try #require(self.notesButton.waitForExistence(timeout: 5), "Developer Notes are not on About")
            try #require(self.notesText.firstMatch.waitForExistence(timeout: 5), "The notes peek is not on About")
            try #require(self.notesText.count == 1, "\(self.notesText.count) notes texts show while they are collapsed")
            let peekHeight = self.notesText.firstMatch.frame.height
            try #require(peekHeight <= self.peekMaxHeight, "The notes peek is \(peekHeight) points tall, more than two lines")
        }
    }

    func expandNotes() throws {
        try self.step("Expand Developer Notes") {
            self.notesButton.tap()
            try #require(self.waitForNotes(toBePeek: false), "The full notes text did not show")
            self.aboutList.swipeUp(velocity: .slow)
            try #require(self.notesText.count == 1, "\(self.notesText.count) notes texts show below the full text; the peek did not hide")
            self.aboutList.swipeDown(velocity: .slow)
            let isBackInView = self.notesButton.waitForExistence(timeout: 5) && self.notesButton.isHittable
            try #require(isBackInView, "Developer Notes did not scroll back into view")
        }
    }

    func collapseNotes() throws {
        try self.step("Collapse Developer Notes") {
            self.notesButton.tap()
            try #require(self.waitForNotes(toBePeek: true), "The notes did not collapse back to the peek")
        }
    }

    func close() throws {
        try self.step("Close About") {
            self.closeButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 5), "About did not close")
        }
    }


    //MARK: - Private -
    private func waitForNotes(toBePeek isPeek: Bool) -> Bool {
        let notes = self.notesText.firstMatch
        let maxHeight = self.peekMaxHeight
        let reached = NSPredicate { _, _ in
            guard notes.exists else { return false }
            let isShort = notes.frame.height <= maxHeight
            return isShort == isPeek
        }
        let expectation = XCTNSPredicateExpectation(predicate: reached, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        return result == .completed
    }
}
