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
        self.testSubject = ReportMessageView.ViewModel(appManager: self.mockAppManager)
    }


    //MARK: Tests

    @Test
    func test_initialState() {
        #expect(self.testSubject.state == .userInput)
        #expect(self.testSubject.text == "")
        #expect(self.testSubject.sender == "")
        #expect(self.testSubject.selectedReport == .junk)
    }

    @Test
    func test_reportMessage_transitionsToLoadingThenResult() async {
        // Prepare
        self.testSubject.sender = "12345"
        self.testSubject.text = "Buy cheap meds"
        self.mockReportService.reportMessageClosure = { _ in return true }

        // Act
        self.testSubject.reportMessage()

        // Assert loading state is set synchronously
        #expect(self.testSubject.state == .loading)

        // Wait for async task to complete (minimum delay in reportMessage is 1.5s)
        try? await Task.sleep(nanoseconds: 2_000_000_000)

        // Assert result state
        if case .result(let text) = self.testSubject.state {
            #expect(!text.isEmpty, "Result text should not be empty")
        } else {
            Issue.record("Expected .result state, got \(self.testSubject.state)")
        }
    }

    @Test
    func test_reportMessage_callsServiceWithCorrectParameters() async {
        // Prepare
        self.testSubject.sender = "99887"
        self.testSubject.text = "Win a prize"
        self.testSubject.selectedReport = .junk

        var capturedBody: ReportMessageRequestBody?
        self.mockReportService.reportMessageClosure = { body in
            capturedBody = body
            return true
        }

        // Act
        self.testSubject.reportMessage()
        try? await Task.sleep(nanoseconds: 2_000_000_000)

        // Assert
        #expect(self.mockReportService.reportMessageCounter == 1)
        #expect(capturedBody?.sender == "99887")
        #expect(capturedBody?.body == "Win a prize")
    }

    @Test
    func test_reportMessage_transitionsToResultEvenOnFailure() async {
        // Prepare
        self.testSubject.sender = "12345"
        self.testSubject.text = "Some text"
        self.mockReportService.reportMessageClosure = { _ in return false }

        // Act
        self.testSubject.reportMessage()
        try? await Task.sleep(nanoseconds: 2_000_000_000)

        // Assert — result state reached regardless of service success/failure
        #expect(self.testSubject.state.isResult, "Should show result state even when service returns false")
    }
}
