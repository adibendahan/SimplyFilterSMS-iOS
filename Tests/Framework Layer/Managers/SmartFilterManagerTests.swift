//
//  SmartFilterManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import CoreData
@testable import Simply_Filter_SMS

@MainActor
final class SmartFilterManagerTests {

    var persistenceManager = mock_PersistenceManager()

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = mock_PersistenceManager()
        self.testSubject = SmartFilterManager(persistenceManager: self.persistenceManager)
    }


    //MARK: Tests
    @Test
    func `Each smart filter reports its own state`() {
        // Prepare
        self.persistenceManager.fetchAutomaticFiltersRuleRecordClosure = { rule in
            let automaticFiltersRuleRecord = AutomaticFiltersRule(context: self.persistenceManager.context)
            automaticFiltersRuleRecord.ruleId = rule.rawValue
            automaticFiltersRuleRecord.isActive = rule == .email
            return automaticFiltersRuleRecord
        }
        
        // Act
        let resultExpectedTrue = self.testSubject.isSmartFilterActive(for: .email)
        let resultExpectedFalse = self.testSubject.isSmartFilterActive(for: .links)
        
        // Verify
        #expect(resultExpectedTrue)
        #expect(!resultExpectedFalse)
        #expect(self.persistenceManager.fetchAutomaticFiltersRuleRecordCounter == 2)
    }
    
    @Test
    func `Turning a smart filter on and off is saved`() {
        // Prepare
        let rule = AutomaticFiltersRule(context: self.persistenceManager.context)
        rule.smartFilterType = .links
        var requestedRules: [SmartFilterType] = []
        self.persistenceManager.ensuredAutomaticFiltersRuleRecordClosure = { smartFilterType in
            requestedRules.append(smartFilterType)
            return rule
        }

        // Act
        self.testSubject.setSmartFilterActive(for: .links, value: true)
        let isActiveAfterTurningOn = rule.isActive
        self.testSubject.setSmartFilterActive(for: .links, value: false)

        // Verify
        #expect(isActiveAfterTurningOn)
        #expect(!rule.isActive)
        #expect(requestedRules == [.links, .links])
        #expect(self.persistenceManager.commitContextCounter == 2)
    }

    @Test(arguments: [(0, 6), (2, 6), (3, 3), (6, 6), (7, 6)])
    func `Turning on Block Short Senders saves a valid length`(savedChoice: Int64, expectedChoice: Int64) {
        // Prepare
        let rule = AutomaticFiltersRule(context: self.persistenceManager.context)
        rule.smartFilterType = .shortSender
        rule.selectedChoice = savedChoice
        self.persistenceManager.ensuredAutomaticFiltersRuleRecordClosure = { _ in rule }

        // Act
        self.testSubject.setSmartFilterActive(for: .shortSender, value: true)

        // Verify
        #expect(rule.isActive)
        #expect(rule.selectedChoice == expectedChoice)
    }

    @Test
    func `Turning off a smart filter saved twice stops its filtering`() throws {
        // Prepare
        let persistenceManager = PersistenceManager(inMemory: true)
        let testSubject = SmartFilterManager(persistenceManager: persistenceManager)
        let evaluator = MessageEvaluationManager(persistenceManager: persistenceManager)
        for _ in 0..<2 {
            let rule = AutomaticFiltersRule(context: persistenceManager.context)
            rule.smartFilterType = .links
            rule.isActive = true
            try persistenceManager.context.save()
        }
        let body = "Pay at https://link.com"
        let actionWhenOn = evaluator.evaluateMessage(body: body, sender: "1234567").action

        // Act
        testSubject.setSmartFilterActive(for: .links, value: false)

        // Verify
        #expect(actionWhenOn == .junk)
        #expect(!testSubject.isSmartFilterActive(for: .links))
        #expect(evaluator.evaluateMessage(body: body, sender: "1234567").action == .allow)
    }

    @Test
    func `Selected countries are passed on to be saved`() {
        // Prepare
        var savedCountries: [String] = []
        var savedRule: SmartFilterType?
        self.persistenceManager.setSelectedCountriesClosure = { countries, rule in
            savedCountries = countries
            savedRule = rule
        }

        // Act
        self.testSubject.setSelectedCountries(["+972", "+44"], for: .countryAllowlist)

        // Verify
        #expect(savedCountries == ["+972", "+44"])
        #expect(savedRule == .countryAllowlist)
    }
    
    @Test
    func `Each smart filter reports its own choice`() {
        // Prepare
        self.persistenceManager.fetchAutomaticFiltersRuleRecordClosure = { rule in
            let automaticFiltersRuleRecord = AutomaticFiltersRule(context: self.persistenceManager.context)
            automaticFiltersRuleRecord.ruleId = rule.rawValue
            automaticFiltersRuleRecord.isActive = rule == .numbersOnly
            automaticFiltersRuleRecord.selectedChoice = rule == .numbersOnly ? 5 : 0
            return automaticFiltersRuleRecord
        }
        
        // Act
        let resultExpectedFive = self.testSubject.selectedChoice(for: .numbersOnly)
        let resultExpectedZero = self.testSubject.selectedChoice(for: .links)
        
        // Verify
        #expect(resultExpectedFive == 5)
        #expect(resultExpectedZero == 0)
        #expect(self.persistenceManager.fetchAutomaticFiltersRuleRecordCounter == 2)
    }
    
    @Test
    func `The short sender length has a default`() {
        // Act
        let result = self.testSubject.selectedChoice(for: .shortSender)

        // Verify
        #expect(result == 6)
    }

    @Test
    func `A short sender length out of range falls back to the default`() {
        // Prepare
        self.persistenceManager.fetchAutomaticFiltersRuleRecordClosure = { rule in
            let automaticFiltersRuleRecord = AutomaticFiltersRule(context: self.persistenceManager.context)
            automaticFiltersRuleRecord.ruleId = rule.rawValue
            automaticFiltersRuleRecord.selectedChoice = 0
            return automaticFiltersRuleRecord
        }

        // Act
        let result = self.testSubject.selectedChoice(for: .shortSender)

        // Verify
        #expect(result == 6)
    }

    @Test
    func `A smart filter's new choice is saved`() {
        // Prepare
        var numbersOnlyRule: AutomaticFiltersRule?
        
        self.persistenceManager.ensuredAutomaticFiltersRuleRecordClosure = { rule in
            let automaticFiltersRuleRecord = AutomaticFiltersRule(context: self.persistenceManager.context)
            automaticFiltersRuleRecord.ruleId = rule.rawValue
            automaticFiltersRuleRecord.isActive = rule == .numbersOnly
            automaticFiltersRuleRecord.selectedChoice = rule == .numbersOnly ? 5 : 0
            
            if rule == .numbersOnly {
                numbersOnlyRule = automaticFiltersRuleRecord
            }
            
            return automaticFiltersRuleRecord
        }
        
        // Act
        self.testSubject.setSelectedChoice(for: .numbersOnly, choice: 4)
        
        // Verify
        #expect(self.persistenceManager.ensuredAutomaticFiltersRuleRecordCounter == 1)
        #expect(self.persistenceManager.commitContextCounter == 1)
        #expect(numbersOnlyRule?.selectedChoice == 4)
    }


    //MARK: Private Variables and Helpers
    private var testSubject: SmartFilterManagerProtocol = SmartFilterManager(persistenceManager: mock_PersistenceManager())
}
