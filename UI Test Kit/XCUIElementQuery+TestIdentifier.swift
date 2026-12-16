//
//  Element.swift
//  UI Test Kit
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import XCUIAutomation

extension XCUIElementQuery {
    subscript(_ identifier: TestIdentifier) -> XCUIElement {
        return self[identifier.rawValue].firstMatch
    }
}
