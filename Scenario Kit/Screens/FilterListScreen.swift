//
//  FilterListScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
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

    static let viewModel = "FiltersView.ViewModel"
    static let editorViewModel = "FilterEditorView.ViewModel"

    func add(_ text: String,
             folder: Folder? = nil,
             target: Target = .all,
             matching: Matching = .contains,
             letterCase: LetterCase = .insensitive) throws {
        try self.step("Add \(self.kind.rawValue) filter \"\(text)\"") {
            try self.openList()
            try self.tap(self.app.buttons[.addFilterButton], opening: self.app.textFields[.filterText])
            self.recordOpening(of: Self.editorViewModel)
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
            try self.openList()
            let cell = self.cell(text)
            try #require(cell.waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            cell.buttons[.editFilterButton].tap()

            let textField = self.app.textFields[.filterText]
            try #require(textField.waitForExistence(timeout: 5), "The filter editor did not open")
            self.recordOpening(of: Self.editorViewModel)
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
            try self.openList()
            let cell = self.cell(text)
            try #require(cell.waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            self.swipeToDelete(cell)
            try #require(self.row(text).waitForNonExistence(timeout: 5), "\"\(text)\" is still in the \(self.kind.rawValue) list")
            self.backToHome()
        }
    }

    func openAddFilter() throws {
        try self.step("Open Add Filter on the \(self.kind.rawValue) list") {
            try self.openList()
            try self.tap(self.app.buttons[.addFilterButton], opening: self.app.textFields[.filterText])
            self.recordOpening(of: Self.editorViewModel)
        }
    }

    func expectOptionsShownWithoutMore() throws {
        try #require(self.app.segmentedControls.buttons[.targetAllOption].waitForExistence(timeout: 3), "Add Filter did not remember More")
    }

    func typeFilterText(_ text: String) throws {
        try self.type(text + "\n", into: self.app.textFields[.filterText])
        try self.dismissKeyboard()
    }

    func expectDuplicate() throws {
        try self.step("The filter is marked as a duplicate and can't be added") {
            try #require(self.app.staticTexts["Duplicate Filter"].firstMatch.waitForExistence(timeout: 5), "No duplicate warning")
            try #require(!self.app.buttons[.addFilterConfirmButton].isEnabled, "Add is enabled for a duplicate")
        }
    }

    func closeEditor() throws {
        try self.step("Close Add Filter") {
            self.app.buttons[.closeButton].firstMatch.tap()
            try #require(self.app.textFields[.filterText].waitForNonExistence(timeout: 5), "Add Filter did not close")
            self.backToHome()
        }
    }

    func addRegex(_ pattern: String, matching testText: String) throws {
        try self.step("Add the \(self.kind.rawValue) pattern \(pattern), tested against \"\(testText)\"") {
            try self.openAddFilter()
            self.showAllOptions(probe: Matching.regex.element)
            try self.select(Matching.regex.element)
            try self.typeFilterText(pattern)
            let testField = self.app.textFields["Test text"].firstMatch
            try #require(testField.waitForExistence(timeout: 5), "No test field for a pattern")
            try self.type(testText + "\n", into: testField)
            try #require(self.app.staticTexts["Match"].firstMatch.waitForExistence(timeout: 5), "\"\(testText)\" does not match \(pattern)")
            try self.dismissKeyboard()

            let confirm = self.app.buttons[.addFilterConfirmButton]
            confirm.tap()
            try #require(confirm.waitForNonExistence(timeout: 5), "Add Filter did not close")
            try #require(self.row(pattern).waitForExistence(timeout: 5), "\(pattern) is not in the \(self.kind.rawValue) list")
            self.backToHome()
        }
    }

    func expectNoMatchingChoiceWhenEditing(_ text: String) throws {
        try self.step("Editing \(text) offers no matching choice") {
            try self.openList()
            let cell = self.cell(text)
            try #require(cell.waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            cell.buttons[.editFilterButton].tap()
            try #require(self.app.segmentedControls.buttons[.targetAllOption].waitForExistence(timeout: 5), "The filter editor did not open")
            self.recordOpening(of: Self.editorViewModel)
            try #require(!self.app.segmentedControls.buttons[.matchingContainsOption].exists, "A pattern can be switched to another matching")
            self.app.navigationBars.buttons["BackButton"].firstMatch.tap()
            try #require(self.app.textFields[.filterText].waitForNonExistence(timeout: 5), "The filter editor did not close")
            self.backToHome()
        }
    }

    func editInPlace(_ text: String, to newText: String) throws {
        try self.step("Change \(self.kind.rawValue) filter \"\(text)\" to \"\(newText)\" in its row") {
            try self.openList()
            let field = self.row(text)
            try #require(field.waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            try self.clear(field)
            field.typeText(newText + "\n")
            try #require(self.row(newText).waitForExistence(timeout: 5), "\"\(newText)\" is not in the \(self.kind.rawValue) list")
            self.backToHome()
        }
    }

    func deleteWithEdit(_ texts: [String]) throws {
        try self.step("Select \(texts) with Edit and delete them") {
            try self.openList()
            let listMenu = NSPredicate(format: "label == %@ AND identifier != %@", "More options", TestIdentifier.appMenuButton.rawValue)
            let menu = self.app.navigationBars.buttons.matching(listMenu).firstMatch
            try #require(menu.waitForExistence(timeout: 5), "The list has no menu")
            menu.tap()
            let edit = self.app.buttons["Edit"].firstMatch
            try #require(edit.waitForExistence(timeout: 5), "Edit is not in the menu")
            edit.tap()
            for text in texts {
                let cell = self.cell(text)
                try #require(cell.waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
                cell.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.5)).tap()
            }
            let delete = self.app.buttons["Delete (\(texts.count))"].firstMatch
            try #require(delete.waitForExistence(timeout: 5), "No Delete (\(texts.count)) button")
            delete.tap()
            for text in texts {
                try #require(self.row(text).waitForNonExistence(timeout: 5), "\"\(text)\" is still in the \(self.kind.rawValue) list")
            }
        }
    }

    func leave() throws {
        try self.step("Leave the \(self.kind.rawValue) list") {
            try self.openList()
            guard self.usesSplitLayout else {
                self.backToHome()
                return
            }
            try self.open(.communityListsLink)
            self.recordOpening(of: CommunityListsScreen.viewModel)
        }
    }

    func expectInList(_ text: String, notIn oldText: String) throws {
        try self.step("The \(self.kind.rawValue) list shows \"\(text)\" and not \"\(oldText)\" when reopened") {
            try self.openList()
            try #require(self.row(text).waitForExistence(timeout: 5), "\"\(text)\" is not in the \(self.kind.rawValue) list")
            try #require(!self.row(oldText).exists, "\"\(oldText)\" is still in the \(self.kind.rawValue) list")
            self.backToHome()
        }
    }

    func expectEmptyState() throws {
        try #require(self.app.buttons[.addFilterButton].firstMatch.waitForExistence(timeout: 5), "The empty state did not come back")
        self.backToHome()
    }


    //MARK: - Private -
    private func openList() throws {
        try self.open(self.kind.link)
        self.recordOpening(of: Self.viewModel)
    }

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
