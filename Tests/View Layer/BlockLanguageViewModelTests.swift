//
//  BlockLanguageViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
@testable import Simply_Filter_SMS

@MainActor
final class BlockLanguageViewModelTests {

    private let appManager = mock_AppManager()
    private let persistenceManager = mock_PersistenceManager()
    private let flowManager = mock_FlowManager()

    //MARK: Test Lifecycle
    init() {
        self.appManager.persistenceManager = self.persistenceManager
        self.appManager.flowManager = self.flowManager
    }


    //MARK: Tests
    @Test
    func `Choosing a language blocks it`() {
        // Prepare
        let filter = Filter(context: self.persistenceManager.context)
        var addedText: String?
        var addedType: FilterType?
        self.persistenceManager.addFilterClosure = { text, type, _, _, _, _ in
            addedText = text
            addedType = type
            return filter
        }
        var callbackFilter: Filter?
        let testSubject = BlockLanguageView.ViewModel(onAdded: { callbackFilter = $0 }, appManager: self.appManager)

        // Act
        testSubject.addFilter(language: .german)

        // Verify
        #expect(addedText == NLLanguage.german.filterText)
        #expect(addedType == .denyLanguage)
        #expect(callbackFilter == filter)
        #expect(self.flowManager.offerStayReachableCounter == 1)
    }

    @Test
    func `A language that could not be saved is not reported as added`() {
        // Prepare
        self.persistenceManager.addFilterClosure = { _, _, _, _, _, _ in return nil }
        var didCallBack = false
        let testSubject = BlockLanguageView.ViewModel(onAdded: { _ in didCallBack = true }, appManager: self.appManager)

        // Act
        testSubject.addFilter(language: .german)

        // Verify
        #expect(!didCallBack)
        #expect(self.flowManager.offerStayReachableCounter == 0)
    }
}
