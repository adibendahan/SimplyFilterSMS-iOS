//
//  AIFilteringScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import XCUIAutomation

struct AIFilteringScreen: Screen {
    let app: XCUIApplication

    private let downloadTimeout: TimeInterval = 20

    func turnOn(_ language: Language) throws {
        try self.step("Turn on AI Filtering for \(language)") {
            try self.setLanguage(language, isOn: true)
        }
    }

    func turnOff(_ language: Language) throws {
        try self.step("Turn off AI Filtering for \(language)") {
            try self.setLanguage(language, isOn: false)
        }
    }

    //MARK: - Private -
    private func setLanguage(_ language: Language, isOn: Bool) throws {
        try self.open(.filterListsLink)
        try self.setSwitch(self.app.switches[language.element].firstMatch, isOn: isOn, timeout: self.downloadTimeout)
        self.backToHome()
    }
}
