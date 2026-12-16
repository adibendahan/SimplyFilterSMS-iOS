//
//  FilterTesterViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class FilterTesterViewModelTests {

    //MARK: Tests
    @Test(arguments: ["", "BANK"])
    func test_typing_checksTheMessageAndClearingRemovesTheResult(sender: String) async {
        // Prepare
        let appManager = mock_AppManager()
        let evaluator = mock_MessageEvaluationManager()
        appManager.messageEvaluationManager = evaluator
        let junkResult = MessageEvaluationResult(action: .junk, match: .userFilter("loan"))
        var checkedSender = ""
        evaluator.evaluateMessageClosure = { _, sender in
            checkedSender = sender
            return junkResult
        }
        evaluator.evaluateMessageBodyClosure = { _ in return junkResult }
        let testSubject = FilterTesterView.ViewModel(appManager: appManager)

        // Act
        testSubject.text = "cheap loan"
        testSubject.sender = sender
        let didShowResult = await waitUntil { testSubject.result == junkResult }
        testSubject.text = ""
        testSubject.sender = ""
        let didClearResult = await waitUntil { testSubject.result == nil }

        // Verify
        #expect(didShowResult)
        #expect(checkedSender == sender)
        #expect(didClearResult)
    }
}
