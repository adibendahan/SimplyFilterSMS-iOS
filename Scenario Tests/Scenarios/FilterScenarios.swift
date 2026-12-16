//
//  FilterScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct FilterScenarios {

    @Test
    func `Allowed sender passes when all unknown senders are blocked`() throws {
        let app = try SimplyFilterApp()
        let prescription = Message(from: "Pharmacy", "Your prescription is ready")
        let mentionsPharmacy = Message(from: "Clinic", "Pharmacy hours have changed")

        try app.home.turnOn(.allUnknownSenders)
        try app.expect(prescription, toBe: .junk)

        try app.allowList.add("Pharmacy", target: .sender)

        try app.testYourFilters { tester in
            try tester.expect(prescription, toBe: .allowed)
            try tester.expect(mentionsPharmacy, toBe: .junk)
        }
    }

    @Test
    func `Deny filter sends matching messages to its folder until deleted`() throws {
        let app = try SimplyFilterApp()
        let sale = Message(from: "Store", "Big SALE today only")
        let lowercaseSale = Message(from: "Store", "big sale today only")

        try app.denyList.add("SALE", folder: .promotions, letterCase: .sensitive)

        try app.testYourFilters { tester in
            try tester.expect(sale, toBe: .promotion)
            try tester.expect(lowercaseSale, toBe: .allowed)
        }

        try app.denyList.delete("SALE")

        try app.expect(sale, toBe: .allowed)
    }

    @Test
    func `Edited deny filter matches its new text, folder and options`() throws {
        let app = try SimplyFilterApp()
        let sale = Message(from: "Store", "Big SALE today only")
        let lowercaseSale = Message(from: "Store", "big sale today only")
        let deal = Message(from: "Store", "Big DEAL today only")
        let lowercaseDeal = Message(from: "Store", "big deal today only")
        let dealSender = Message(from: "DEAL", "Your order has shipped")

        try app.denyList.add("SALE")

        try app.testYourFilters { tester in
            try tester.expect(sale, toBe: .junk)
            try tester.expect(lowercaseSale, toBe: .junk)
        }

        try app.denyList.edit("SALE", to: "DEAL", folder: .promotions, target: .body, letterCase: .sensitive)

        try app.testYourFilters { tester in
            try tester.expect(deal, toBe: .promotion)
            try tester.expect(lowercaseDeal, toBe: .allowed)
            try tester.expect(dealSender, toBe: .allowed)
            try tester.expect(sale, toBe: .allowed)
        }
    }

    @Test
    func `Edited allow filter matches only its new sender exactly`() throws {
        let app = try SimplyFilterApp()
        let fromPharmacy = Message(from: "Pharmacy", "Your prescription is ready")
        let mentionsPharmacy = Message(from: "Clinic", "Pharmacy hours have changed")
        let fromCityPharmacy = Message(from: "City Pharmacy", "Your prescription is ready")
        let fromJoinedSender = Message(from: "City PharmacyPlus", "Your prescription is ready")
        let mentionsCityPharmacy = Message(from: "Clinic", "City Pharmacy hours have changed")

        try app.home.turnOn(.allUnknownSenders)
        try app.allowList.add("Pharmacy")

        try app.testYourFilters { tester in
            try tester.expect(fromPharmacy, toBe: .allowed)
            try tester.expect(mentionsPharmacy, toBe: .allowed)
        }

        try app.allowList.edit("Pharmacy", to: "City Pharmacy", target: .sender, matching: .exact)

        try app.testYourFilters { tester in
            try tester.expect(fromCityPharmacy, toBe: .allowed)
            try tester.expect(fromJoinedSender, toBe: .junk)
            try tester.expect(mentionsCityPharmacy, toBe: .junk)
            try tester.expect(fromPharmacy, toBe: .junk)
        }
    }
}
