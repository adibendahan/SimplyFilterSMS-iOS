//
//  ReportMessageViewTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS


@MainActor
final class ReportMessageViewTests {

    var mockAppManager: mock_AppManager!
    var mockReportService: mock_ReportMessageService!
    var testSubject: ReportMessageView.ViewModel!

    //MARK: Test Lifecycle

    init() {
        self.mockAppManager = mock_AppManager()
        self.mockReportService = mock_ReportMessageService()
        self.mockAppManager.reportMessageService = self.mockReportService
        self.testSubject = ReportMessageView.ViewModel(minimumLoadingTime: .zero, appManager: self.mockAppManager)
    }


    //MARK: Tests

    @Test
    func `The form starts empty with Junk selected`() {
        #expect(self.testSubject.state == .userInput)
        #expect(self.testSubject.text == "")
        #expect(self.testSubject.sender == "")
        #expect(self.testSubject.selectedReport == .junk)
    }

    @Test(arguments: [true, false])
    func `Reporting shows loading, then a thank you`(isSent: Bool) async {
        // Prepare
        self.testSubject.sender = "12345"
        self.testSubject.text = "Buy cheap meds"
        self.mockReportService.reportMessageClosure = { _ in return isSent }

        // Act
        self.testSubject.reportMessage()
        let stateAfterTapping = self.testSubject.state
        let didFinish = await waitUntil { self.testSubject.state.isResult }

        // Verify
        #expect(stateAfterTapping == .loading)
        #expect(didFinish)
        #expect(self.testSubject.state == .result("reportMessage_thankYou"~))
    }

    @Test(arguments: ReportType.allCases)
    func `The report sends what the user entered`(reportType: ReportType) async {
        // Prepare
        self.testSubject.sender = "99887"
        self.testSubject.text = "Win a prize"
        self.testSubject.selectedReport = reportType
        var sentBody: ReportMessageRequestBody?
        self.mockReportService.reportMessageClosure = { body in
            sentBody = body
            return true
        }

        // Act
        self.testSubject.reportMessage()
        let didFinish = await waitUntil { self.testSubject.state.isResult }

        // Verify
        #expect(didFinish)
        #expect(self.mockReportService.reportMessageCounter == 1)
        #expect(sentBody?.sender == "99887")
        #expect(sentBody?.body == "Win a prize")
        #expect(sentBody?.type == reportType.type)
    }

    @Test
    func `Loading shows for at least its minimum time`() async {
        // Prepare
        let minimumLoadingTime = Duration.milliseconds(200)
        self.testSubject = ReportMessageView.ViewModel(minimumLoadingTime: minimumLoadingTime, appManager: self.mockAppManager)
        let startTime = ContinuousClock.now

        // Act
        self.testSubject.reportMessage()
        let didFinish = await waitUntil { self.testSubject.state.isResult }

        // Verify
        #expect(didFinish)
        #expect(ContinuousClock.now - startTime >= minimumLoadingTime)
    }
}
