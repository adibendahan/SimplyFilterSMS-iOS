//
//  FilterTransferScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import Foundation
import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct FilterTransferScenarios {

    @Test
    func `Exported filters come back with their options after import`() throws {
        let fileName = "ui-test-\(UUID().uuidString.prefix(8))"
        let bitcoinOffer = Message(from: "Store", "Buy Bitcoin today")
        let fromApple = Message(from: "Apple", "Buy Bitcoin today")
        let fromLowercaseApple = Message(from: "apple", "Buy Bitcoin today")

        let appWithFilters = try SimplyFilterApp(startingData: .debug)
        try appWithFilters.filterTransfer.exportToFiles(named: fileName)

        let app = try SimplyFilterApp()
        try app.expect(bitcoinOffer, toBe: .allowed)

        try app.filterTransfer.importFromFiles(named: fileName)

        try app.testYourFilters { tester in
            try tester.expect(bitcoinOffer, toBe: .transaction)
            try tester.expect(fromApple, toBe: .allowed)
            try tester.expect(fromLowercaseApple, toBe: .transaction)
        }
    }
}
