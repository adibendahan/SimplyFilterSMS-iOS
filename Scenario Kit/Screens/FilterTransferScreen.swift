//
//  FilterTransferScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import Testing
import XCUIAutomation

struct FilterTransferScreen: Screen {
    let app: XCUIApplication

    static let viewModel = "FilterTransferPreviewView.ViewModel"

    private let saveToFiles = "Save to Files"

    private var confirmButton: XCUIElement {
        return self.app.buttons[.transferConfirmButton]
    }

    func exportToFiles(named fileName: String) throws {
        try self.step("Export all filters to \(fileName)") {
            try self.openFilterTool(.exportFilters)
            self.recordOpening(of: Self.viewModel)
            self.confirmButton.tap()
            let saveToFiles = self.app.cells[self.saveToFiles].firstMatch
            let fileNameField = self.app.textFields["DOCPicker.filenameTextField"].firstMatch
            saveToFiles.tap()
            if !fileNameField.waitForExistence(timeout: 4) && saveToFiles.exists {
                saveToFiles.tap()
            }
            try #require(fileNameField.waitForExistence(timeout: 8), "Save to Files did not open")
            fileNameField.tap()
            let suggestedName = fileNameField.value as? String ?? ""
            let deletes = String(repeating: XCUIKeyboardKey.delete.rawValue, count: suggestedName.count)
            fileNameField.typeText(deletes + fileName)

            let save = self.app.buttons["DOCPicker.actionButton"].firstMatch
            try #require(save.waitUntil(\.isHittable), "Save is not tappable")
            save.tap()
            try #require(save.waitForNonExistence(timeout: 8), "Save to Files did not close")
            try #require(self.confirmButton.waitForNonExistence(timeout: 8), "Export Filters did not close")
        }
    }

    func importFromFiles(named fileName: String) throws {
        try self.step("Import all filters from \(fileName)") {
            try self.openImport(named: fileName)
            self.confirmButton.tap()
            try #require(self.confirmButton.waitForNonExistence(timeout: 8), "Import Filters did not close")
        }
    }

    func chooseImportFile(named fileName: String) throws {
        try self.openFilterTool(.importFilters)
        self.recordOpening(of: Self.viewModel)
        let file = self.app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", fileName)).firstMatch
        try #require(file.waitForExistence(timeout: 10), "\(fileName) is not in the file picker")
        file.tap()
    }

    func openImport(named fileName: String) throws {
        try self.chooseImportFile(named: fileName)
        try #require(self.confirmButton.waitUntil(\.isEnabled, timeout: 10), "Import Filters did not open with filters selected")
    }

    func openExport() throws {
        try self.step("Open Export Filters") {
            try self.openFilterTool(.exportFilters)
            self.recordOpening(of: Self.viewModel)
            try #require(self.confirmButton.waitUntil(\.isEnabled, timeout: 5), "Export Filters did not open with filters selected")
        }
    }

    func expect(_ listName: String, toHave count: Int) throws {
        let countText = count == 0 ? "No filters" : "\(count) filter"
        let isCount = NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", listName, countText)
        let row = self.app.buttons.matching(isCount).firstMatch
        try #require(row.waitForExistence(timeout: 5), "\(listName) does not show \(count) selected")
    }

    func leaveOut(_ listName: String, from title: String) throws {
        try self.step("Leave out every filter in \(listName)") {
            let row = self.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", listName)).firstMatch
            try #require(row.waitForExistence(timeout: 5), "\(title) has no \(listName)")
            row.tap()
            let selectNone = self.app.buttons["Select None"].firstMatch
            try #require(selectNone.waitForExistence(timeout: 5), "\(listName) has no Select None")
            selectNone.tap()
            try #require(self.app.buttons["Select All"].firstMatch.waitForExistence(timeout: 5), "Select None did not clear \(listName)")
            self.app.navigationBars[listName].buttons.element(boundBy: 0).tap()
            try #require(self.app.navigationBars[title].waitForExistence(timeout: 5), "Did not go back to \(title)")
        }
    }

    func close(_ title: String) throws {
        try self.step("Close \(title)") {
            self.app.navigationBars[title].buttons["Close"].firstMatch.tap()
            try #require(self.confirmButton.waitForNonExistence(timeout: 5), "\(title) did not close")
        }
    }

    func exportThenCloseTheShareSheet() throws {
        try self.step("Export, then close the share sheet, which closes Export Filters") {
            self.confirmButton.tap()
            let saveToFiles = self.app.cells[self.saveToFiles].firstMatch
            try #require(saveToFiles.waitForExistence(timeout: 8), "The share sheet did not open")
            let closeShareSheet = self.app.otherElements["ActivityListView"].buttons["Close"].firstMatch
            try #require(closeShareSheet.waitForExistence(timeout: 5), "The share sheet has no Close")
            closeShareSheet.tap()
            try #require(self.confirmButton.waitForNonExistence(timeout: 8), "Export Filters did not close with the share sheet")
        }
    }

    func importLeavingOut(_ listName: String, fromFileNamed fileName: String) throws {
        try self.step("Import \(fileName) without \(listName)") {
            try self.openImport(named: fileName)
            try self.leaveOut(listName, from: "Import Filters")
            self.confirmButton.tap()
            try #require(self.confirmButton.waitForNonExistence(timeout: 8), "Import Filters did not close")
        }
    }
}
