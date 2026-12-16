//
//  ReportMessageServiceTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class ReportMessageServiceTests {

    private let httpService = mock_HTTPService()
    private let networkSyncManager = mock_NetworkSyncManager()
    private let testSubject: ReportMessageService
    private let requestBody = ReportMessageRequestBody(sender: "BANK", body: "Win a prize", type: "junk")

    //MARK: Test Lifecycle
    init() {
        self.networkSyncManager.networkStatusClosure = { .online }
        self.testSubject = ReportMessageService(httpService: self.httpService, networkSyncManager: self.networkSyncManager)
    }


    //MARK: Tests
    @Test(arguments: [(200, true), (500, false), (nil, false)])
    func `A report counts as sent only when the server accepts it`(statusCode: Int?, expectedResult: Bool) async {
        // Prepare
        var requestedURL: URL?
        self.httpService.executeClosure = { request in
            requestedURL = request.url
            return ReportMessageResponse(statusCode: statusCode, message: nil)
        }

        // Act
        let isSent = await self.testSubject.reportMessage(reportMessageRequestBody: self.requestBody)

        // Verify
        #expect(isSent == expectedResult)
        #expect(requestedURL == ReportMessageRequest(body: self.requestBody).url)
        #expect(self.httpService.executeCounter == 1)
    }

    @Test
    func `A failed request does not count as sent`() async {
        // Prepare
        self.httpService.executeClosure = { _ in throw RequestError.noData }

        // Act
        let isSent = await self.testSubject.reportMessage(reportMessageRequestBody: self.requestBody)

        // Verify
        #expect(!isSent)
    }

    @Test(arguments: [NetworkStatus.offline, .unknown])
    func `No report is sent unless online`(networkStatus: NetworkStatus) async {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { networkStatus }

        // Act
        let isSent = await self.testSubject.reportMessage(reportMessageRequestBody: self.requestBody)

        // Verify
        #expect(!isSent)
        #expect(self.httpService.executeCounter == 0)
    }
}
