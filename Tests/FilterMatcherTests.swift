//
//  FilterMatcherTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 06/12/2026.
//

import XCTest
@testable import Simply_Filter_SMS

class FilterMatcherTests: XCTestCase {

    struct WholeWordTestCase {
        let text: String
        let filterCase: FilterCase
        let body: String
        let expectedMatch: Bool
    }


    //MARK: Tests
    func test_isMatching_wholeWord() {
        let testCases: [WholeWordTestCase] = [
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Get free cash", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "free", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Get freedom", expectedMatch: false),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Carefree day", expectedMatch: false),
            WholeWordTestCase(text: "Free", filterCase: .caseSensitive, body: "Get free cash", expectedMatch: false)
        ]

        self.run(testCases)
    }

    func test_isMatching_wholeWord_afterMultiUnitCharacters() {
        let testCases: [WholeWordTestCase] = [
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🎁 Get free cash", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseSensitive, body: "🎁 Get free cash", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🇮🇱 Get free cash", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "👨‍👩‍👧 Get free cash", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "שָׁלוֹם free cash", expectedMatch: true),
            WholeWordTestCase(text: "win", filterCase: .caseInsensitive, body: "İİ win", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🎁 Get freedom", expectedMatch: false),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "👨‍👩‍👧 freely, ok", expectedMatch: false)
        ]

        self.run(testCases)
    }

    func test_isMatching_wholeWord_laterOccurrence() {
        let testCases: [WholeWordTestCase] = [
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "freedom is free", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Freebies! Claim your free gift", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "freedom, carefree, freely", expectedMatch: false),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🎁 freedom 🎁 free", expectedMatch: true)
        ]

        self.run(testCases)
    }

    func test_isMatching_wholeWord_digitsArePartOfTheWord() {
        let testCases: [WholeWordTestCase] = [
            WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Get 50% off", expectedMatch: true),
            WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Your code is 150", expectedMatch: false),
            WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Save 500 now", expectedMatch: false),
            WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Code 150, now 50 off", expectedMatch: true),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "free2win", expectedMatch: false),
            WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Get free 2day", expectedMatch: true)
        ]

        self.run(testCases)
    }

    func test_isMatching_wholeWord_accentStoredEitherWay() {
        let singleCharacter = "caf\u{E9}"
        let letterAndMark = "cafe\u{301}"
        let testCases: [WholeWordTestCase] = [
            WholeWordTestCase(text: singleCharacter, filterCase: .caseInsensitive, body: "Le \(letterAndMark) ok", expectedMatch: true),
            WholeWordTestCase(text: singleCharacter, filterCase: .caseSensitive, body: "Le \(letterAndMark) ok", expectedMatch: true),
            WholeWordTestCase(text: letterAndMark, filterCase: .caseInsensitive, body: "Le \(singleCharacter) ok", expectedMatch: true),
            WholeWordTestCase(text: letterAndMark, filterCase: .caseSensitive, body: "Le \(singleCharacter) ok", expectedMatch: true),
            WholeWordTestCase(text: "cafe", filterCase: .caseInsensitive, body: "Le \(letterAndMark) ok", expectedMatch: false)
        ]

        self.run(testCases)
    }

    func test_isMatching_targetAll_checksBodyAndSenderApart() {
        let crossesTheJoin = FilterMatcher.isMatching(text: "cash 555", target: .all, matching: .contains, filterCase: .caseInsensitive, body: "get cash", sender: "555123")
        XCTAssertFalse(crossesTheJoin)

        let regexWholeSender = FilterMatcher.isMatching(text: "^\\d+$", target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Hi", sender: "12345")
        XCTAssertTrue(regexWholeSender)

        let regexWholeBody = FilterMatcher.isMatching(text: "^Hi$", target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Hi", sender: "12345")
        XCTAssertTrue(regexWholeBody)

        let containsInBody = FilterMatcher.isMatching(text: "cash", target: .all, matching: .contains, filterCase: .caseInsensitive, body: "get cash", sender: "555123")
        XCTAssertTrue(containsInBody)

        let wholeWordInSender = FilterMatcher.isMatching(text: "bank", target: .all, matching: .exact, filterCase: .caseInsensitive, body: "Hi", sender: "BANK")
        XCTAssertTrue(wholeWordInSender)

        let noMatch = FilterMatcher.isMatching(text: "bank", target: .all, matching: .exact, filterCase: .caseInsensitive, body: "Hi", sender: "banking")
        XCTAssertFalse(noMatch)
    }

    func test_isMatching_targetAllRegex_matchesBodyAndSenderTogether() {
        let pattern = "(?i)tracking.*\\bUSPS$"

        let bothHalves = FilterMatcher.isMatching(text: pattern, target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Your tracking number is 9400", sender: "USPS")
        XCTAssertTrue(bothHalves)

        let otherSender = FilterMatcher.isMatching(text: pattern, target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Your tracking number is 9400", sender: "5551234")
        XCTAssertFalse(otherSender)

        let otherBody = FilterMatcher.isMatching(text: pattern, target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Your package is held", sender: "USPS")
        XCTAssertFalse(otherBody)

        let senderTargetOnly = FilterMatcher.isMatching(text: pattern, target: .sender, matching: .regex, filterCase: .caseInsensitive, body: "Your tracking number is 9400", sender: "USPS")
        XCTAssertFalse(senderTargetOnly)
    }


    //MARK: Private Variables and Helpers
    private func run(_ testCases: [WholeWordTestCase]) {
        for testCase in testCases {
            let actualMatch = FilterMatcher.isMatching(text: testCase.text,
                                                       target: .body,
                                                       matching: .exact,
                                                       filterCase: testCase.filterCase,
                                                       body: testCase.body,
                                                       sender: "")

            XCTAssertEqual(testCase.expectedMatch, actualMatch,
                           "text \"\(testCase.text)\", case \(testCase.filterCase), body \"\(testCase.body)\"")
        }
    }
}
