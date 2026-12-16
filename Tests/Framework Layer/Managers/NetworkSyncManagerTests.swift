//
//  NetworkSyncManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class NetworkSyncManagerTests {

    private let persistenceManager = mock_PersistenceManager()

    //MARK: Tests
    @Test
    func `Waiting for the network status ends with the first report`() async {
        // Prepare
        let testSubject = NetworkSyncManager(persistenceManager: self.persistenceManager)
        var handlerCalls = 0

        // Act
        testSubject.onFirstStatusKnown { handlerCalls += 1 }
        let callsBeforeTheReport = handlerCalls
        let isStatusKnown = await waitUntil { testSubject.networkStatus != .unknown }
        let callsAfterTheReport = handlerCalls
        testSubject.onFirstStatusKnown { handlerCalls += 1 }

        // Verify
        #expect(callsBeforeTheReport == 0)
        #expect(isStatusKnown)
        #expect(callsAfterTheReport == 1)
        #expect(handlerCalls == 2)
    }

    @Test
    func `The first network report never reloads the store`() async {
        // Prepare
        let testSubject = NetworkSyncManager(persistenceManager: self.persistenceManager)
        testSubject.syncStatus = .failed

        // Act
        let isStatusKnown = await waitUntil { testSubject.networkStatus != .unknown }

        // Verify
        #expect(isStatusKnown)
        #expect(self.persistenceManager.reloadContainerCounter == 0)
    }
}
