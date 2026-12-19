//
//  FilterTransferScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Foundation
import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct FilterTransferPreviewScenarios {

    @Test
    func `Export counts what's selected, closes, and closing the share sheet closes it too`() throws {
        let app = try SimplyFilterApp(.sampleFilters)

        try app.filterTransfer.openExport()
        try app.probe.expect(.alive(FilterTransferScreen.viewModel), toBe: 1)
        try app.filterTransfer.expect("Allow List", toHave: 3)
        try app.filterTransfer.leaveOut("Allow List", from: "Export Filters")
        try app.filterTransfer.expect("Allow List", toHave: 0)
        try app.filterTransfer.close("Export Filters")
        try app.probe.expect(.alive(FilterTransferScreen.viewModel), toBe: 0)

        try app.filterTransfer.openExport()
        try app.filterTransfer.exportThenCloseTheShareSheet()
        try app.probe.expect(.alive(FilterTransferScreen.viewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Import brings in only the filters left selected`() throws {
        let fileName = "ui-test-\(UUID().uuidString.prefix(8))"
        let appWithFilters = try SimplyFilterApp(.sampleFilters)
        try appWithFilters.filterTransfer.exportToFiles(named: fileName)

        let app = try SimplyFilterApp()
        try app.filterTransfer.importLeavingOut("Allow List", fromFileNamed: fileName)
        try app.probe.expect(.alive(FilterTransferScreen.viewModel), toBe: 0)

        try app.testYourFilters { tester in
            try tester.expect(Message(from: "Store", "Buy Bitcoin today"), toBe: .transaction)
            try tester.expect(Message(from: "Apple", "Buy Bitcoin today"), toBe: .transaction)
        }
        try app.probe.expectNoErrorsLogged()
    }
}
