//
//  HomeScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import XCUIAutomation

struct HomeScreen: Screen {
    let app: XCUIApplication

    func turnOn(_ smartFilter: SmartFilter) throws {
        try self.step("Turn on \(smartFilter.rawValue)") {
            try self.setSwitch(self.app.switches[smartFilter.element], isOn: true)
        }
    }

    func turnOff(_ smartFilter: SmartFilter) throws {
        try self.step("Turn off \(smartFilter.rawValue)") {
            try self.setSwitch(self.app.switches[smartFilter.element], isOn: false)
        }
    }
}
