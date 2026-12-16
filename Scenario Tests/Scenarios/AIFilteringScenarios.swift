//
//  AIFilteringScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct AIFilteringScenarios {

    @Test
    func `AI Filtering list applies its rules only while the language is on`() throws {
        let app = try SimplyFilterApp(remoteLists: .testCatalog)
        let prize = Message(from: "+15551234567", "Claim your winner prize now")
        let verificationCode = Message(from: "+15551234567", "Your verification code 482913")
        let prizeFromTrustedSender = Message(from: "TrustedBank", "Claim your winner prize now")

        try app.expect(prize, toBe: .allowed)

        try app.aiFiltering.turnOn(.english)

        try app.testYourFilters { tester in
            try tester.expect(prize, toBe: .junk)
            try tester.expect(verificationCode, toBe: .transaction)
            try tester.expect(prizeFromTrustedSender, toBe: .allowed)
        }

        try app.aiFiltering.turnOff(.english)

        try app.expect(prize, toBe: .allowed)
    }
}
