//
//  FilterTesterScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct FilterTesterScenarios {

    @Test
    func `Test Your Filters shows each message's verdict, clears it with the fields, and tests the message alone without a sender`() throws {
        let app = try SimplyFilterApp()
        let parcelLink = "Track your parcel at https://example.com/track"
        try app.home.turnOn(.links)

        try app.testYourFilters { tester in
            try app.probe.expect(.alive(FilterTesterScreen.viewModel), toBe: 1)
            try tester.expect(Message(from: "Shop", parcelLink), toBe: .junk)
            try tester.expect(Message(from: "Shop", "See you at dinner"), toBe: .allowed)
            try tester.expect(Message(from: "", parcelLink), toBe: .junk)
        }

        try app.probe.expect(.alive(FilterTesterScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
