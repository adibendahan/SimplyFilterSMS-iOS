//
//  FilterListScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Testing
import XCUIAutomation

struct FilterListScreen: Screen {
    enum Kind: String {
        case allow
        case deny

        var link: TestIdentifier {
            switch self {
            case .allow:
                return .allowFiltersLink
            case .deny:
                return .denyFiltersLink
            }
        }
    }

    let app: XCUIApplication
    let kind: Kind

    func add(_ text: String,
             folder: Folder? = nil,
             target: Target = .all,
             matching: Matching = .contains,
             letterCase: LetterCase = .insensitive) throws {
        try self.step("Add \(self.kind.rawValue) filter \"\(text)\"") {
            try self.open(self.kind.link)
            try self.tap(self.app.buttons[.addFilterButton], opening: self.app.textFields[.filterText])
            self.showAllOptions(probe: target.element)

            let caseOption = matching == .regex ? nil : letterCase
            try self.select(folder: folder, target: target, matching: matching, letterCase: caseOption)
            try self.type(text + "\n", into: self.app.textFields[.filterText])
            try self.dismissKeyboard()

            let confirm = self.app.buttons[.addFilterConfirmButton]
            confirm.tap()
            try #require(confirm.waitForNonExistence(timeout: 5), "Add Filter did not close")
            try #require(self.row(text).waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            self.backToHome()
        }
    }

    func edit(_ text: String,
              to newText: String,
              folder: Folder? = nil,
              target: Target? = nil,
              matching: Matching? = nil,
              letterCase: LetterCase? = nil) throws {
        try self.step("Edit \(self.kind.rawValue) filter \"\(text)\" to \"\(newText)\"") {
            try self.open(self.kind.link)
            let cell = self.cell(text)
            try #require(cell.waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            cell.buttons[.editFilterButton].tap()

            let textField = self.app.textFields[.filterText]
            try #require(textField.waitForExistence(timeout: 5), "The filter editor did not open")
            try self.select(folder: folder, target: target, matching: matching, letterCase: letterCase)
            try self.clear(textField)
            try self.type(newText + "\n", into: textField)
            try self.dismissKeyboard()

            self.app.buttons[.addFilterConfirmButton].tap()
            try #require(textField.waitForNonExistence(timeout: 5), "The filter editor did not close")
            try #require(self.row(newText).waitForExistence(timeout: 5), "\"\(newText)\" is not in the \(self.kind.rawValue) list")
            try #require(self.row(text).waitForNonExistence(timeout: 5), "\"\(text)\" is still in the \(self.kind.rawValue) list")
            self.backToHome()
        }
    }

    func delete(_ text: String) throws {
        try self.step("Delete \(self.kind.rawValue) filter \"\(text)\"") {
            try self.open(self.kind.link)
            let cell = self.cell(text)
            try #require(cell.waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            self.swipeToDelete(cell)
            try #require(self.row(text).waitForNonExistence(timeout: 5), "\"\(text)\" is still in the \(self.kind.rawValue) list")
            self.backToHome()
        }
    }

    //MARK: - Private -
    private func row(_ text: String) -> XCUIElement {
        return self.app.collectionViews.textFields[text].firstMatch
    }

    private func cell(_ text: String) -> XCUIElement {
        return self.app.collectionViews.cells.containing(.textField, identifier: text).firstMatch
    }

    private func showAllOptions(probe option: TestIdentifier) {
        let option = self.app.segmentedControls.buttons[option]
        if !option.waitForExistence(timeout: 3) {
            self.app.buttons[.expandButton].tap()
        }
    }

    private func select(folder: Folder?, target: Target?, matching: Matching?, letterCase: LetterCase?) throws {
        if let folder {
            try self.select(folder.element)
        }
        if let target {
            try self.select(target.element)
        }
        if let matching {
            try self.select(matching.element)
        }
        if let letterCase {
            try self.select(letterCase.element)
        }
    }

    private func select(_ identifier: TestIdentifier) throws {
        let option = self.app.segmentedControls.buttons[identifier]
        option.tap()
        try #require(option.waitUntil(\.isSelected, timeout: 5), "\(identifier.rawValue) was not selected")
    }
}
