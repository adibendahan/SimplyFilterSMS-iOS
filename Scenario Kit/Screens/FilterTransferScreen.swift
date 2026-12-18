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

    private let saveToFiles = "Save to Files"

    private var confirmButton: XCUIElement {
        return self.app.buttons[.transferConfirmButton]
    }

    func exportToFiles(named fileName: String) throws {
        try self.step("Export all filters to \(fileName)") {
            try self.openFilterTool(.exportFilters)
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
            try self.openFilterTool(.importFilters)
            let file = self.app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", fileName)).firstMatch
            try #require(file.waitForExistence(timeout: 10), "\(fileName) is not in the file picker")
            file.tap()

            try #require(self.confirmButton.waitUntil(\.isEnabled, timeout: 10), "Import Filters did not open with filters selected")
            self.confirmButton.tap()
            try #require(self.confirmButton.waitForNonExistence(timeout: 8), "Import Filters did not close")
        }
    }
}
