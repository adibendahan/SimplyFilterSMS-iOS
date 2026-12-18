//
//  WhatsNewScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct WhatsNewScenarios {

    @Test
    func `What's New opens from the menu and Continue closes it`() throws {
        let app = try SimplyFilterApp(traps: .on)

        try app.whatsNew.open()
        try app.probe.expect(.alive(WhatsNewScreen.viewModel), toBe: 1)

        try app.whatsNew.tapContinue()
        try app.probe.expect(.alive(WhatsNewScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Leave a Tip closes What's New and opens Tip Jar`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.whatsNew.open()

        try app.whatsNew.leaveATip()
        try app.probe.expect(.alive(WhatsNewScreen.viewModel), toBe: 0)
        try app.probe.expect(.alive(WhatsNewScreen.tipJarViewModel), toBe: 1)

        try app.whatsNew.closeTipJar()
        try app.probe.expect(.alive(WhatsNewScreen.tipJarViewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
