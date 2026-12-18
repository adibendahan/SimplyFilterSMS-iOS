//
//  CountryListScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct CountryListScenarios {

    @Test
    func `An allowed country stays allowed after reopening`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.countryList.open()

        try app.countryList.toggle("Israel", toBeAllowed: true)
        try app.countryList.close()
        try app.probe.expect(.alive(CountryListScreen.viewModel), toBe: 0)

        try app.countryList.open()
        try app.countryList.expect("Israel", isAllowed: true)
        try app.countryList.toggle("Israel", toBeAllowed: false)
        try app.countryList.close()
        try app.probe.expect(.alive(CountryListScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Searching narrows the country list`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.countryList.open()

        try app.countryList.search("Germ", finds: "Germany", notFinding: "France")

        try app.countryList.close()
        try app.probe.expectNoErrorsLogged()
    }
}
