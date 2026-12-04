//
//  FilterScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import XCTest

final class FilterScenarios: ScenarioTestCase {

    func testAllowedSenderPassesWhenAllUnknownSendersAreBlocked() {
        let app = self.launchApp()
        let prescription = Message(from: "Pharmacy", "Your prescription is ready")
        let mentionsPharmacy = Message(from: "Clinic", "Pharmacy hours have changed")

        app.home.turnOn(.allUnknownSenders)
        app.expect(prescription, toBe: .junk)

        app.allowList.add("Pharmacy", target: .sender)

        app.testYourFilters { tester in
            tester.expect(prescription, toBe: .allowed)
            tester.expect(mentionsPharmacy, toBe: .junk)
        }
    }

    func testDenyFilterSendsMatchingMessagesToItsFolderUntilDeleted() {
        let app = self.launchApp()
        let sale = Message(from: "Store", "Big SALE today only")
        let lowercaseSale = Message(from: "Store", "big sale today only")

        app.denyList.add("SALE", folder: .promotions, letterCase: .sensitive)

        app.testYourFilters { tester in
            tester.expect(sale, toBe: .promotion)
            tester.expect(lowercaseSale, toBe: .allowed)
        }

        app.denyList.delete("SALE")

        app.expect(sale, toBe: .allowed)
    }

    func testEditedDenyFilterMatchesItsNewTextFolderAndOptions() {
        let app = self.launchApp()
        let sale = Message(from: "Store", "Big SALE today only")
        let lowercaseSale = Message(from: "Store", "big sale today only")
        let deal = Message(from: "Store", "Big DEAL today only")
        let lowercaseDeal = Message(from: "Store", "big deal today only")
        let dealSender = Message(from: "DEAL", "Your order has shipped")

        app.denyList.add("SALE")

        app.testYourFilters { tester in
            tester.expect(sale, toBe: .junk)
            tester.expect(lowercaseSale, toBe: .junk)
        }

        app.denyList.edit("SALE", to: "DEAL", folder: .promotions, target: .body, letterCase: .sensitive)

        app.testYourFilters { tester in
            tester.expect(deal, toBe: .promotion)
            tester.expect(lowercaseDeal, toBe: .allowed)
            tester.expect(dealSender, toBe: .allowed)
            tester.expect(sale, toBe: .allowed)
        }
    }

    func testEditedAllowFilterMatchesOnlyItsNewSenderExactly() {
        let app = self.launchApp()
        let fromPharmacy = Message(from: "Pharmacy", "Your prescription is ready")
        let mentionsPharmacy = Message(from: "Clinic", "Pharmacy hours have changed")
        let fromCityPharmacy = Message(from: "City Pharmacy", "Your prescription is ready")
        let fromJoinedSender = Message(from: "City PharmacyPlus", "Your prescription is ready")
        let mentionsCityPharmacy = Message(from: "Clinic", "City Pharmacy hours have changed")

        app.home.turnOn(.allUnknownSenders)
        app.allowList.add("Pharmacy")

        app.testYourFilters { tester in
            tester.expect(fromPharmacy, toBe: .allowed)
            tester.expect(mentionsPharmacy, toBe: .allowed)
        }

        app.allowList.edit("Pharmacy", to: "City Pharmacy", target: .sender, matching: .exact)

        app.testYourFilters { tester in
            tester.expect(fromCityPharmacy, toBe: .allowed)
            tester.expect(fromJoinedSender, toBe: .junk)
            tester.expect(mentionsCityPharmacy, toBe: .junk)
            tester.expect(fromPharmacy, toBe: .junk)
        }
    }
}
