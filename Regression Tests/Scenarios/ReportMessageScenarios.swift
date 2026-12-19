//
//  ReportMessageScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct ReportMessageScenarios {

    @Test
    func `Reporting a message thanks the user and closes Report Message`() throws {
        let app = try SimplyFilterApp(.offline)

        try app.reportMessage.open()
        try app.reportMessage.close()
        try app.probe.expect(.alive(ReportMessageScreen.viewModel), toBe: 0)

        try app.reportMessage.open()
        try app.reportMessage.report(Message(from: "Shop", "Get a quick loan"), as: "Not Junk")
        try app.reportMessage.expectThanksThenClosed()
        try app.probe.expect(.alive(ReportMessageScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
