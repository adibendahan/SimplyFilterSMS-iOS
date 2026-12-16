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
    func test_e164_match() {
        // +972 — Israel
        let entry = CallingCodes.callingCode(for: "+97250123456")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+972")
    }

    @Test
    func test_formattedNumber_normalization() {
        // Spaces, dashes, parentheses should be stripped
        let entry = CallingCodes.callingCode(for: "+972 050-123-4567")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+972")
    }

    @Test
    func test_alphanumericSender_returnsNil() {
        #expect(CallingCodes.callingCode(for: "Apple") == nil)
        #expect(CallingCodes.callingCode(for: "BANK") == nil)
    }

    @Test
    func test_localFormatNumber_returnsNil() {
        // No leading +
        #expect(CallingCodes.callingCode(for: "0501234567") == nil)
        #expect(CallingCodes.callingCode(for: "12345") == nil)
    }

    @Test
    func test_unrecognizedPlusPrefix_returnsNil() {
        // +0 is not a valid ITU country code
        #expect(CallingCodes.callingCode(for: "+0123456789") == nil)
    }

    @Test
    func test_nanpGroupedCode() {
        // +1868 is Trinidad — should resolve to the NANP group (+1)
        let entry = CallingCodes.callingCode(for: "+18682001234")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+1")
        #expect(entry?.isoCountryCodes.contains("US") ?? false)
    }

    @Test
    func test_sharedCode_plusSeven() {
        // +7 — Russia & Kazakhstan
        let entry = CallingCodes.callingCode(for: "+79161234567")
        #expect(entry != nil)
        #expect(entry?.callingCode == "+7")
        #expect(entry?.isoCountryCodes.contains("RU") ?? false)
    }

    @Test
    func test_everyCode_findsItsOwnCountry() {
        for entry in CallingCodeEntry.allCases {
            #expect(CallingCodes.callingCode(for: "\(entry.callingCode)5550123") == entry)
        }
    }

    @Test
    func test_everyCode_hasANameAndAFlag() {
        for entry in CallingCodeEntry.allCases {
            #expect(!entry.displayName.isEmpty)
            #expect(entry.flagEmoji.count == 1, "\(entry) has no flag")
            #expect(entry.flagEmoji != "🌍", "\(entry) has no flag")
        }
    }

    @Test
    func test_longestPrefixWins() {
        // +972 should win over a hypothetical +97 or +9 match
        let entry = CallingCodes.callingCode(for: "+97250000000")
        #expect(entry?.callingCode == "+972")
    }
}
