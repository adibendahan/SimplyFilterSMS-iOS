//
//  CountryListViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class CountryListViewModelTests {

    private let appManager = mock_AppManager()
    private let smartFilterManager = mock_SmartFilterManager()

    //MARK: Test Lifecycle
    init() {
        self.appManager.smartFilterManager = self.smartFilterManager
        self.smartFilterManager.selectedCountriesClosure = { _ in return ["+44"] }
    }


    //MARK: Tests
    @Test
    func test_lists_splitTheSavedCountriesFromTheRest() {
        // Act
        let testSubject = CountryListView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(testSubject.selectedEntries.map(\.callingCode) == ["+44"])
        #expect(testSubject.unselectedEntries.count == CallingCodeEntry.allCases.count - 1)
        #expect(testSubject.unselectedEntries.first?.callingCode == "+972")
    }

    @Test
    func test_toggleSelection_savesAndMovesTheCountry() throws {
        // Prepare
        var savedCodes: [[String]] = []
        self.smartFilterManager.setSelectedCountriesClosure = { codes, _ in savedCodes.append(codes.sorted()) }
        let testSubject = CountryListView.ViewModel(appManager: self.appManager)
        let germany = try #require(CallingCodeEntry.byCallingCode["+49"])

        // Act
        testSubject.toggleSelection(germany)
        let isSelectedAfterAdding = testSubject.isSelected(germany)
        testSubject.toggleSelection(germany)

        // Verify
        #expect(isSelectedAfterAdding)
        #expect(!testSubject.isSelected(germany))
        #expect(savedCodes == [["+44", "+49"], ["+44"]])
        #expect(testSubject.selectedEntries.map(\.callingCode) == ["+44"])
    }

    @Test(arguments: ["+49", "de", " DE ", "germ"])
    func test_search_findsACountryByCodeOrName(query: String) {
        // Prepare
        let testSubject = CountryListView.ViewModel(appManager: self.appManager)

        // Act
        testSubject.searchQuery = query

        // Verify
        #expect(testSubject.unselectedEntries.map(\.callingCode).contains("+49"))
        #expect(testSubject.unselectedEntries.count < CallingCodeEntry.allCases.count / 2)
    }

    @Test
    func test_search_noMatch_isEmpty() {
        // Prepare
        let testSubject = CountryListView.ViewModel(appManager: self.appManager)

        // Act
        testSubject.searchQuery = "zzqqxx"

        // Verify
        #expect(testSubject.selectedEntries.isEmpty)
        #expect(testSubject.unselectedEntries.isEmpty)
    }
}
