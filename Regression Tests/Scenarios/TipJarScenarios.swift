//
//  TipJarScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct TipJarScenarios {

    @Test
    func `Tip Jar opens from the menu, loads its tips and closes`() throws {
        let app = try SimplyFilterApp(traps: .on)

        try app.tipJar.open()
        try app.tipJar.expectTipsLoaded()
        try app.probe.expect(.alive(TipJarScreen.viewModel), toBe: 1)

        try app.tipJar.close()
        try app.probe.expect(.alive(TipJarScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Choosing a tip updates its caption and price`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.tipJar.open()
        try app.tipJar.expectTipsLoaded()

        try app.tipJar.choose(.cocktail)
        try app.tipJar.choose(.coffee)

        try app.tipJar.close()
        try app.probe.expectNoErrorsLogged()
    }
}
