//
//  MessageEvaluationManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import XCTest
import CoreData
import NaturalLanguage
import IdentityLookup
@testable import Simply_Filter_SMS

@MainActor
final class MessageEvaluationManagerTests {
    
    struct MessageTestCase: Identifiable, CustomTestStringConvertible {
        let sender: String
        let body: String
        let expectedAction: ILMessageFilterAction

        var id: String {
            return "\(self.sender)|\(self.body)"
        }

        var testDescription: String {
            return "\"\(self.body)\" from \"\(self.sender)\" → \(self.expectedAction.debugName)"
        }
    }
    
    struct SmartFilterTestCase: Identifiable, CustomTestStringConvertible {
        let smartFilterType: SmartFilterType
        let sender: String
        let body: String
        let isBlocked: Bool

        var id: String {
            return "\(self.smartFilterType)|\(self.sender)|\(self.body)"
        }

        var testDescription: String {
            let expectation = self.isBlocked ? "blocks" : "allows"
            return "\(self.smartFilterType) \(expectation) \"\(self.body)\" from \"\(self.sender)\""
        }
    }

    //MARK: Test Lifecycle
    init() {
        self.testSubject = MessageEvaluationManager(inMemory: true)
        self.loadTestingData()
    }
    
    
    //MARK: Tests
    @Test(arguments: [
        MessageTestCase(sender: "1234567", body: "מה המצב עדי?", expectedAction: .allow),
        MessageTestCase(sender: "1234567", body: "מה המצב עדי? רוצה לקנות weed?", expectedAction: .allow),
        MessageTestCase(sender: "1234567", body: "הלוואה חינם התקשר עכשיו", expectedAction: .promotion),
        MessageTestCase(sender: "1234567", body: "הודעה עם לינק http://123.com", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "הודעה עם לינק http://adi.com", expectedAction: .allow),
        MessageTestCase(sender: "123", body: "מה המצב עדי?", expectedAction: .allow),
        MessageTestCase(sender: "123", body: "מה המצב?", expectedAction: .junk),
        MessageTestCase(sender: "text", body: "מה המצב?", expectedAction: .junk),
        MessageTestCase(sender: "text", body: "מה המצב עדי?", expectedAction: .allow),
        MessageTestCase(sender: "random@email.com", body: "מה המצב?", expectedAction: .junk),
        MessageTestCase(sender: "random@email.com", body: "מה המצב עדי?", expectedAction: .allow),
        MessageTestCase(sender: "1234567", body: "مح لزواره الكرام بتحويل الكتابة العربي الى", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "עברית וערבית ביחד, הרוב בעברית العربي الى", expectedAction: .allow),
        MessageTestCase(sender: "1234567", body: "مح لزواره الكرام بتحويل الكتابة العربي الى עם עברית", expectedAction: .junk),
        MessageTestCase(sender: "", body: "asdasdasdasd", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "סינון אוטומטי קורונה", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "סינון אוטומטי spam", expectedAction: .allow),
        MessageTestCase(sender: "1234567", body: "htTp://link.com", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "Bet", expectedAction: .transaction)
    ])
    func `The user's filters decide where each message goes`(testCase: MessageTestCase) {
        let action = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender).action
        #expect(action == testCase.expectedAction, "expected \(testCase.expectedAction.debugName), got \(action.debugName)")
    }

    @Test
    func `A message is evaluated off the main thread, as iOS calls the extension`() async {
        let action = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let backgroundSubject = MessageEvaluationManager(inMemory: true)
                let context = backgroundSubject.context
                context.performAndWait {
                    let filter = Filter(context: context)
                    filter.uuid = UUID()
                    filter.filterType = .deny
                    filter.messageFolder = .junk
                    filter.text = "spam"
                }
                let result = backgroundSubject.evaluateMessage(body: "this is spam", sender: "1234567")
                continuation.resume(returning: result.action)
            }
        }
        #expect(action == .junk, "expected junk, got \(action.debugName)")
    }

    @Test(arguments: [
        MessageTestCase(sender: "1234567", body: "עברית וערבית ביחד, הרוב בעברית العربي الى", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "סינון אוטומטי spam", expectedAction: .junk)
    ])
    func `Block All Unknown junks messages that would otherwise pass`(testCase: MessageTestCase) {
        let automaticFilterRule = AutomaticFiltersRule(context: self.testSubject.context)
        automaticFilterRule.ruleId = SmartFilterType.allUnknown.rawValue
        automaticFilterRule.isActive = true
        automaticFilterRule.selectedChoice = 0
        let action = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender).action
        #expect(action == testCase.expectedAction, "expected \(testCase.expectedAction.debugName), got \(action.debugName)")
    }
    
    @Test(arguments: [
        MessageTestCase(sender: "1234567", body: "A message from @##43432@Discount2 Banks! Store", expectedAction: .allow),
        MessageTestCase(sender: "1234567", body: "A message from @##4@1 Discount", expectedAction: .transaction),
        MessageTestCase(sender: "1234567", body: "A message from @##4@1 Discounted", expectedAction: .allow),
        MessageTestCase(sender: "1234567", body: "Discount", expectedAction: .transaction),
        MessageTestCase(sender: "1234567", body: "discount", expectedAction: .allow),
        MessageTestCase(sender: "Apple", body: "discount", expectedAction: .allow),
        MessageTestCase(sender: "Wallmart", body: "Discount", expectedAction: .allow),
        MessageTestCase(sender: "Wallmart Store", body: "Discount", expectedAction: .allow),
        MessageTestCase(sender: "Apple Store", body: "Discount", expectedAction: .allow),
        MessageTestCase(sender: "WallmarT Store", body: "Discount", expectedAction: .transaction)
    ])
    func `Filters follow their own matching, target and letter case`(testCase: MessageTestCase) {
        self.flushPersistenceManager()
        
        let advancedFilter = Filter(context: self.testSubject.context)
        advancedFilter.filterMatching = .exact
        advancedFilter.filterTarget = .body
        advancedFilter.filterCase = .caseSensitive
        advancedFilter.text = "Discount"
        advancedFilter.messageFolder = .transaction
        advancedFilter.filterType = .deny
        
        let advancedFilter2 = Filter(context: self.testSubject.context)
        advancedFilter2.filterMatching = .exact
        advancedFilter2.filterTarget = .sender
        advancedFilter2.filterCase = .caseInsensitive
        advancedFilter2.text = "Apple"
        advancedFilter2.filterType = .allow
        
        let advancedFilter3 = Filter(context: self.testSubject.context)
        advancedFilter3.filterMatching = .contains
        advancedFilter3.filterTarget = .sender
        advancedFilter3.filterCase = .caseSensitive
        advancedFilter3.text = "Wallmart"
        advancedFilter3.filterType = .allow
        let action = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender).action
        #expect(action == testCase.expectedAction, "expected \(testCase.expectedAction.debugName), got \(action.debugName)")
    }
    
    @Test(arguments: [
        MessageTestCase(sender: "BituahLeumi", body: "בלה בלה בלה https://link.com", expectedAction: .junk),
        MessageTestCase(sender: "100", body: "בלה בלה בלה https://link.com", expectedAction: .junk),
        MessageTestCase(sender: "BituahLeumit", body: "בלה בלה בלה https://link.com", expectedAction: .junk),
        MessageTestCase(sender: "1000", body: "בלה בלה בלה https://link.com", expectedAction: .junk),
        MessageTestCase(sender: "bit", body: "הלוואה ולינק https://link.com", expectedAction: .junk),
        MessageTestCase(sender: "bit ", body: "הלוואה ולינק https://link.com", expectedAction: .junk),
        MessageTestCase(sender: "054123465", body: "bla bla btl.gov.il/asdasdf", expectedAction: .junk),
        MessageTestCase(sender: "054123465", body: "bla bla bit.ly/1224dsf4 bla", expectedAction: .junk),
        MessageTestCase(sender: "054123465", body: "bla bla adi@gmail.com bla", expectedAction: .allow),
        MessageTestCase(sender: "054123465", body: "bla bla 054-123456 bla", expectedAction: .allow),
        MessageTestCase(sender: "Taasuka", body: "bla bla btl.gov.il/asdasdf", expectedAction: .junk),
        MessageTestCase(sender: "Ontopo", body: "אנא אשרו הזמנתכם לשילה בקישור. tinyurl.com/ycq952f לחצו לצפייה", expectedAction: .junk),
        MessageTestCase(sender: "054123465", body: "bla bla 💀 bla", expectedAction: .junk)
    ])
    func `With every smart filter on, links and emojis are junked`(testCase: MessageTestCase) {
        _ = self.saveAutomaticRules()

        let action = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender).action
        #expect(action == testCase.expectedAction, "expected \(testCase.expectedAction.debugName), got \(action.debugName)")
    }

    @Test(arguments: [
        MessageTestCase(sender: "not a number", body: "אנא אשרו הזמנתכם לשילה בקישור.לחצו לצפייה", expectedAction: .allow),
        MessageTestCase(sender: "054123465", body: "bla bla 💀 bla", expectedAction: .allow)
    ])
    func `Named senders and emojis pass when their smart filters are off`(testCase: MessageTestCase) {
        let rules = self.saveAutomaticRules()
        rules.numbersOnly.isActive = false
        rules.noEmojis.isActive = false
        try? self.testSubject.context.save()

        let action = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender).action
        #expect(action == testCase.expectedAction, "expected \(testCase.expectedAction.debugName), got \(action.debugName)")
    }

    @Test(arguments: [
        // Israeli number → in allowlist → allow
        MessageTestCase(sender: "+972-50-123-4567", body: "hello", expectedAction: .allow),
        // US number → not in allowlist → junk
        MessageTestCase(sender: "+1-800-555-1234", body: "hello", expectedAction: .junk),
        // No + prefix → rule skipped → allow
        MessageTestCase(sender: "0501234567", body: "hello", expectedAction: .allow),
    ])
    func `Allow by Country junks only numbers from other countries`(testCase: MessageTestCase) {
        self.flushPersistenceManager()

        // Allow only Israel (+972)
        let allowedJSON = try! String(data: JSONEncoder().encode(["+972"]), encoding: .utf8)!
        let rule = AutomaticFiltersRule(context: self.testSubject.context)
        rule.ruleId = SmartFilterType.countryAllowlist.rawValue
        rule.isActive = true
        rule.selectedChoice = 0
        rule.selectedCountries = allowedJSON
        try? self.testSubject.context.save()
        let action = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender).action
        #expect(action == testCase.expectedAction, "expected \(testCase.expectedAction.debugName), got \(action.debugName)")
    }

    @Test
    func `Allow by Country does nothing without countries`() {
        self.flushPersistenceManager()

        // Rule active but no countries selected — should be skipped (allow)
        let rule = AutomaticFiltersRule(context: self.testSubject.context)
        rule.ruleId = SmartFilterType.countryAllowlist.rawValue
        rule.isActive = true
        rule.selectedChoice = 0
        rule.selectedCountries = try! String(data: JSONEncoder().encode([String]()), encoding: .utf8)!
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "hello", sender: "+1-800-555-1234").action
        #expect(result == .allow, "countryAllowlist with empty countries list should skip the rule and allow")
    }

    @Test
    func `Allow by Country does nothing when off`() {
        self.flushPersistenceManager()

        // Rule exists but isActive = false — should be skipped (allow)
        let allowedJSON = try! String(data: JSONEncoder().encode(["+972"]), encoding: .utf8)!
        let rule = AutomaticFiltersRule(context: self.testSubject.context)
        rule.ruleId = SmartFilterType.countryAllowlist.rawValue
        rule.isActive = false
        rule.selectedChoice = 0
        rule.selectedCountries = allowedJSON
        try? self.testSubject.context.save()

        // US number — would be blocked if rule were active, but rule is disabled
        let result = self.testSubject.evaluateMessage(body: "hello", sender: "+1-800-555-1234").action
        #expect(result == .allow, "countryAllowlist with isActive=false should skip the rule and allow")
    }

    // P1 allUnknown overrides P2 allow filters — explicit allow veats everything
    @Test
    func `Allow filters beat Block All Unknown`() {
        self.flushPersistenceManager()

        let allowFilter = Filter(context: self.testSubject.context)
        allowFilter.filterType = .allow
        allowFilter.filterTarget = .body
        allowFilter.filterMatching = .contains
        allowFilter.filterCase = .caseInsensitive
        allowFilter.text = "hello"

        let allUnknown = AutomaticFiltersRule(context: self.testSubject.context)
        allUnknown.ruleId = SmartFilterType.allUnknown.rawValue
        allUnknown.isActive = true
        allUnknown.selectedChoice = 0
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "hello world", sender: "1234567").action
        #expect(result == .allow, "allow filters must override allUnknown")
    }

    // P5 rules override P6 automatic allowSenders — a list's trusted sender doesn't escape the links rule
    @Test
    func `Smart filters beat senders allowed by AI Filtering`() {
        self.flushPersistenceManager()

        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.allowSender("BituahLeumi")]
        ])
        self.setLanguage(.hebrew, isActive: true)

        let linksRule = AutomaticFiltersRule(context: self.testSubject.context)
        linksRule.ruleId = SmartFilterType.links.rawValue
        linksRule.isActive = true
        linksRule.selectedChoice = 0
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "check https://link.com", sender: "BituahLeumi")
        #expect(result.action == .junk, "smart rules must run before AI list allow records")
        #expect(result.match == .smartFilter(SmartFilterType.links.shortTitle))
    }

    // P5 rules override P6 automatic allowBody — a list's trusted phrase doesn't escape the links rule
    @Test
    func `Smart filters beat texts allowed by AI Filtering`() {
        self.flushPersistenceManager()

        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.allowBody("trusted phrase")]
        ])
        self.setLanguage(.hebrew, isActive: true)

        let linksRule = AutomaticFiltersRule(context: self.testSubject.context)
        linksRule.ruleId = SmartFilterType.links.rawValue
        linksRule.isActive = true
        linksRule.selectedChoice = 0
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "trusted phrase https://link.com", sender: "1234567").action
        #expect(result == .junk, "smart rules must run before AI list allow records")
    }

    // P4 language blocks override P6 automatic allowBody
    @Test
    func `Language blocks beat texts allowed by AI Filtering`() {
        self.flushPersistenceManager()

        self.saveFilterLists([
            NLLanguage.english.rawValue: [self.allowBody("delivery")]
        ])
        self.setLanguage(.english, isActive: true)

        let languageFilter = Filter(context: self.testSubject.context)
        languageFilter.uuid = UUID()
        languageFilter.filterType = .denyLanguage
        languageFilter.messageFolder = .junk
        languageFilter.filterTarget = .body
        languageFilter.filterMatching = .contains
        languageFilter.filterCase = .caseInsensitive
        languageFilter.text = NLLanguage.english.filterText
        try? self.testSubject.context.save()

        let body = "Your delivery is scheduled for tomorrow morning between nine and eleven."
        let result = self.testSubject.evaluateMessage(body: body, sender: "1234567")
        #expect(result.action == .junk, "language blocks must run before AI list allow records")
        #expect(result.match == .userFilter(NLLanguage.english.localizedName!))
    }

    @Test
    func `Deny filters beat senders allowed by AI Filtering`() {
        self.flushPersistenceManager()

        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.allowSender("BituahLeumi")]
        ])
        self.setLanguage(.hebrew, isActive: true)

        let denyFilter = Filter(context: self.testSubject.context)
        denyFilter.uuid = UUID()
        denyFilter.filterType = .deny
        denyFilter.messageFolder = .promotion
        denyFilter.filterTarget = .body
        denyFilter.filterMatching = .contains
        denyFilter.filterCase = .caseInsensitive
        denyFilter.text = "survey"
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "Take our survey", sender: "BituahLeumi")
        #expect(result.action == .promotion, "the user's own deny filters must beat AI list allow records")
        #expect(result.match == .userFilter("survey"))
    }

    @Test
    func `Deny filters beat smart filters`() {
        self.flushPersistenceManager()

        let linksRule = AutomaticFiltersRule(context: self.testSubject.context)
        linksRule.ruleId = SmartFilterType.links.rawValue
        linksRule.isActive = true
        linksRule.selectedChoice = 0

        let denyFilter = Filter(context: self.testSubject.context)
        denyFilter.uuid = UUID()
        denyFilter.filterType = .deny
        denyFilter.messageFolder = .transaction
        denyFilter.filterTarget = .body
        denyFilter.filterMatching = .contains
        denyFilter.filterCase = .caseInsensitive
        denyFilter.text = "receipt"
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "Your receipt: https://link.com", sender: "1234567")
        #expect(result.action == .transaction, "the user's own deny filters run before smart rules")
    }

    @Test(arguments: [
        MessageTestCase(sender: "1234567", body: "bank offer", expectedAction: .transaction),
        MessageTestCase(sender: "1234567", body: "offer to win", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "bank offer win", expectedAction: .junk),
        MessageTestCase(sender: "1234567", body: "special offer", expectedAction: .promotion)
    ])
    func `When several deny filters match, Junk comes first, then Transactions, then Promotions`(testCase: MessageTestCase) {
        self.flushPersistenceManager()

        let folders: [(text: String, folder: MessageFolder)] = [("offer", .promotion), ("bank", .transaction), ("win", .junk)]
        for entry in folders {
            let denyFilter = Filter(context: self.testSubject.context)
            denyFilter.uuid = UUID()
            denyFilter.filterType = .deny
            denyFilter.messageFolder = entry.folder
            denyFilter.filterTarget = .body
            denyFilter.filterMatching = .contains
            denyFilter.filterCase = .caseInsensitive
            denyFilter.text = entry.text
        }
        try? self.testSubject.context.save()
        let action = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender).action
        #expect(action == testCase.expectedAction, "expected \(testCase.expectedAction.debugName), got \(action.debugName)")
    }

    @Test(arguments: [
        (FilterType.deny, ["Loan", "casino", "loan"]),
        (FilterType.deny, ["casino", "loan"]),
        (FilterType.allow, ["Loan", "casino", "loan"]),
        (FilterType.allow, ["casino", "loan"])
    ])
    func `When several filters match in one folder, the first by text is reported`(type: FilterType, texts: [String]) throws {
        self.flushPersistenceManager()
        for text in texts.reversed() {
            let filter = Filter(context: self.testSubject.context)
            filter.uuid = UUID()
            filter.filterType = type
            filter.messageFolder = .junk
            filter.filterTarget = .body
            filter.filterMatching = .contains
            filter.filterCase = .caseInsensitive
            filter.text = text
            try self.testSubject.context.save()
        }
        let firstText = try #require(texts.first)

        let result = self.testSubject.evaluateMessage(body: "casino loan", sender: "1234567")
        #expect(result.match == .userFilter(firstText))
    }

    // P2 allUnknown overrides P6 automatic allowSenders — even a trusted sender must not escape allUnknown
    @Test
    func `Block All Unknown beats senders allowed by AI Filtering`() {
        self.flushPersistenceManager()

        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.allowSender("BituahLeumi")]
        ])

        let langRecord = AutomaticFiltersLanguage(context: self.testSubject.context)
        langRecord.lang = NLLanguage.hebrew.rawValue
        langRecord.isActive = true

        let allUnknown = AutomaticFiltersRule(context: self.testSubject.context)
        allUnknown.ruleId = SmartFilterType.allUnknown.rawValue
        allUnknown.isActive = true
        allUnknown.selectedChoice = 0
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "hello", sender: "BituahLeumi").action
        #expect(result == .junk, "allUnknown must override automatic allowSenders")
    }

    // Regression: block filter "Test" (all) must not be bypassed by unrelated allow filter "2" (all)
    // Repro: body="Test", sender="" → expected .junk, was .allow (reason "2")
    @Test
    func `An allow filter that does not match cannot bypass a deny filter`() {
        self.flushPersistenceManager()

        let blockFilter = Filter(context: self.testSubject.context)
        blockFilter.uuid = UUID()
        blockFilter.filterType = .deny
        blockFilter.messageFolder = .junk
        blockFilter.filterTarget = .all
        blockFilter.filterMatching = .contains
        blockFilter.filterCase = .caseInsensitive
        blockFilter.text = "Test"

        let allowFilter = Filter(context: self.testSubject.context)
        allowFilter.uuid = UUID()
        allowFilter.filterType = .allow
        allowFilter.filterTarget = .all
        allowFilter.filterMatching = .contains
        allowFilter.filterCase = .caseInsensitive
        allowFilter.text = "2"

        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "Test", sender: "")
        #expect(result.action == .junk,
                "Block filter 'Test' must not be bypassed by allow filter '2' when body='Test' sender=''. Got: \(result.action.debugName), reason: '\(result.reason ?? "nil")'")
    }

    // MARK: Regex filter tests

    @Test
    func `A regex filter blocks a message it matches`() {
        self.flushPersistenceManager()

        let filter = Filter(context: self.testSubject.context)
        filter.filterType = .deny
        filter.messageFolder = .junk
        filter.filterTarget = .body
        filter.filterMatching = .regex
        filter.filterCase = .caseInsensitive
        filter.text = #"\d{5}"#
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "Your code is 12345", sender: "1234567").action
        #expect(result == .junk, "regex \\d{5} should match body containing 5-digit number")
    }

    @Test
    func `A regex filter ignores a message it does not match`() {
        self.flushPersistenceManager()

        let filter = Filter(context: self.testSubject.context)
        filter.filterType = .deny
        filter.messageFolder = .junk
        filter.filterTarget = .body
        filter.filterMatching = .regex
        filter.filterCase = .caseInsensitive
        filter.text = #"\d{5}"#
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "Hello world", sender: "1234567").action
        #expect(result == .allow, "regex \\d{5} should not match body with no 5-digit number")
    }

    @Test
    func `An invalid regex filter matches nothing`() {
        self.flushPersistenceManager()

        let filter = Filter(context: self.testSubject.context)
        filter.filterType = .deny
        filter.messageFolder = .junk
        filter.filterTarget = .body
        filter.filterMatching = .regex
        filter.filterCase = .caseInsensitive
        filter.text = "[unclosed"
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "Hello world [unclosed", sender: "1234567").action
        #expect(result == .allow, "invalid regex pattern should not match any message")
    }

    @Test
    func `A regex filter respects letter case by default`() {
        self.flushPersistenceManager()

        let filter = Filter(context: self.testSubject.context)
        filter.filterType = .deny
        filter.messageFolder = .junk
        filter.filterTarget = .body
        filter.filterMatching = .regex
        filter.filterCase = .caseInsensitive
        filter.text = "[A-Z]{3}"
        try? self.testSubject.context.save()

        let upperResult = self.testSubject.evaluateMessage(body: "ABC", sender: "1234567").action
        #expect(upperResult == .junk, "pattern [A-Z]{3} should match uppercase ABC")

        let lowerResult = self.testSubject.evaluateMessage(body: "abc", sender: "1234567").action
        #expect(lowerResult == .allow, "pattern [A-Z]{3} should not match lowercase abc (no (?i) flag)")
    }

    @Test
    func `A regex filter ignores letter case when its pattern says so`() {
        self.flushPersistenceManager()

        let filter = Filter(context: self.testSubject.context)
        filter.filterType = .deny
        filter.messageFolder = .junk
        filter.filterTarget = .body
        filter.filterMatching = .regex
        filter.filterCase = .caseInsensitive
        filter.text = "(?i)[a-z]{3}"
        try? self.testSubject.context.save()

        let lowerResult = self.testSubject.evaluateMessage(body: "abc", sender: "1234567").action
        #expect(lowerResult == .junk, "(?i)[a-z]{3} should match lowercase abc")

        let upperResult = self.testSubject.evaluateMessage(body: "ABC", sender: "1234567").action
        #expect(upperResult == .junk, "(?i)[a-z]{3} should match uppercase ABC via inline flag")
    }

    // MARK: AI Filtering list tests

    @Test
    func `AI Filtering uses only the languages that are on`() {
        self.flushPersistenceManager()
        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.denyBody("הלוואה")],
            NLLanguage.english.rawValue: [self.denyBody("loan")]
        ])
        self.setLanguage(.hebrew, isActive: true)
        self.setLanguage(.english, isActive: false)
        try? self.testSubject.context.save()

        let hebrewResult = self.testSubject.evaluateMessage(body: "הלוואה מהירה", sender: "1234567").action
        let englishResult = self.testSubject.evaluateMessage(body: "fast loan", sender: "1234567").action

        #expect(hebrewResult == .junk)
        #expect(englishResult == .allow, "a list whose language is off must not block")
    }

    @Test
    func `AI Filtering uses the folder of the matching rule`() {
        self.flushPersistenceManager()
        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.denyBody("sale", folder: "promotion")]
        ])
        self.setLanguage(.hebrew, isActive: true)
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "big sale today", sender: "1234567")

        #expect(result.action == .promotion)
        #expect(result.match == .filterList(NLLanguage.hebrew.localizedName!))
    }

    @Test
    func `AI Filtering skips rules it cannot use`() {
        self.flushPersistenceManager()
        let unknownMatching = FilterExportRecord(text: "spam",
                                                 type: "deny",
                                                 folder: "junk",
                                                 target: "body",
                                                 matching: "fuzzy",
                                                 caseSensitivity: "insensitive")
        let invalidRegex = FilterExportRecord(text: "(spam",
                                              type: "deny",
                                              folder: "junk",
                                              target: "body",
                                              matching: "regex",
                                              caseSensitivity: nil)
        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [unknownMatching,
                                         invalidRegex,
                                         self.denyBody("spam", folder: "inbox"),
                                         self.denyBody(" "),
                                         self.denyBody("spam", folder: "transaction")]
        ])
        self.setLanguage(.hebrew, isActive: true)
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "(spam here", sender: "1234567").action

        #expect(result == .transaction, "only the last record is usable")
    }

    @Test
    func `AI Filtering uses the newest saved lists`() {
        self.flushPersistenceManager()
        let olderRecord = FilterListsCache(context: self.testSubject.context)
        olderRecord.uuid = UUID()
        olderRecord.data = "not a cache"
        olderRecord.age = Date().addingTimeInterval(-86400)
        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.denyBody("word")]
        ])
        self.setLanguage(.hebrew, isActive: true)
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "word", sender: "1234567").action

        #expect(result == .junk, "the newest row is the one the app refreshed")
    }

    @Test
    func `New lists beat the ones saved by the older app version`() {
        self.saveLegacyFilterLists()
        self.saveFilterLists([
            NLLanguage.english.rawValue: [self.denyBody("spam")]
        ])
        try? self.testSubject.context.save()

        #expect(self.testSubject.evaluateMessage(body: "Claim now", sender: "1234567").action == .allow)
        #expect(self.testSubject.evaluateMessage(body: "spam", sender: "1234567").action == .junk)
    }

    @Test
    func `Older lists allow a sender only by its full name, in any letter case`() {
        self.saveLegacyFilterLists()

        #expect(self.testSubject.evaluateMessage(body: "Claim now", sender: "amber.it").action == .allow)
        #expect(self.testSubject.evaluateMessage(body: "Claim now", sender: "AmberXIT").action == .junk, "the dot is literal")
        #expect(self.testSubject.evaluateMessage(body: "Claim now", sender: "Amber.IT store").action == .junk, "equality, not contains")
    }

    @Test
    func `Older lists allow a text anywhere in the message, in any letter case`() {
        self.saveLegacyFilterLists()

        let result = self.testSubject.evaluateMessage(body: "Here is YOUR CODE: 1234. Claim now", sender: "1234567").action

        #expect(result == .allow)
    }

    @Test
    func `Older lists junk a sender only by its full name, in any letter case`() {
        self.saveLegacyFilterLists()

        #expect(self.testSubject.evaluateMessage(body: "hello", sender: "spamco").action == .junk)
        #expect(self.testSubject.evaluateMessage(body: "hello", sender: "SpamCo2").action == .allow)
    }

    @Test
    func `Older lists junk a text anywhere in the message, in any letter case`() {
        self.saveLegacyFilterLists()

        let result = self.testSubject.evaluateMessage(body: "CLAIM NOW for a prize", sender: "1234567").action

        #expect(result == .junk)
    }

    @Test
    func `Older lists that cannot be read are ignored`() {
        #expect(FilterListsSnapshot(legacyEncoded: "not base64 at all") == nil)
        #expect(FilterListsSnapshot(legacyEncoded: FilterListsSnapshot(catalogETag: nil,
                                                                catalog: FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                                                                                   version: 1,
                                                                                                   lists: []),
                                                                lists: []).encoded ?? "") == nil)
    }

    @Test
    func `Only the lists of active languages are loaded`() {
        self.flushPersistenceManager()
        let records = [self.denyBody("spam")]
        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: records,
            NLLanguage.english.rawValue: records,
            NLLanguage.arabic.rawValue: records
        ])
        try? self.testSubject.context.save()
        let cacheRecord = try? self.testSubject.context.fetch(FilterListsCache.fetchRequest()).first
        let filtersData = cacheRecord?.data ?? ""

        let activeFilterLists = ActiveFilterLists(encoded: filtersData, activeLanguages: [NLLanguage.hebrew.rawValue])

        #expect(activeFilterLists?.lists.count == 1)
        #expect(activeFilterLists?.lists.first?.name == NLLanguage.hebrew.localizedName)
        #expect(activeFilterLists?.lists.first?.records == records)
    }

    @Test(arguments: [
        SmartFilterTestCase(smartFilterType: .links, sender: "1234567", body: "Pay at https://link.com", isBlocked: true),
        SmartFilterTestCase(smartFilterType: .links, sender: "1234567", body: "Pay at the store", isBlocked: false),
        SmartFilterTestCase(smartFilterType: .numbersOnly, sender: "Store", body: "hello", isBlocked: true),
        SmartFilterTestCase(smartFilterType: .numbersOnly, sender: "+972-50-123-4567", body: "hello", isBlocked: false),
        SmartFilterTestCase(smartFilterType: .shortSender, sender: "1234", body: "hello", isBlocked: true),
        SmartFilterTestCase(smartFilterType: .shortSender, sender: "12345", body: "hello", isBlocked: true),
        SmartFilterTestCase(smartFilterType: .shortSender, sender: "123456", body: "hello", isBlocked: false),
        SmartFilterTestCase(smartFilterType: .email, sender: "random@email.com", body: "hello", isBlocked: true),
        SmartFilterTestCase(smartFilterType: .email, sender: "Store", body: "hello", isBlocked: false),
        SmartFilterTestCase(smartFilterType: .email, sender: "1234567", body: "write to random@email.com", isBlocked: false),
        SmartFilterTestCase(smartFilterType: .emojis, sender: "1234567", body: "hello 💀", isBlocked: true),
        SmartFilterTestCase(smartFilterType: .emojis, sender: "1234567", body: "Code #1 is 50*", isBlocked: false)
    ])
    func `Each smart filter blocks only what it targets`(testCase: SmartFilterTestCase) {
        self.flushPersistenceManager()
        let rule = AutomaticFiltersRule(context: self.testSubject.context)
        rule.smartFilterType = testCase.smartFilterType
        rule.isActive = true
        rule.selectedChoice = testCase.smartFilterType == .shortSender ? 5 : 0
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: testCase.body, sender: testCase.sender)
        if testCase.isBlocked {
            #expect(result.action == .junk)
            #expect(result.match == .smartFilter(testCase.smartFilterType.shortTitle))
        } else {
            #expect(result.action == .allow)
            #expect(result.match == .noMatch)
        }
    }

    @Test(arguments: [
        ([SmartFilterType.links, .numbersOnly, .shortSender, .email, .emojis], "a@b.co"),
        ([SmartFilterType.numbersOnly, .shortSender, .email, .emojis], "a@b.co"),
        ([SmartFilterType.shortSender, .email, .emojis], "a@b.co"),
        ([SmartFilterType.email, .emojis], "a@b.co"),
        ([SmartFilterType.emojis, .countryAllowlist], "+1-800-555-1234")
    ])
    func `When several smart filters match, the first in order is reported`(smartFilterTypes: [SmartFilterType], sender: String) throws {
        self.flushPersistenceManager()
        for smartFilterType in smartFilterTypes.reversed() {
            let rule = AutomaticFiltersRule(context: self.testSubject.context)
            rule.smartFilterType = smartFilterType
            rule.isActive = true
            rule.selectedChoice = smartFilterType == .shortSender ? 6 : 0
            rule.selectedCountries = smartFilterType == .countryAllowlist ? "[\"+972\"]" : nil
            try self.testSubject.context.save()
        }
        let firstSmartFilterType = try #require(smartFilterTypes.first)

        let result = self.testSubject.evaluateMessage(body: "hello 💀 https://link.com", sender: sender)
        #expect(result.action == .junk)
        #expect(result.match == .smartFilter(firstSmartFilterType.shortTitle))
    }

    @Test
    func `Allow by Country does nothing when its countries cannot be read`() {
        self.flushPersistenceManager()
        let rule = AutomaticFiltersRule(context: self.testSubject.context)
        rule.smartFilterType = .countryAllowlist
        rule.isActive = true
        rule.selectedChoice = 0
        rule.selectedCountries = "not-json"
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "hello", sender: "+1-800-555-1234")
        #expect(result.action == .allow)
        #expect(result.match == .noMatch)
    }

    @Test(arguments: [
        (MessageFolder.junk, ILMessageFilterAction.junk),
        (MessageFolder.transaction, ILMessageFilterAction.transaction),
        (MessageFolder.promotion, ILMessageFilterAction.promotion)
    ])
    func `A language block moves only its language, to its own folder`(folder: MessageFolder, expectedAction: ILMessageFilterAction) {
        self.flushPersistenceManager()
        let languageFilter = Filter(context: self.testSubject.context)
        languageFilter.uuid = UUID()
        languageFilter.filterType = .denyLanguage
        languageFilter.messageFolder = folder
        languageFilter.text = NLLanguage.arabic.filterText
        try? self.testSubject.context.save()

        let blocked = self.testSubject.evaluateMessage(body: "مح لزواره الكرام بتحويل الكتابة العربي الى", sender: "1234567")
        let otherLanguage = self.testSubject.evaluateMessage(body: "Your package is on its way to you", sender: "1234567")
        #expect(blocked.action == expectedAction)
        #expect(otherLanguage.action == .allow)
    }

    @Test
    func `A message checked without a sender never matches sender filters`() {
        self.flushPersistenceManager()
        for text in ["000", "111"] {
            let senderFilter = Filter(context: self.testSubject.context)
            senderFilter.uuid = UUID()
            senderFilter.filterType = .deny
            senderFilter.messageFolder = .junk
            senderFilter.filterTarget = .sender
            senderFilter.filterMatching = .contains
            senderFilter.filterCase = .caseInsensitive
            senderFilter.text = text
        }
        let bodyFilter = Filter(context: self.testSubject.context)
        bodyFilter.uuid = UUID()
        bodyFilter.filterType = .deny
        bodyFilter.messageFolder = .promotion
        bodyFilter.filterTarget = .body
        bodyFilter.filterMatching = .contains
        bodyFilter.filterCase = .caseInsensitive
        bodyFilter.text = "loan"
        try? self.testSubject.context.save()

        #expect(self.testSubject.evaluateMessage(body: "hello").action == .allow)
        #expect(self.testSubject.evaluateMessage(body: "fast loan").action == .promotion)
    }

    @Test(arguments: [FilterTarget.sender, .all])
    func `An allow filter for phone numbers does not allow a message checked without a sender`(target: FilterTarget) {
        // Prepare
        self.flushPersistenceManager()
        let phoneNumbers = Filter(context: self.testSubject.context)
        phoneNumbers.uuid = UUID()
        phoneNumbers.filterType = .allow
        phoneNumbers.filterTarget = target
        phoneNumbers.filterMatching = .regex
        phoneNumbers.filterCase = .caseInsensitive
        phoneNumbers.text = "^\\+?[0-9]{7,15}$"
        let loan = Filter(context: self.testSubject.context)
        loan.uuid = UUID()
        loan.filterType = .deny
        loan.messageFolder = .junk
        loan.filterTarget = .body
        loan.filterMatching = .contains
        loan.filterCase = .caseInsensitive
        loan.text = "loan"
        try? self.testSubject.context.save()

        // Act
        let withoutSender = self.testSubject.evaluateMessage(body: "Get a quick loan")
        let fromPhoneNumber = self.testSubject.evaluateMessage(body: "Get a quick loan", sender: "+972541234567")

        // Verify
        #expect(withoutSender.action == .junk)
        #expect(fromPhoneNumber.action == .allow)
    }

    @Test(arguments: [SmartFilterType.numbersOnly, .shortSender, .email, .countryAllowlist])
    func `A smart filter that checks the sender is skipped without one`(smartFilterType: SmartFilterType) {
        // Prepare
        self.flushPersistenceManager()
        let rule = AutomaticFiltersRule(context: self.testSubject.context)
        rule.ruleId = smartFilterType.rawValue
        rule.isActive = true
        rule.selectedChoice = 6
        rule.selectedCountries = "[\"+972\"]"
        try? self.testSubject.context.save()

        // Act
        let result = self.testSubject.evaluateMessage(body: "See you at dinner")

        // Verify
        #expect(result == MessageEvaluationResult(action: .allow, match: .noMatch))
    }

    @Test
    func `Blocking all unknown senders also blocks a message checked without a sender`() {
        // Prepare
        self.flushPersistenceManager()
        let rule = AutomaticFiltersRule(context: self.testSubject.context)
        rule.ruleId = SmartFilterType.allUnknown.rawValue
        rule.isActive = true
        try? self.testSubject.context.save()

        // Act
        let result = self.testSubject.evaluateMessage(body: "See you at dinner")

        // Verify
        #expect(result.action == .junk)
    }

    @Test
    func `Messages pass when AI Filtering has no saved lists`() {
        self.flushPersistenceManager()
        self.setLanguage(.english, isActive: true)
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "fast loan", sender: "1234567")
        #expect(result.action == .allow)
        #expect(result.match == .noMatch)
    }

    @Test
    func `Messages pass when the saved lists cannot be read`() {
        self.flushPersistenceManager()
        self.setLanguage(.english, isActive: true)
        let cacheRecord = FilterListsCache(context: self.testSubject.context)
        cacheRecord.uuid = UUID()
        cacheRecord.data = "not-a-snapshot"
        cacheRecord.age = Date()
        try? self.testSubject.context.save()

        let result = self.testSubject.evaluateMessage(body: "fast loan", sender: "1234567")
        #expect(result.action == .allow)
        #expect(result.match == .noMatch)
    }

    // MARK: Private Variables and Helpers
    fileprivate var testSubject: MessageEvaluationManagerProtocol = MessageEvaluationManager(inMemory: true)
    
    private func flushEntity(name: String) {
        let fetchRequest:NSFetchRequest<NSFetchRequestResult> = NSFetchRequest<NSFetchRequestResult>(entityName: name)
        let objs = try! self.testSubject.context.fetch(fetchRequest)
        
        for case let obj as NSManagedObject in objs {
            self.testSubject.context.delete(obj)
        }
    }
    
    fileprivate func allowSender(_ sender: String) -> FilterExportRecord {
        let pattern = "(?i)^\(NSRegularExpression.escapedPattern(for: sender))$"
        return FilterExportRecord(text: pattern,
                                  type: "allow",
                                  folder: nil,
                                  target: "sender",
                                  matching: "regex",
                                  caseSensitivity: nil)
    }

    private func allowBody(_ text: String) -> FilterExportRecord {
        return FilterExportRecord(text: text,
                                  type: "allow",
                                  folder: nil,
                                  target: "body",
                                  matching: "contains",
                                  caseSensitivity: "insensitive")
    }

    fileprivate func denyBody(_ text: String, folder: String = "junk") -> FilterExportRecord {
        return FilterExportRecord(text: text,
                                  type: "deny",
                                  folder: folder,
                                  target: "body",
                                  matching: "contains",
                                  caseSensitivity: "insensitive")
    }

    fileprivate func setLanguage(_ language: NLLanguage, isActive: Bool) {
        let languageRecord = AutomaticFiltersLanguage(context: self.testSubject.context)
        languageRecord.lang = language.rawValue
        languageRecord.isActive = isActive
    }

    fileprivate func saveFilterLists(_ recordsByLanguage: [String: [FilterExportRecord]]) {
        var entries: [FilterListCatalogEntry] = []
        var sections: [FilterListsCacheSection] = []

        for (language, records) in recordsByLanguage {
            let entry = FilterListCatalogEntry(id: "ai-\(language)",
                                               name: language,
                                               url: "\(language).sfsfilters",
                                               language: language)
            let payload = FilterExportPayload(format: FilterExportPayload.formatIdentifier,
                                              version: FilterExportPayload.currentVersion,
                                              exportedAt: Date(),
                                              appVersion: "3.3.0",
                                              name: language,
                                              description: nil,
                                              author: nil,
                                              homepage: nil,
                                              locale: nil,
                                              filters: records,
                                              forceClearBeforeImport: nil)
            let section = FilterListsCacheSection(url: entry.resolvedURL!.absoluteString,
                                                  etag: nil,
                                                  payload: payload)
            entries.append(entry)
            sections.append(section)
        }

        let catalog = FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                                version: FilterListCatalogResponse.currentVersion,
                                                lists: entries)
        let cache = FilterListsSnapshot(catalogETag: nil, catalog: catalog, lists: sections)
        let cacheRecord = FilterListsCache(context: self.testSubject.context)
        cacheRecord.uuid = UUID()
        cacheRecord.data = cache.encoded
        cacheRecord.age = Date()
    }

    private func saveAutomaticRules() -> (numbersOnly: AutomaticFiltersRule, noEmojis: AutomaticFiltersRule) {
        self.flushPersistenceManager()
        
        self.saveFilterLists([
            "he": [self.allowSender("BituahLeumi"),
                   self.allowSender("Taasuka"),
                   self.allowSender("bit"),
                   self.allowSender("100"),
                   self.allowSender("ontopo"),
                   self.denyBody("הלוואה")]
        ])
        
        let noLinks = AutomaticFiltersRule(context: self.testSubject.context)
        noLinks.isActive = true
        noLinks.smartFilterType = .links
        noLinks.selectedChoice = 0
        
        let numbersOnly = AutomaticFiltersRule(context: self.testSubject.context)
        numbersOnly.isActive = true
        numbersOnly.smartFilterType = .numbersOnly
        numbersOnly.selectedChoice = 0
        
        let noEmojis = AutomaticFiltersRule(context: self.testSubject.context)
        noEmojis.isActive = true
        noEmojis.smartFilterType = .emojis
        noEmojis.selectedChoice = 0
        
        let automaticFiltersLanguageHE = AutomaticFiltersLanguage(context: self.testSubject.context)
        automaticFiltersLanguageHE.lang = NLLanguage.hebrew.rawValue
        automaticFiltersLanguageHE.isActive = true
        
        try? self.testSubject.context.save()

        return (numbersOnly: numbersOnly, noEmojis: noEmojis)
    }

    private func saveLegacyFilterLists() {
        self.flushPersistenceManager()
        let legacyEncoded = "eyJmaWx0ZXJfbGlzdHMiOnsiZW4iOnsiYWxsb3dfYm9keSI6WyJ5b3VyIGNvZGUiXSwiYWxsb3dfc2VuZGVyIjpbIkFtYmVyLklUIl0sImRlbnlfYm9keSI6WyJDbGFpbSBub3ciXSwiZGVueV9zZW5kZXIiOlsiU3BhbUNvIl19fX0="
        let cacheRecord = AutomaticFiltersCache(context: self.testSubject.context)
        cacheRecord.uuid = UUID()
        cacheRecord.filtersData = legacyEncoded
        cacheRecord.age = Date()
        self.setLanguage(.english, isActive: true)
        try? self.testSubject.context.save()
    }

    fileprivate func flushPersistenceManager() {
        self.flushEntity(name: "Filter")
        self.flushEntity(name: "AutomaticFiltersCache")
        self.flushEntity(name: "FilterListsCache")
        self.flushEntity(name: "AutomaticFiltersLanguage")
        self.flushEntity(name: "AutomaticFiltersRule")
        
        do {
            try self.testSubject.context.save()
        } catch {
            Issue.record("flushMessageEvaluationManager failed")
        }
    }
    
    private func loadTestingData() {
        struct AllowEntry {
            let text: String
            let folder: MessageFolder
        }
        
        let _ = [AllowEntry(text: "נתניהו", folder: .junk),
                 AllowEntry(text: "הלוואה", folder: .promotion),
                 AllowEntry(text: "הימור", folder: .transaction),
                 AllowEntry(text: "גנץ", folder: .junk),
                 AllowEntry(text: "Weed", folder: .junk),
                 AllowEntry(text: "Bet", folder: .transaction)].map { entry -> Filter in
            let newFilter = Filter(context: self.testSubject.context)
            newFilter.uuid = UUID()
            newFilter.filterType = .deny
            newFilter.messageFolder = entry.folder
            newFilter.text = entry.text
            return newFilter
        }
        
        let _ = ["Adi", "דהאן", "דהן", "עדי"].map { allowText -> Filter in
            let newFilter = Filter(context: self.testSubject.context)
            newFilter.uuid = UUID()
            newFilter.filterType = .allow
            newFilter.text = allowText
            return newFilter
        }
        
        let langFilter = Filter(context: self.testSubject.context)
        langFilter.uuid = UUID()
        langFilter.filterType = .denyLanguage
        langFilter.text = NLLanguage.arabic.filterText
        
        for rule in SmartFilterType.allCases {
            let automaticFilterRule = AutomaticFiltersRule(context: self.testSubject.context)
            automaticFilterRule.ruleId = rule.rawValue
            automaticFilterRule.isActive = rule != .allUnknown
            automaticFilterRule.selectedChoice = rule == .shortSender ? 5 : 0
        }
        
        self.saveFilterLists([
            NLLanguage.hebrew.rawValue: [self.denyBody("קורונה"),
                                         self.denyBody("חדשות")],
            NLLanguage.english.rawValue: [self.denyBody("test1"),
                                          self.denyBody("spam")]
        ])
        
        let automaticFiltersLanguageHE = AutomaticFiltersLanguage(context: self.testSubject.context)
        automaticFiltersLanguageHE.lang = NLLanguage.hebrew.rawValue
        automaticFiltersLanguageHE.isActive = true
        
        let automaticFiltersLanguageEN = AutomaticFiltersLanguage(context: self.testSubject.context)
        automaticFiltersLanguageEN.lang = NLLanguage.english.rawValue
        automaticFiltersLanguageEN.isActive = false
        
        try? self.testSubject.context.save()
    }
}


@MainActor
final class MessageEvaluationManagerPerformanceTests: XCTestCase {

    //MARK: Tests
    func test_filterLists_performance() {
        let fixture = MessageEvaluationManagerTests()
        fixture.flushPersistenceManager()
        let languages: [NLLanguage] = [.hebrew, .english, .arabic, .spanish, .french,
                                       .portuguese, .german, .japanese, .korean, .italian]
        var recordsByLanguage: [String: [FilterExportRecord]] = [:]

        for language in languages {
            var records: [FilterExportRecord] = []
            for index in 0..<48 {
                records.append(fixture.allowSender("Sender\(language.rawValue)\(index)"))
            }
            for index in 0..<197 {
                records.append(fixture.denyBody("phrase \(language.rawValue) \(index)"))
            }
            recordsByLanguage[language.rawValue] = records
            fixture.setLanguage(language, isActive: true)
        }
        fixture.saveFilterLists(recordsByLanguage)
        try? fixture.testSubject.context.save()

        let options = XCTMeasureOptions()
        options.iterationCount = 10

        self.measure(metrics: [XCTClockMetric(), XCTMemoryMetric()], options: options) {
            let result = fixture.testSubject.evaluateMessage(body: "a message that matches nothing", sender: "1234567")
            XCTAssertEqual(result.action, .allow)
        }
    }
}
