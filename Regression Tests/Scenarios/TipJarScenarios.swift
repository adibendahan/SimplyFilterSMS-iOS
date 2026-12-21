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
        let app = try SimplyFilterApp()

        try app.tipJar.open()
        try app.tipJar.expectTipsLoaded()
        try app.probe.expect(.alive(TipJarScreen.viewModel), toBe: 1)
        try app.probe.expect(.started(TipJarScreen.viewModel), toBe: 1)

        try app.tipJar.close()
        try app.probe.expect(.alive(TipJarScreen.viewModel), toBe: 0)
        try app.finish()
    }

    @Test
    func `Choosing a tip updates its caption and price`() throws {
        let app = try SimplyFilterApp()
        try app.tipJar.open()
        try app.tipJar.expectTipsLoaded()

        try app.tipJar.choose(.cocktail)
        try app.tipJar.choose(.coffee)

        try app.tipJar.close()
        try app.finish()
    }

    @Test
    func `Buying a tip closes Tip Jar and thanks the user`() throws {
        let app = try SimplyFilterApp(.fakeStore)
        try app.tipJar.open()
        try app.tipJar.expectTipsLoaded()

        try app.tipJar.choose(.coffee)
        try app.tipJar.buySelectedTip()

        try app.probe.expect(.toastShown(.tipSuccessful), toBe: 1)
        try app.probe.expect(.alive(TipJarScreen.viewModel), toBe: 0)
        try app.finish()
    }

    @Test
    func `A Tip Jar link that opens the app shows first-run setup first, then Tip Jar`() throws {
        let app = try SimplyFilterApp(.fakeStore)
        try app.tipJar.openFromLinkAtLaunch()
        try app.tipJar.expectTipsLoaded()
        try app.tipJar.close()
        try app.finish()
    }
}
