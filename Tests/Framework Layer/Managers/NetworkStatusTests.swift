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
    func `Coming back from offline is a reconnection`() {
        #expect(NetworkStatus.online.isReconnection(from: .offline))
    }

    @Test
    func `The first report is not a reconnection`() {
        #expect(!NetworkStatus.online.isReconnection(from: .unknown))
        #expect(!NetworkStatus.offline.isReconnection(from: .unknown))
    }

    @Test
    func `Nothing else is a reconnection`() {
        #expect(!NetworkStatus.online.isReconnection(from: .online))
        #expect(!NetworkStatus.offline.isReconnection(from: .online))
        #expect(!NetworkStatus.offline.isReconnection(from: .offline))
        #expect(!NetworkStatus.unknown.isReconnection(from: .offline))
        #expect(!NetworkStatus.unknown.isReconnection(from: .online))
    }
}
