//
//  StayReachableScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct StayReachableScenarios {

    @Test
    func `Stay Reachable adds what isn't allowed yet, remembers it, and a cleared field removes its filter`() throws {
        let app = try SimplyFilterApp()
        try app.allowList.add("Dana", matching: .exact)

        let sheet = try app.stayReachable.openFromToast()
        try sheet.fill(.english, firstName: "dana", surname: "Levi", street: "Herzl")
        try sheet.expectSkipped("dana", because: "is already allowed")
        try sheet.expectAddButton("Add 2 Allowed Texts")
        try sheet.add()
        try app.probe.expect(.alive(StayReachableScreen.viewModel), toBe: 0)

        let reopenedSheet = try app.stayReachable.openFromMenu()
        try reopenedSheet.expect(.surname, in: .english, toRead: "Levi")
        try reopenedSheet.expect(.street, in: .english, toRead: "Herzl")
        try reopenedSheet.expectNothingToAdd()
        try reopenedSheet.clear(.street, in: .english)
        try reopenedSheet.expectAddButton("Save Changes")
        try reopenedSheet.add()

        let lastSheet = try app.stayReachable.openFromMenu()
        try lastSheet.expect(.surname, in: .english, toRead: "Levi")
        try lastSheet.expect(.street, in: .english, toRead: "")
        try lastSheet.close()
        try app.probe.expect(.alive(StayReachableScreen.viewModel), toBe: 0)
        try app.allowList.expectInList("Levi", notIn: "Herzl")
        try app.finish()
    }

    @Test
    func `A language section is removed, added back from Add Language, and its name is remembered after saving`() throws {
        let app = try SimplyFilterApp(.phoneLanguages([.english, .hebrew]))

        let sheet = try app.stayReachable.openFromMenu()
        try sheet.removeSection(headed: "עברית")
        try sheet.addSection("Hebrew", headed: "עברית")
        try sheet.fill(.hebrew, firstName: "נועה")
        try sheet.add()

        let reopenedSheet = try app.stayReachable.openFromMenu()
        try reopenedSheet.expect(.firstName, in: .hebrew, toRead: "נועה")
        try reopenedSheet.close()
        try app.finish()
    }
}
