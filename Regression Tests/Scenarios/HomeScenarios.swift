//
//  HomeScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Foundation
import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct HomeScenarios {

    @Test
    func `Blocking all unknown senders locks the other filters until it's turned off, and a filter stays on after leaving Home`() throws {
        let app = try SimplyFilterApp()
        try app.home.turnOn(.links)

        try app.home.turnOn(.allUnknownSenders)
        try app.home.expect(.links, isEnabled: false)
        try app.home.expectRow(.denyFiltersLink, isEnabled: false)
        try app.home.expectRow(.allowFiltersLink, isEnabled: true)

        try app.home.turnOff(.allUnknownSenders)
        try app.home.expect(.links, isEnabled: true)
        try app.home.expectRow(.denyFiltersLink, isEnabled: true)

        try app.denyList.leave()
        try app.home.expect(.links, isOn: true)
        try app.finish()
    }

    @Test
    func `The short sender length is chosen from its menu and filters by it`() throws {
        let app = try SimplyFilterApp()
        try app.home.turnOn(.shortSenders)
        try app.home.chooseShortSenderLength(4)

        try app.testYourFilters { tester in
            try tester.expect(Message(from: "Bnk", "Your code is 1234"), toBe: .junk)
            try tester.expect(Message(from: "Bank1", "Your code is 1234"), toBe: .allowed)
        }
        try app.finish()
    }

    @Test
    func `A filter added from the Add Filter menu updates its list's count`() throws {
        let app = try SimplyFilterApp(.sampleFilters)
        try app.home.expectCount(.denyFiltersLink, "5 filters")

        try app.home.addFromMenu("Add Blocked Text", text: "Lottery")
        try app.home.expectCount(.denyFiltersLink, "6 filters")
        try app.probe.expect(.alive(FilterListScreen.editorViewModel), toBe: 0)
        try app.finish()
    }

    @Test
    func `Importing a file with nothing new says so`() throws {
        let fileName = "ui-test-\(UUID().uuidString.prefix(8))"
        let app = try SimplyFilterApp(.sampleFilters)
        try app.filterTransfer.exportToFiles(named: fileName)

        try app.filterTransfer.chooseImportFile(named: fileName)
        try app.home.expectNothingNewToImportAlert()
        try app.finish()
    }

    @Test
    func `A search result opens its filter, and search reopens with the last query`() throws {
        let app = try SimplyFilterApp(.sampleFilters)
        try app.search.drillDown(searching: "Bitcoin", to: "Bitcoin", kind: .denyFilter, landsOn: .filter("Bitcoin"))
        try app.search.reopen(expecting: "Bitcoin")
        try app.search.close()
        try app.finish()
    }

    @Test
    func `Typing the start of a recent search completes it`() throws {
        let app = try SimplyFilterApp(.sampleFilters)
        try app.search.drillDown(searching: "Bitcoin", to: "Bitcoin", kind: .denyFilter, landsOn: .filter("Bitcoin"))
        try app.search.reopen(expecting: "Bitcoin")
        try app.search.retype("Bit", completingTo: "Bitcoin")
        try app.search.close()
        try app.finish()
    }
}
