//
//  FAQScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct FAQScenarios {

    @Test
    func `FAQ keeps one answer open at a time`() throws {
        let app = try SimplyFilterApp()
        try app.faq.openFromHelp()

        try app.faq.openAnswer(.notFiltering)
        try app.faq.openAnswer(.iMessage)
        try app.faq.expectAnswerClosed(.notFiltering)

        try app.faq.close()
        try app.probe.expect(.alive(FAQScreen.viewModel), toBe: 0)
        try app.probe.expect(.alive(FAQScreen.helpViewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Searching FAQ opens every matching answer`() throws {
        let app = try SimplyFilterApp()
        try app.faq.openFromHelp()

        try app.faq.search("report", opens: [.report, .privacy])
        try app.faq.cancelSearch()

        try app.faq.close()
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `A search result opens FAQ at its answer`() throws {
        let app = try SimplyFilterApp()

        try app.search.drillDown(searching: "Community Lists",
                                 to: "What are Community Lists?",
                                 kind: .help,
                                 landsOn: .faqAnswer("communityLists"))

        try app.probe.expect(.alive(FAQScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Closing FAQ during a search leaves nothing behind`() throws {
        let app = try SimplyFilterApp()
        try app.faq.openFromHelp()
        try app.faq.search("report", opens: [.report, .privacy])

        try app.faq.closeDuringSearch()
        try app.probe.expect(.alive(FAQScreen.viewModel), toBe: 0)
        try app.probe.expect(.alive(FAQScreen.helpViewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
