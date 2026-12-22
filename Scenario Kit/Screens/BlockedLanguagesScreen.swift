//
//  BlockedLanguagesScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing
import XCTest

struct BlockedLanguagesScreen: Screen {
    let app: XCUIApplication

    func move(_ language: String, to folder: String) throws {
        try self.step("Move \(language) to \(folder)") {
            try self.open(.denyLanguageLink)
            self.recordOpening(of: FilterListScreen.viewModel)
            try self.swipeOpen(language)
            self.app.collectionViews.buttons["Folder"].firstMatch.tap()
            let folderButton = self.app.buttons[folder].firstMatch
            try #require(folderButton.waitForExistence(timeout: 5), "The folder picker has no \(folder)")
            folderButton.tap()
            try #require(folderButton.waitForNonExistence(timeout: 5), "The folder picker did not close")
            self.backToHome()
        }
    }

    func expect(_ language: String, in folder: String) throws {
        try self.step("\(language) is in \(folder) when Blocked Languages reopens") {
            try self.open(.denyLanguageLink)
            self.recordOpening(of: FilterListScreen.viewModel)
            let cell = self.cell(language)
            try #require(cell.waitForExistence(timeout: 5), "\(language) is not blocked")
            let folderLabel = cell.images["Folder: \(folder)"].firstMatch
            try #require(folderLabel.waitForExistence(timeout: 5), "\(language) is not in \(folder)")
            self.backToHome()
        }
    }

    func delete(_ language: String) throws {
        try self.step("Delete the \(language) filter") {
            try self.open(.denyLanguageLink)
            self.recordOpening(of: FilterListScreen.viewModel)
            try self.swipeOpen(language)
            self.app.collectionViews.buttons["Delete"].firstMatch.tap()
            try #require(self.cell(language).waitForNonExistence(timeout: 5), "\(language) is still blocked")
            self.backToHome()
        }
    }


    //MARK: - Private -
    private func cell(_ language: String) -> XCUIElement {
        let isLanguage = NSPredicate(format: "label CONTAINS %@", language)
        return self.app.collectionViews.cells.containing(isLanguage).firstMatch
    }

    private func swipeOpen(_ language: String) throws {
        let cell = self.cell(language)
        try #require(cell.waitForExistence(timeout: 5), "\(language) is not blocked")
        cell.swipeLeft()
    }
}
