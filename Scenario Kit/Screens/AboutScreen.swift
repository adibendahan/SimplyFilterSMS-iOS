//
//  AboutScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCUIAutomation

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

    func close() throws {
        try self.step("Close About") {
            self.closeButton.tap()
            try #require(self.closeButton.waitForNonExistence(timeout: 5), "About did not close")
        }
    }
}
