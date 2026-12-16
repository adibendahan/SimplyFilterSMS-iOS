//
//  CallingCodesTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
struct CallingCodesTests {

    @Test
    func `An international number finds its country code`() {
        // +972 — Israel
        let entry = CallingCodes.callingCode(for: "+97250123456")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+972")
    }

    @Test
    func `Spaces and dashes in a number are ignored`() {
        // Spaces, dashes, parentheses should be stripped
        let entry = CallingCodes.callingCode(for: "+972 050-123-4567")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+972")
    }

    @Test
    func `A named sender has no country code`() {
        #expect(CallingCodes.callingCode(for: "Apple") == nil)
        #expect(CallingCodes.callingCode(for: "BANK") == nil)
    }

    @Test
    func `A local number has no country code`() {
        // No leading +
        #expect(CallingCodes.callingCode(for: "0501234567") == nil)
        #expect(CallingCodes.callingCode(for: "12345") == nil)
    }

    @Test
    func `An unknown prefix has no country code`() {
        // +0 is not a valid ITU country code
        #expect(CallingCodes.callingCode(for: "+0123456789") == nil)
    }

    @Test
    func `A Caribbean number belongs to the shared +1 code`() {
        // +1868 is Trinidad — should resolve to the NANP group (+1)
        let entry = CallingCodes.callingCode(for: "+18682001234")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+1")
        #expect(entry?.isoCountryCodes.contains("US") ?? false)
    }

    @Test
    func `A Russian number belongs to the shared +7 code`() {
        // +7 — Russia & Kazakhstan
        let entry = CallingCodes.callingCode(for: "+79161234567")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+7")
        #expect(entry?.isoCountryCodes.contains("RU") ?? false)
    }

    @Test
    func `Every country code finds its own country`() {
        for entry in CallingCodeEntry.allCases {
            #expect(CallingCodes.callingCode(for: "\(entry.callingCode)5550123") == entry)
        }
    }

    @Test
    func `Every country code has a name and a flag`() {
        for entry in CallingCodeEntry.allCases {
            #expect(!entry.displayName.isEmpty)
            #expect(entry.flagEmoji.count == 1, "\(entry) has no flag")
            #expect(entry.flagEmoji != "🌍", "\(entry) has no flag")
        }
    }

    @Test
    func `The longest matching code wins`() {
        // +972 should win over a hypothetical +97 or +9 match
        let entry = CallingCodes.callingCode(for: "+97250000000")
        #expect(entry?.callingCode == "+972")
    }
}
