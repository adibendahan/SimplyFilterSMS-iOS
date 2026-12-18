//
//  HelpScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct HelpScenarios {

    @Test
    func `Enable Filtering opens after Help closes`() throws {
        let app = try SimplyFilterApp()
        try app.help.open()
        try app.probe.expect(.alive(HelpScreen.viewModel), toBe: 1)

        try app.help.openEnableFiltering()
        try app.probe.expect(.alive(HelpScreen.viewModel), toBe: 0)
        try app.probe.expect(.alive(HelpScreen.faqViewModel), toBe: 0)

        try app.help.closeEnableFiltering()
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Copying the support email shows the copied toast over Help`() throws {
        let app = try SimplyFilterApp()
        try app.help.open()

        try app.help.copyEmail()
        try app.probe.expect(.toastRequested(.onClipboardSet), toBe: 1)
        try app.probe.expect(.toastShown(.onClipboardSet), toBe: 1)
        try app.probe.expect(.toastDropped(.onClipboardSet), toBe: 0)

        try app.help.close()
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `The Shortcuts link leaves the app and Help is still open on return`() throws {
        let app = try SimplyFilterApp()
        try app.help.open()

        try app.help.shortcutsLeavesTheApp()

        try app.help.close()
        try app.probe.expect(.alive(HelpScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Dismissed Siri tips stay hidden after reopening Help`() throws {
        let app = try SimplyFilterApp()
        try app.help.open()

        try app.help.dismissSiriTips()
        try app.help.close()

        try app.help.open()
        try app.help.expectNoSiriTips()
        try app.help.close()
        try app.probe.expectNoErrorsLogged()
    }
}
