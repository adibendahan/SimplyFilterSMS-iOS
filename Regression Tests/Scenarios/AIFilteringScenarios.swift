//
//  AIFilteringScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct AIFilteringScenarios {

    @Test
    func `A language turned on stays on after leaving and reopening`() throws {
        let app = try SimplyFilterApp(remoteLists: .testCatalog, traps: .on)
        try app.aiFiltering.open()

        try app.aiFiltering.setLanguageHere(.english, isOn: true)
        try app.aiFiltering.leave()

        try app.aiFiltering.open()
        try app.aiFiltering.expect(.english, isOn: true)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Improve AI Filtering opens over AI Filtering and closes back to it`() throws {
        let app = try SimplyFilterApp(remoteLists: .testCatalog, traps: .on)
        try app.aiFiltering.open()

        try app.aiFiltering.openImproveAIFiltering()
        try app.probe.expect(.alive(AIFilteringScreen.improveViewModel), toBe: 1)
        try app.aiFiltering.closeImproveAIFiltering()
        try app.probe.expect(.alive(AIFilteringScreen.improveViewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
