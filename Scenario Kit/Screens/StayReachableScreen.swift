//
//  StayReachableScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 19/11/2026.
//

import Foundation
import Testing
import XCTest

struct StayReachableScreen: Screen {
    let app: XCUIApplication
    let phoneLanguages: [Language]

    static let viewModel = "StayReachableView.ViewModel"

    private let toastTitle = "Never miss a delivery!"
    private let menuSymbol = "person.badge.shield.checkmark"

    func openFromToast() throws -> StayReachableSheet {
        let toast = self.app.descendants(matching: .any)[.toast]
        try self.step("Open Stay Reachable from its toast") {
            try #require(toast.waitForExistence(timeout: 5), "No toast showed")
            try #require(toast.label.contains(self.toastTitle), "The toast showing is not Stay Reachable's: \(toast.label)")
            toast.tap()
        }
        return try self.sheet()
    }

    func openFromMenu() throws -> StayReachableSheet {
        let item = self.app.images[self.menuSymbol].firstMatch
        try self.step("Open Stay Reachable from the Add Filter menu") {
            try self.openAddFilterMenu()
            if !item.waitForExistence(timeout: 5) {
                try self.openAddFilterMenu()
            }
            try #require(item.waitForExistence(timeout: 5), "Stay Reachable is not in the Add Filter menu")
            item.tap()
        }
        return try self.sheet()
    }


    //MARK: - Private -
    private func sheet() throws -> StayReachableSheet {
        let sheet = StayReachableSheet(app: self.app, phoneLanguages: self.phoneLanguages)
        try sheet.expectOpen()
        self.recordOpening(of: Self.viewModel)
        return sheet
    }

    private func openAddFilterMenu() throws {
        let addFilter = self.app.buttons[.addFilterMenuButton]
        try #require(addFilter.waitForExistence(timeout: 5), "The add filter button is missing")
        addFilter.tap()
    }
}

struct StayReachableSheet: Screen {
    enum Field: String {
        case firstName
        case surname
        case street

        var element: TestIdentifier {
            switch self {
            case .firstName:
                return .stayReachableFirstNameField
            case .surname:
                return .stayReachableSurnameField
            case .street:
                return .stayReachableStreetField
            }
        }
    }

    let app: XCUIApplication
    let phoneLanguages: [Language]

    private let maxRevealSwipes = 5

    private var addButton: XCUIElement {
        return self.app.buttons[.stayReachableAddButton]
    }

    private var sections: [Language] {
        let appLanguage = self.phoneLanguages.first ?? .english
        let otherLanguages = self.phoneLanguages.filter { $0 != appLanguage && $0 != .english }
        let sections: [Language]
        if appLanguage == .english {
            sections = [.english] + otherLanguages
        } else {
            sections = [appLanguage, .english] + otherLanguages
        }
        return sections
    }

    func expectOpen() throws {
        try #require(self.addButton.waitForExistence(timeout: 5), "Stay Reachable did not open")
    }

    func expect(_ language: Language, header: String, firstNameLabel: String) throws {
        try self.step("The \(language.rawValue) section reads \"\(header)\" and \"\(firstNameLabel)\"") {
            try self.reveal(self.field(.firstName, in: language))
            let fieldLabel = self.app.staticTexts[firstNameLabel].firstMatch
            try #require(fieldLabel.exists, "The \(language.rawValue) section's first name is not labeled in its language")

            let headerPredicate = NSPredicate(format: "label CONTAINS %@", header)
            let headerElement = self.app.buttons.matching(headerPredicate).firstMatch
            try #require(headerElement.exists, "No \"\(header)\" section header")
        }
    }

    func fill(_ language: Language, firstName: String = "", surname: String = "", street: String = "") throws {
        let texts: [(Field, String)] = [(.firstName, firstName), (.surname, surname), (.street, street)]
        try self.step("Fill the \(language.rawValue) section: \(firstName) \(surname), \(street)") {
            for (field, text) in texts {
                guard !text.isEmpty else { continue }
                let element = self.field(field, in: language)
                try self.reveal(element)
                try self.type(text + "\n", into: element)
                try #require(element.value as? String == text, "The \(language.rawValue) \(field.rawValue) did not take \"\(text)\"")
            }
        }
    }

    func expectFilled(_ language: Language, firstName: String, surname: String, street: String) throws {
        let texts: [(Field, String)] = [(.firstName, firstName), (.surname, surname), (.street, street)]
        try self.step("The \(language.rawValue) section is filled in: \(firstName) \(surname), \(street)") {
            for (field, text) in texts {
                let element = self.field(field, in: language)
                try self.reveal(element)
                try #require(element.value as? String == text, "The \(language.rawValue) \(field.rawValue) is not \"\(text)\"")
            }
        }
    }

    func expectSkipped(_ text: String, because reason: String) throws {
        try self.step("\"\(text)\" is skipped: \(reason)") {
            let predicate = NSPredicate(format: "identifier == %@ AND label CONTAINS %@ AND label CONTAINS %@",
                                        TestIdentifier.stayReachableSkippedNote.rawValue, text, reason)
            let note = self.app.staticTexts.matching(predicate).firstMatch
            try #require(note.waitForExistence(timeout: 5), "No note says \"\(text)\" \(reason)")
        }
    }

    func expectNoSkippedNotes() throws {
        try self.step("No text is marked as skipped") {
            let notes = self.app.staticTexts.matching(identifier: TestIdentifier.stayReachableSkippedNote.rawValue)
            try #require(notes.count == 0, "A skipped note shows: \(notes.firstMatch.label)")
        }
    }

    func expectAddButton(_ title: String) throws {
        try self.step("The add button reads \"\(title)\"") {
            try #require(self.addButton.wait(for: \.label, toEqual: title, timeout: 5), "The add button reads \"\(self.addButton.label)\"")
            try #require(self.addButton.isEnabled, "The add button is disabled")
        }
    }

    func expectNothingToAdd() throws {
        try self.step("Nothing is left to add") {
            try #require(self.addButton.waitForExistence(timeout: 5), "The add button is missing")
            try #require(self.addButton.wait(for: \.isEnabled, toEqual: false, timeout: 5), "The add button is enabled with nothing new to add")
        }
    }

    func add() throws {
        try self.step("Add the allowed texts") {
            self.addButton.tap()
            try #require(self.addButton.waitForNonExistence(timeout: 5), "Stay Reachable did not close")
        }
    }

    func expect(_ field: Field, in language: Language, toRead text: String) throws {
        try self.step("The \(language.rawValue) \(field.rawValue) reads \"\(text)\"") {
            let element = self.field(field, in: language)
            try self.reveal(element)
            let value = element.value as? String ?? ""
            let placeholder = element.placeholderValue ?? ""
            let shownText = value == placeholder ? "" : value
            try #require(shownText == text, "The \(language.rawValue) \(field.rawValue) reads \"\(shownText)\"")
        }
    }

    func clear(_ field: Field, in language: Language) throws {
        try self.step("Clear the \(language.rawValue) \(field.rawValue)") {
            let element = self.field(field, in: language)
            try self.reveal(element)
            let text = element.value as? String ?? ""
            try self.type(String(repeating: XCUIKeyboardKey.delete.rawValue, count: text.count), into: element)
            let remaining = element.value as? String ?? ""
            try #require(remaining.isEmpty || remaining == element.placeholderValue, "The \(language.rawValue) \(field.rawValue) still reads \"\(remaining)\"")
            try self.hideKeyboard()
        }
    }

    func removeSection(headed header: String) throws {
        try self.step("Remove the \(header) section") {
            try self.hideKeyboard()
            let headerButton = self.sectionHeader(header)
            let isRemove = NSPredicate(format: "label == %@ AND value CONTAINS %@", "Remove Language", header)
            let remove = self.app.buttons.matching(isRemove).firstMatch
            try self.reveal(headerButton)
            try #require(remove.isHittable, "The \(header) section has no remove button")
            remove.tap()
            try #require(headerButton.waitForNonExistence(timeout: 5), "The \(header) section is still there")
        }
    }

    func addSection(_ languageName: String, headed header: String) throws {
        try self.step("Add a \(languageName) section from Add Language") {
            try self.hideKeyboard()
            let addLanguage = self.app.buttons["Add Language"].firstMatch
            try self.reveal(addLanguage)
            addLanguage.tap()
            let isLanguage = NSPredicate(format: "label BEGINSWITH %@", languageName)
            let item = self.app.buttons.matching(isLanguage).firstMatch
            try #require(item.waitForExistence(timeout: 5), "Add Language did not offer \(languageName)")
            item.tap()
            try #require(self.sectionHeader(header).waitForExistence(timeout: 5), "No \(header) section after adding \(languageName)")
        }
    }

    func close() throws {
        try self.step("Close Stay Reachable") {
            self.app.buttons[.closeButton].tap()
            try #require(self.addButton.waitForNonExistence(timeout: 5), "Stay Reachable did not close")
        }
    }


    //MARK: - Private -
    private func hideKeyboard() throws {
        let keyboard = self.app.keyboards.firstMatch
        guard keyboard.waitForExistence(timeout: 2) else { return }
        self.app.typeText("\n")
        try #require(keyboard.waitForNonExistence(timeout: 5), "The keyboard did not close")
    }

    private func sectionHeader(_ header: String) -> XCUIElement {
        let isHeader = NSPredicate(format: "label CONTAINS %@", header)
        return self.app.buttons.matching(isHeader).firstMatch
    }

    private func field(_ field: Field, in language: Language) -> XCUIElement {
        let index = self.sections.firstIndex(of: language) ?? 0
        let fields = self.app.textFields.matching(identifier: field.element.rawValue)
        return fields.element(boundBy: index)
    }

    private func reveal(_ element: XCUIElement) throws {
        if self.app.keyboards.firstMatch.exists {
            try self.hideKeyboard()
        }
        let list = self.app.collectionViews.firstMatch
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < self.maxRevealSwipes {
            list.swipeUp()
            swipes += 1
        }
        try #require(element.isHittable, "\(element) is not on screen")
    }
}
