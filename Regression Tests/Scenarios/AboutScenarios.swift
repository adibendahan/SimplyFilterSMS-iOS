//
//  AboutScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct AboutScenarios {

    @Test
    func `About opens from the menu and closes back to Home`() throws {
        let app = try SimplyFilterApp(traps: .on)

        try app.about.open()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 1)

        try app.about.close()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
