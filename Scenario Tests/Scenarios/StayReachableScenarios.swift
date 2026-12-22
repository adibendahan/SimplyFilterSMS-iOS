//
//  StayReachableScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 19/11/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct StayReachableScenarios {

    @Test
    func `Stay Reachable allows name and street in every language, skips what's already allowed and remembers them`() throws {
        let app = try SimplyFilterApp(.phoneLanguages([.english, .hebrew]))
        let hebrewName = Message(from: "+15551234567", "דנה, החבילה שלך הגיעה")
        let surname = Message(from: "Courier", "Delivery for Levi")
        let street = Message(from: "+15551234567", "Package left on Herzl Street")
        let longerWord = Message(from: "+15551234567", "Danaher sale ends tonight")
        let noName = Message(from: "+15551234567", "Your parcel is at the door")

        try app.allowList.add("Dana", matching: .exact)

        let sheet = try app.stayReachable.openFromToast()
        try sheet.expect(.hebrew, header: "עברית", firstNameLabel: "שם פרטי")
        try sheet.fill(.english, firstName: "dana", surname: "Levi", street: "Herzl")
        try sheet.expectSkipped("dana", because: "is already allowed")
        try sheet.fill(.hebrew, firstName: "דנה", surname: "לוי", street: "herzl")
        try sheet.expectSkipped("herzl", because: "הוזן פעמיים")
        try sheet.expectAddButton("Add 4 Allowed Texts")
        try sheet.add()

        try app.home.turnOn(.allUnknownSenders)
        try app.testYourFilters { tester in
            try tester.expect(hebrewName, toBe: .allowed)
            try tester.expect(surname, toBe: .allowed)
            try tester.expect(street, toBe: .allowed)
            try tester.expect(longerWord, toBe: .junk)
            try tester.expect(noName, toBe: .junk)
        }

        let reopenedSheet = try app.stayReachable.openFromMenu()
        try reopenedSheet.expectFilled(.english, firstName: "Dana", surname: "Levi", street: "Herzl")
        try reopenedSheet.expectFilled(.hebrew, firstName: "דנה", surname: "לוי", street: "Herzl")
        try reopenedSheet.expectNoSkippedNotes()
        try reopenedSheet.expectNothingToAdd()
        try reopenedSheet.close()
    }
}
