//
//  CommunityListScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct CommunityListScenarios {

    @Test
    func `Curated and subscribed Community Lists filter until removed`() throws {
        let app = try SimplyFilterApp(remoteLists: .testCatalog)
        let cryptoBonus = Message(from: "+15551234567", "Get your crypto bonus now")
        let parkingFine = Message(from: "+15551234567", "Pay your parking fine today")

        try app.communityLists.turnOn(TestLists.curatedPromotions)
        try app.expect(cryptoBonus, toBe: .promotion)

        try app.expect(parkingFine, toBe: .allowed)
        try app.communityLists.subscribe(to: TestLists.subscriptionURL, expecting: TestLists.subscriptionName)
        try app.expect(parkingFine, toBe: .junk)

        try app.communityLists.remove(TestLists.subscriptionName)
        try app.expect(parkingFine, toBe: .allowed)
    }

    @Test
    func `Subscribe refuses a file that is not a filter list until the link is fixed`() throws {
        let app = try SimplyFilterApp(remoteLists: .testCatalog)

        let subscribeSheet = try app.communityLists.openSubscribeFromURL()
        try subscribeSheet.enterLink(TestLists.notAFilterListURL)
        try subscribeSheet.expectRefused()

        subscribeSheet.replaceLink(with: TestLists.subscriptionURL)
        try subscribeSheet.expectAccepted()
    }
}
