//
//  EnableExtensionScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct EnableExtensionScenarios {

    static let viewModel = "EnableExtensionView.ViewModel"

    @Test
    func `First-run setup closes to Home, and Open Settings leaves the app and closes Enable Filtering`() throws {
        let app = try SimplyFilterApp()
        try app.probe.expect(.alive(Self.viewModel), toBe: 0)

        try app.help.open()
        try app.help.openEnableFiltering()
        try app.probe.expect(.alive(Self.viewModel), toBe: 1)
        try app.help.openSettingsFromEnableFiltering()
        try app.probe.expect(.alive(Self.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
