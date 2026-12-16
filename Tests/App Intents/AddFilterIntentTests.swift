//
//  AddFilterIntentTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class AddFilterIntentTests {

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = PersistenceManager(inMemory: true)
        let appManager = mock_AppManager()
        appManager.persistenceManager = self.persistenceManager
        SimplyFilterSMSShortcuts.appManager = appManager
    }


    //MARK: Tests
    @Test
    func `Blocking with Siri adds a deny filter with the default options`() async throws {
        // Act
        try await self.perform(list: .block, text: "  Free Prize. ")

        // Verify
        let filters = self.persistenceManager.fetchFilterRecords()
        #expect(filters.count == 1)
        let filter = try #require(filters.first)
        #expect(filter.text == "Free Prize")
        #expect(filter.filterType == .deny)
        #expect(filter.messageFolder == .junk)
        #expect(filter.filterTarget == .all)
        #expect(filter.filterMatching == .contains)
        #expect(filter.filterCase == .caseInsensitive)
    }

    @Test
    func `Allowing with Siri adds an allow filter`() async throws {
        // Act
        try await self.perform(list: .allow, text: "Dana")

        // Verify
        let filters = self.persistenceManager.fetchFilterRecords(for: .allow)
        #expect(filters.map({ $0.text }) == ["Dana"])
    }

    @Test
    func `Adding a text that already has a filter changes nothing`() async throws {
        // Prepare
        try await self.perform(list: .block, text: "prize")

        // Act
        try await self.perform(list: .allow, text: "Prize!")

        // Verify
        let filters = self.persistenceManager.fetchFilterRecords()
        #expect(filters.count == 1)
        #expect(filters.first?.filterType == .deny)
    }

    @Test
    func `Dictating only punctuation adds nothing`() async throws {
        // Act
        try await self.perform(list: .block, text: " . ")

        // Verify
        #expect(self.persistenceManager.fetchFilterRecords().isEmpty)
    }

    @Test
    func `Dictated text loses its surrounding spaces and punctuation`() {
        #expect("  win cash. ".dictatedFilterText == "win cash")
        #expect("win cash?!".dictatedFilterText == "win cash")
        #expect("הלוואה מהירה.".dictatedFilterText == "הלוואה מהירה")
        #expect("無料。".dictatedFilterText == "無料")
        #expect("bit.ly/abc".dictatedFilterText == "bit.ly/abc")
        #expect("win . ".dictatedFilterText == "win")
        #expect("...".dictatedFilterText == "")
    }


    //MARK: Private
    private var persistenceManager: PersistenceManager!

    private func perform(list: FilterListChoice, text: String) async throws {
        let intent = AddFilterIntent()
        intent.list = list
        intent.text = text
        _ = try await intent.perform()
    }
}
