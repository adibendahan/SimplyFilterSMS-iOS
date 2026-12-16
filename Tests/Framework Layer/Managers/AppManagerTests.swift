//
//  AppManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class AppManagerTests {

    private let testSubject = AppManager(inMemory: true)
    private let defaultsManager = mock_DefaultsManager()
    private let filterListManager = mock_FilterListManager()
    private let searchManager = mock_SearchManager()

    //MARK: Test Lifecycle
    init() {
        self.testSubject.defaultsManager = self.defaultsManager
        self.testSubject.filterListManager = self.filterListManager
        self.testSubject.searchManager = self.searchManager
    }


    //MARK: Tests
    @Test(arguments: [(nil, true), (0, false), (-1, true)])
    func `Opening the app starts a session once a day`(daysSinceLastSession: Int?, expectedResult: Bool) {
        // Prepare
        let lastSession = daysSinceLastSession.flatMap { Calendar.current.date(byAdding: .day, value: $0, to: Date()) }
        self.defaultsManager.sessionStartDateClosure = { return lastSession }

        // Act
        let didStartSession = self.testSubject.onAppBecameActive()

        // Verify
        let expectedSessions = expectedResult ? 1 : 0
        #expect(didStartSession == expectedResult)
        #expect(self.defaultsManager.sessionCounterSetCounter == expectedSessions)
        #expect(self.defaultsManager.sessionStartDateSetCounter == expectedSessions)
        #expect(self.searchManager.resetSessionCounter == expectedSessions)
        #expect(self.filterListManager.updateFilterListsWhenOnlineCounter == 1)
    }
}
