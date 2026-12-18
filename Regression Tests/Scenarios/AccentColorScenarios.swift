//
//  AccentColorScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct AccentColorScenarios {

    @Test
    func `Accent Color opens from the menu and closes back to Home`() throws {
        let app = try SimplyFilterApp(traps: .on)

        try app.accentColor.open()
        try app.probe.expect(.alive(AccentColorScreen.viewModel), toBe: 1)

        try app.accentColor.close()
        try app.probe.expect(.alive(AccentColorScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `A picked color is kept after closing and reopening`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.accentColor.open()

        try app.accentColor.pickColor()
        try app.accentColor.close()
        try app.probe.expect(.alive(AccentColorScreen.viewModel), toBe: 0)

        try app.accentColor.open()
        try app.accentColor.expectCustomColor()
        try app.accentColor.resetColor()
        try app.accentColor.close()

        try app.probe.expect(.alive(AccentColorScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
