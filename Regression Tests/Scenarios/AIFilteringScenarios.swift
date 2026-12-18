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
        let app = try SimplyFilterApp(.testLists)
        try app.aiFiltering.open()

        try app.aiFiltering.setLanguageHere(.english, isOn: true)
        try app.aiFiltering.leave()

        try app.aiFiltering.open()
        try app.aiFiltering.expect(.english, isOn: true)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Each opening starts AI Filtering once and leaves nothing behind`() throws {
        let app = try SimplyFilterApp(.testLists)
        try app.aiFiltering.open()
        try app.probe.expect(.started(AIFilteringScreen.viewModel), toBe: 1)
        try app.aiFiltering.leave()
        let aliveAfterLeaving = try app.probe.settledCount(of: .alive(AIFilteringScreen.viewModel))

        try app.aiFiltering.open()
        try app.probe.expect(.started(AIFilteringScreen.viewModel), toBe: 2)
        try app.aiFiltering.leave()
        try app.probe.expect(.alive(AIFilteringScreen.viewModel), toBe: aliveAfterLeaving)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Pull to refresh checks for new lists`() throws {
        let app = try SimplyFilterApp(.testLists)
        try app.aiFiltering.open()

        try app.aiFiltering.pullToRefreshUpdatesTheTime()

        try app.aiFiltering.leave()
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Offline with no lists, AI Filtering says to go online`() throws {
        let app = try SimplyFilterApp(.testLists, .offline)

        try app.aiFiltering.expectOfflineWithoutLists()
        try app.probe.expect(.started(AIFilteringScreen.viewModel), toBe: 1)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Improve AI Filtering opens over AI Filtering and closes back to it`() throws {
        let app = try SimplyFilterApp(.testLists)
        try app.aiFiltering.open()

        try app.aiFiltering.openImproveAIFiltering()
        try app.probe.expect(.alive(AIFilteringScreen.improveViewModel), toBe: 1)
        try app.aiFiltering.closeImproveAIFiltering()
        try app.probe.expect(.alive(AIFilteringScreen.improveViewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
