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
        let app = try SimplyFilterApp()

        try app.about.open()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 1)

        try app.about.close()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Copying the version shows the copied toast over About`() throws {
        let app = try SimplyFilterApp()
        try app.about.open()

        try app.about.copyVersion()
        try app.probe.expect(.toastRequested(.onClipboardSet), toBe: 1)
        try app.probe.expect(.toastShown(.onClipboardSet), toBe: 1)
        try app.probe.expect(.toastDropped(.onClipboardSet), toBe: 0)

        try app.about.close()
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `GitHub opens in the in-app browser over About`() throws {
        let app = try SimplyFilterApp()
        try app.about.open()

        try app.about.openGitHub()
        try app.about.closeBrowser()

        try app.about.close()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Developer Notes open and close`() throws {
        let app = try SimplyFilterApp()
        try app.about.open()

        try app.about.setDeveloperNotes(isOpen: true)
        try app.about.setDeveloperNotes(isOpen: false)

        try app.about.close()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Rate leaves the app and About is still open on return`() throws {
        let app = try SimplyFilterApp()
        try app.about.open()

        try app.about.rateLeavesTheApp()

        try app.about.close()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Tip Jar opens over About and closes back to it`() throws {
        let app = try SimplyFilterApp()
        try app.about.open()

        try app.about.openTipJar()
        try app.probe.expect(.alive(AboutScreen.tipJarViewModel), toBe: 1)

        try app.about.closeTipJar()
        try app.probe.expect(.alive(AboutScreen.tipJarViewModel), toBe: 0)

        try app.about.close()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
