//
//  SmartFilterScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct SmartFilterScenarios {

    @Test
    func `Smart filters junk only what they target`() throws {
        let app = try SimplyFilterApp()
        let parcelLink = Message(from: "+15551234567", "Track your parcel at https://example.com/track")
        let namedSender = Message(from: "Bank", "Your code is 1234")
        let birthday = Message(from: "+15551234567", "Happy birthday 🎉")
        let plainText = Message(from: "+15551234567", "See you at 5")

        try app.home.turnOn(.links)
        try app.home.turnOn(.numbersOnly)
        try app.home.turnOn(.emojis)

        try app.testYourFilters { tester in
            try tester.expect(parcelLink, toBe: .junk)
            try tester.expect(namedSender, toBe: .junk)
            try tester.expect(birthday, toBe: .junk)
            try tester.expect(plainText, toBe: .allowed)
        }

        try app.home.turnOff(.links)

        try app.expect(parcelLink, toBe: .allowed)
    }
}
