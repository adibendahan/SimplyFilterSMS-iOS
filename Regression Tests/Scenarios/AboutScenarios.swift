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

    @Test
    func `Copying the version shows the copied toast over About`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.about.open()

        try app.about.copyVersion()
        try app.probe.expect(.toastRequested(.onClipboardSet), toBe: 1)
        try app.probe.expect(.toastShown(.onClipboardSet), toBe: 1)
        try app.probe.expect(.toastDropped(.onClipboardSet), toBe: 0)

        try app.about.close()
        try app.probe.expect(.alive(AboutScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Developer Notes expand to the full text and collapse back to the peek`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.about.open()
        try app.about.expectNotesCollapsed()

        try app.about.expandNotes()
        try app.about.collapseNotes()
        try app.about.expectNotesCollapsed()

        try app.about.close()
        try app.probe.expectNoErrorsLogged()
    }
}
