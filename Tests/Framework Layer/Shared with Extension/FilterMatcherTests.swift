//
//  FilterMatcherTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Testing
@testable import Simply_Filter_SMS

struct FilterMatcherTests {

    struct WholeWordTestCase: Identifiable, CustomTestStringConvertible {
        let text: String
        let filterCase: FilterCase
        let body: String
        let expectedMatch: Bool

        var id: String {
            return "\(self.text)|\(self.filterCase)|\(self.body)"
        }

        var testDescription: String {
            let expectation = self.expectedMatch ? "matches" : "doesn't match"
            return "\"\(self.text)\" (\(self.filterCase)) \(expectation) \"\(self.body)\""
        }
    }


    //MARK: Tests
    @Test(arguments: [
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Get free cash", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "free", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Get freedom", expectedMatch: false),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Carefree day", expectedMatch: false),
        WholeWordTestCase(text: "Free", filterCase: .caseSensitive, body: "Get free cash", expectedMatch: false)
    ])
    func `A whole word matches only on its own`(testCase: WholeWordTestCase) {
        #expect(self.isMatchingWholeWord(testCase) == testCase.expectedMatch)
    }

    @Test(arguments: [
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🎁 Get free cash", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseSensitive, body: "🎁 Get free cash", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🇮🇱 Get free cash", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "👨‍👩‍👧 Get free cash", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "שָׁלוֹם free cash", expectedMatch: true),
        WholeWordTestCase(text: "win", filterCase: .caseInsensitive, body: "İİ win", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🎁 Get freedom", expectedMatch: false),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "👨‍👩‍👧 freely, ok", expectedMatch: false)
    ])
    func `A whole word matches after emojis and combined letters`(testCase: WholeWordTestCase) {
        #expect(self.isMatchingWholeWord(testCase) == testCase.expectedMatch)
    }

    @Test(arguments: [
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "freedom is free", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Freebies! Claim your free gift", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "freedom, carefree, freely", expectedMatch: false),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "🎁 freedom 🎁 free", expectedMatch: true)
    ])
    func `A whole word matches when it appears later in the message`(testCase: WholeWordTestCase) {
        #expect(self.isMatchingWholeWord(testCase) == testCase.expectedMatch)
    }

    @Test(arguments: [
        WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Get 50% off", expectedMatch: true),
        WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Your code is 150", expectedMatch: false),
        WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Save 500 now", expectedMatch: false),
        WholeWordTestCase(text: "50", filterCase: .caseInsensitive, body: "Code 150, now 50 off", expectedMatch: true),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "free2win", expectedMatch: false),
        WholeWordTestCase(text: "free", filterCase: .caseInsensitive, body: "Get free 2day", expectedMatch: true)
    ])
    func `Digits count as part of a word`(testCase: WholeWordTestCase) {
        #expect(self.isMatchingWholeWord(testCase) == testCase.expectedMatch)
    }

    @Test(arguments: [
        WholeWordTestCase(text: Self.singleCharacter, filterCase: .caseInsensitive, body: "Le \(Self.letterAndMark) ok", expectedMatch: true),
        WholeWordTestCase(text: Self.singleCharacter, filterCase: .caseSensitive, body: "Le \(Self.letterAndMark) ok", expectedMatch: true),
        WholeWordTestCase(text: Self.letterAndMark, filterCase: .caseInsensitive, body: "Le \(Self.singleCharacter) ok", expectedMatch: true),
        WholeWordTestCase(text: Self.letterAndMark, filterCase: .caseSensitive, body: "Le \(Self.singleCharacter) ok", expectedMatch: true),
        WholeWordTestCase(text: "cafe", filterCase: .caseInsensitive, body: "Le \(Self.letterAndMark) ok", expectedMatch: false)
    ])
    func `An accented word matches however its accent is stored`(testCase: WholeWordTestCase) {
        #expect(self.isMatchingWholeWord(testCase) == testCase.expectedMatch)
    }

    @Test
    func `A text must match inside the message or the sender, not across both`() {
        let crossesTheJoin = FilterMatcher.isMatching(text: "cash 555", target: .all, matching: .contains, filterCase: .caseInsensitive, body: "get cash", sender: "555123")
        #expect(!crossesTheJoin)

        let regexWholeSender = FilterMatcher.isMatching(text: "^\\d+$", target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Hi", sender: "12345")
        #expect(regexWholeSender)

        let regexWholeBody = FilterMatcher.isMatching(text: "^Hi$", target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Hi", sender: "12345")
        #expect(regexWholeBody)

        let containsInBody = FilterMatcher.isMatching(text: "cash", target: .all, matching: .contains, filterCase: .caseInsensitive, body: "get cash", sender: "555123")
        #expect(containsInBody)

        let wholeWordInSender = FilterMatcher.isMatching(text: "bank", target: .all, matching: .exact, filterCase: .caseInsensitive, body: "Hi", sender: "BANK")
        #expect(wholeWordInSender)

        let noMatch = FilterMatcher.isMatching(text: "bank", target: .all, matching: .exact, filterCase: .caseInsensitive, body: "Hi", sender: "banking")
        #expect(!noMatch)
    }

    @Test
    func `A regex can match the message and sender together`() {
        let pattern = "(?i)tracking.*\\bUSPS$"

        let bothHalves = FilterMatcher.isMatching(text: pattern, target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Your tracking number is 9400", sender: "USPS")
        #expect(bothHalves)

        let otherSender = FilterMatcher.isMatching(text: pattern, target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Your tracking number is 9400", sender: "5551234")
        #expect(!otherSender)

        let otherBody = FilterMatcher.isMatching(text: pattern, target: .all, matching: .regex, filterCase: .caseInsensitive, body: "Your package is held", sender: "USPS")
        #expect(!otherBody)

        let senderTargetOnly = FilterMatcher.isMatching(text: pattern, target: .sender, matching: .regex, filterCase: .caseInsensitive, body: "Your tracking number is 9400", sender: "USPS")
        #expect(!senderTargetOnly)
    }


    //MARK: Private Variables and Helpers
    private static let singleCharacter = "caf\u{E9}"
    private static let letterAndMark = "cafe\u{301}"

    private func isMatchingWholeWord(_ testCase: WholeWordTestCase) -> Bool {
        return FilterMatcher.isMatching(text: testCase.text,
                                        target: .body,
                                        matching: .exact,
                                        filterCase: testCase.filterCase,
                                        body: testCase.body,
                                        sender: "")
    }
}
