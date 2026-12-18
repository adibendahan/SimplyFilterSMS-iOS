//
//  BlockLanguageScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct BlockLanguageScenarios {

    @Test
    func `A language picked from Blocked Languages joins the list`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.blockLanguage.openFromLanguageList()
        try app.probe.expect(.alive(BlockLanguageScreen.viewModel), toBe: 1)

        try app.blockLanguage.block("Hebrew")

        try app.blockLanguage.expectListed("Hebrew")
        try app.probe.expect(.alive(BlockLanguageScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `A language picked from the Add menu is no longer offered`() throws {
        let app = try SimplyFilterApp(traps: .on)
        try app.blockLanguage.openFromAddMenu()

        try app.blockLanguage.block("Hebrew")
        try app.probe.expect(.alive(BlockLanguageScreen.viewModel), toBe: 0)

        try app.blockLanguage.openFromAddMenu()
        try app.blockLanguage.expectOffered("English", isOffered: true)
        try app.blockLanguage.expectOffered("Hebrew", isOffered: false)
        try app.blockLanguage.close()
        try app.probe.expect(.alive(BlockLanguageScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
