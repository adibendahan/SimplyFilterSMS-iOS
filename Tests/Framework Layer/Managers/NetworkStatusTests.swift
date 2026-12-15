//
//  NetworkStatusTests.swift
//  Tests
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
struct NetworkStatusTests {

    @Test
    func test_comingBackFromOfflineIsAReconnection() {
        #expect(NetworkStatus.online.isReconnection(from: .offline))
    }

    @Test
    func test_theFirstReportIsNotAReconnection() {
        #expect(!NetworkStatus.online.isReconnection(from: .unknown))
        #expect(!NetworkStatus.offline.isReconnection(from: .unknown))
    }

    @Test
    func test_nothingElseIsAReconnection() {
        #expect(!NetworkStatus.online.isReconnection(from: .online))
        #expect(!NetworkStatus.offline.isReconnection(from: .online))
        #expect(!NetworkStatus.offline.isReconnection(from: .offline))
        #expect(!NetworkStatus.unknown.isReconnection(from: .offline))
        #expect(!NetworkStatus.unknown.isReconnection(from: .online))
    }
}
