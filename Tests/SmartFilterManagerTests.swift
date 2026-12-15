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
    func test_isSmartFilterActive() {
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
    func test_setSmartFilterActive() {
        // Act
        self.testSubject.setSmartFilterActive(for: .links, value: true)
        
        // Verify
        #expect(self.persistenceManager.ensuredAutomaticFiltersRuleRecordCounter == 1)
        #expect(self.persistenceManager.commitContextCounter == 1)
    }
    
    @Test
    func test_selectedChoice() {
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
    func test_selectedChoice_shortSenderWithoutRecord_isTheDefault() {
        // Act
        let result = self.testSubject.selectedChoice(for: .shortSender)

        // Verify
        #expect(result == 6)
    }

    @Test
    func test_selectedChoice_shortSenderOutOfRange_isTheDefault() {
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
    func test_setSelectedChoice() {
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
