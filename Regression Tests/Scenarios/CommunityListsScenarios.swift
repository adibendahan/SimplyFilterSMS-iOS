//
//  CommunityListsScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct CommunityListsScenarios {

    @Test
    func `A featured list turned on stays on after leaving and reopening, and its details open and close`() throws {
        let app = try SimplyFilterApp(.testLists)
        try app.communityLists.open()

        try app.communityLists.setListHere(TestLists.curatedPromotions, isOn: true)
        try app.communityLists.setDetails(of: TestLists.curatedPromotions, isOpen: true)
        try app.communityLists.setDetails(of: TestLists.curatedPromotions, isOpen: false)
        try app.communityLists.leave()
        let aliveAfterLeaving = try app.probe.settledCount(of: .alive(CommunityListsScreen.viewModel))
        let rowsAliveAfterLeaving = try app.probe.settledCount(of: .alive(CommunityListsScreen.rowViewModel))

        try app.communityLists.open()
        try app.communityLists.expect(TestLists.curatedPromotions, isOn: true)
        try app.communityLists.leave()
        try app.probe.expect(.alive(CommunityListsScreen.viewModel), toBe: aliveAfterLeaving)
        try app.probe.expect(.alive(CommunityListsScreen.rowViewModel), toBe: rowsAliveAfterLeaving)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Subscribing from a link adds the list turned on, and removing it with Edit brings back the empty state`() throws {
        let app = try SimplyFilterApp(.testLists)
        try app.communityLists.open()

        let closedSheet = try app.communityLists.openSubscribeFromURLHere()
        try closedSheet.close()
        try app.probe.expect(.alive(CommunityListsScreen.subscribeViewModel), toBe: 0)

        let sheet = try app.communityLists.openSubscribeFromURLHere()
        try sheet.enterLink(TestLists.notAFilterListURL)
        try sheet.expectRefused()
        sheet.replaceLink(with: TestLists.subscriptionURL)
        try sheet.expectAccepted()
        try sheet.subscribe()
        try app.communityLists.expect(TestLists.subscriptionName, isOn: true)
        try app.probe.expect(.alive(CommunityListsScreen.subscribeViewModel), toBe: 0)

        try app.communityLists.removeWithEdit(TestLists.subscriptionName)
        try app.communityLists.expectEditingEndedWithNoOwnLists()
        try app.probe.expectNoErrorsLogged(except: Probe.simulatorLaunchErrors.union([CommunityListsScreen.refusedLinkError]))
    }

    @Test
    func `Create a List opens in the in-app browser over Community Lists`() throws {
        let app = try SimplyFilterApp(.testLists)
        try app.communityLists.open()

        try app.communityLists.openGuideFromMenu()
        try app.communityLists.closeGuide()
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Pull to refresh checks Community Lists for updates`() throws {
        let app = try SimplyFilterApp(.testLists)
        try app.communityLists.open()

        try app.communityLists.pullToRefreshUpdatesTheTime()
        try app.probe.expectNoErrorsLogged()
    }
}
