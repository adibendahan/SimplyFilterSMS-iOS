//
//  BlockedLanguagesScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct BlockedLanguagesScenarios {

    @Test
    func `A language turned on is blocked, and turning it off unblocks it`() throws {
        let app = try SimplyFilterApp()
        try app.blockedLanguages.openFromHome()
        try app.blockedLanguages.set("Arabic", isBlocked: true)
        app.blockedLanguages.leave()
        try app.home.expectCount(.denyLanguageLink, "1 on")

        try app.blockedLanguages.openFromHome()
        try app.blockedLanguages.expect("Arabic", isBlocked: true)
        try app.blockedLanguages.set("Arabic", isBlocked: false)
        app.blockedLanguages.leave()
        try app.home.expectCount(.denyLanguageLink, "Off")
        try app.finish()
    }

    @Test
    func `Add Blocked Language opens Blocked Languages`() throws {
        let app = try SimplyFilterApp()
        try app.blockedLanguages.openFromAddMenu()
        try app.blockedLanguages.expect("Arabic", isBlocked: false)
        app.blockedLanguages.leave()
        try app.finish()
    }

    @Test
    func `A blocked language moves to another folder and stays there`() throws {
        let app = try SimplyFilterApp(.sampleFilters)
        try app.blockedLanguages.openFromHome()
        try app.blockedLanguages.expect("Arabic", in: "Junk")
        try app.blockedLanguages.move("Arabic", to: "Promotions")
        try app.blockedLanguages.expect("Arabic", in: "Promotions")
        app.blockedLanguages.leave()

        try app.blockedLanguages.openFromHome()
        try app.blockedLanguages.expect("Arabic", in: "Promotions")
        app.blockedLanguages.leave()
        try app.finish()
    }
}
