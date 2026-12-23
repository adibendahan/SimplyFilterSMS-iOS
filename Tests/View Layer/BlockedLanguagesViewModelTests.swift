//
//  BlockedLanguagesViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
@testable import Simply_Filter_SMS

@MainActor
final class BlockedLanguagesViewModelTests {

    private let appManager = mock_AppManager()
    private let persistenceManager = mock_PersistenceManager()
    private let flowManager = mock_FlowManager()
    private let searchManager = mock_SearchManager()
    private var stored: [Filter] = []

    //MARK: Test Lifecycle
    init() {
        self.appManager.persistenceManager = self.persistenceManager
        self.appManager.flowManager = self.flowManager
        self.appManager.searchManager = self.searchManager
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { [unowned self] _ in return self.stored }
        self.persistenceManager.deleteFiltersClosure = { [unowned self] deleted in
            self.stored.removeAll { deleted.contains($0) }
        }
        self.persistenceManager.addFilterClosure = { [unowned self] text, type, folder, _, _, _ in
            let filter = self.makeFilter(text: text, type: type, folder: folder)
            self.stored.append(filter)
            return filter
        }
    }


    //MARK: Tests
    @Test
    func `Every language is listed once, blocked ones apart from the rest`() {
        // Prepare
        self.stored = [self.makeFilter(.russian), self.makeFilter(.arabic, folder: .promotion)]

        // Act
        let testSubject = self.makeTestSubject()

        // Verify
        let blocked = testSubject.blockedRows.map(\.language)
        let unblocked = testSubject.unblockedRows.map(\.language)
        #expect(Set(blocked) == [.arabic, .russian])
        #expect(testSubject.blockedRows.first { $0.language == .arabic }?.folder == .promotion)
        #expect(blocked.count + unblocked.count == NLLanguage.allSupportedCases.count)
        #expect(Set(blocked + unblocked) == Set(NLLanguage.allSupportedCases))
    }

    @Test
    func `Languages are sorted by their name`() {
        // Act
        let names = self.makeTestSubject().unblockedRows.map(\.name)

        // Verify
        #expect(names == names.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
    }

    @Test
    func `Every language is read back from its saved filter`() {
        for language in NLLanguage.allSupportedCases {
            #expect(NLLanguage(filterText: language.filterText) == language)
        }
    }

    @Test
    func `Turning on a language blocks it, and its row moves after the toggle settles`() async throws {
        // Prepare
        let testSubject = self.makeTestSubject()

        // Act
        testSubject.setBlocked(.german, isOn: true)

        // Verify
        #expect(self.stored.map(\.text) == [NLLanguage.german.filterText])
        #expect(self.stored.first?.filterType == .denyLanguage)
        #expect(self.stored.first?.messageFolder == .junk)
        #expect(self.flowManager.offerStayReachableCounter == 1)
        #expect(testSubject.isBlocked(.german))
        #expect(testSubject.blockedLanguagesCount == 1)
        #expect(testSubject.blockedRows.isEmpty)
        try await self.waitUntil { !testSubject.blockedRows.isEmpty }
        #expect(testSubject.blockedRows.map(\.language) == [.german])
        #expect(!testSubject.unblockedRows.contains { $0.language == .german })
    }

    @Test
    func `Turning off a language removes every filter of it`() async throws {
        // Prepare
        self.stored = [self.makeFilter(.german), self.makeFilter(.german), self.makeFilter(.arabic)]
        let testSubject = self.makeTestSubject()

        // Act
        testSubject.setBlocked(.german, isOn: false)

        // Verify
        #expect(self.stored.map(\.text) == [NLLanguage.arabic.filterText])
        #expect(!testSubject.isBlocked(.german))
        try await self.waitUntil { testSubject.blockedRows.count == 1 }
        #expect(testSubject.blockedRows.map(\.language) == [.arabic])
        #expect(self.flowManager.offerStayReachableCounter == 0)
    }

    @Test
    func `A language that could not be saved stays unblocked`() {
        // Prepare
        self.persistenceManager.addFilterClosure = { _, _, _, _, _, _ in return nil }
        let testSubject = self.makeTestSubject()

        // Act
        testSubject.setBlocked(.german, isOn: true)

        // Verify
        #expect(!testSubject.isBlocked(.german))
        #expect(self.flowManager.offerStayReachableCounter == 0)
    }

    @Test
    func `Moving a language to its own folder saves nothing`() throws {
        // Prepare
        self.stored = [self.makeFilter(.arabic, folder: .transaction)]
        let testSubject = self.makeTestSubject()
        let row = try #require(testSubject.blockedRows.first)
        testSubject.showFolderPicker(for: row)

        // Act
        testSubject.move(row, to: .transaction)

        // Verify
        #expect(testSubject.folderPickerRow == nil)
        #expect(self.persistenceManager.updateFilterCounter == 0)
    }

    @Test
    func `Moving a language changes only its folder`() throws {
        // Prepare
        self.stored = [self.makeFilter(.arabic)]
        var saved: (String, FilterTarget)? = nil
        self.persistenceManager.updateFilterClosure = { filter, text, folder, target, _, _ in
            saved = (text, target)
            filter.messageFolder = folder
            return true
        }
        let testSubject = self.makeTestSubject()
        let row = try #require(testSubject.blockedRows.first)
        testSubject.showFolderPicker(for: row)
        #expect(testSubject.folderPickerRow == row)

        // Act
        testSubject.move(row, to: .promotion)

        // Verify
        #expect(testSubject.folderPickerRow == nil)
        #expect(saved?.0 == NLLanguage.arabic.filterText)
        #expect(saved?.1 == .body)
        #expect(testSubject.blockedRows.first?.folder == .promotion)
    }

    @Test
    func `A language saved twice shows the folder that filtering uses, and moving it leaves one filter`() throws {
        // Prepare
        self.stored = [self.makeFilter(.arabic, folder: .junk), self.makeFilter(.arabic, folder: .promotion)]
        self.persistenceManager.updateFilterClosure = { filter, _, folder, _, _, _ in
            filter.messageFolder = folder
            return true
        }
        let testSubject = self.makeTestSubject()
        let row = try #require(testSubject.blockedRows.first)

        // Act
        testSubject.move(row, to: .promotion)

        // Verify
        #expect(row.folder == .junk)
        #expect(self.stored.map(\.messageFolder) == [.promotion])
        #expect(testSubject.blockedRows.first?.folder == .promotion)
    }

    @Test
    func `The badge is off until a language is blocked`() {
        // Prepare
        let testSubject = self.makeTestSubject()
        let titleWhenOff = testSubject.badge.title.text

        // Act
        testSubject.setBlocked(.german, isOn: true)

        // Verify
        #expect(titleWhenOff == "autoFilter_OFF"~)
        #expect(testSubject.badge.title.text == String.localizedStringWithFormat("autoFilter_languagesOn"~, 1))
    }

    @Test
    func `Only a blocked language is revealed from search`() {
        // Prepare
        let filter = self.makeFilter(.arabic)
        self.stored = [filter]
        let testSubject = self.makeTestSubject()

        // Act
        self.searchManager.pendingFocus = .filter(UUID())
        testSubject.revealSearchFocus()
        let revealedAfterUnknown = testSubject.revealedLanguage
        self.searchManager.pendingFocus = filter.uuid.map { .filter($0) }
        testSubject.revealSearchFocus()

        // Verify
        #expect(revealedAfterUnknown == nil)
        #expect(testSubject.revealedLanguage == .arabic)
    }


    //MARK: - Private -
    private func makeTestSubject() -> BlockedLanguagesView.ViewModel {
        return BlockedLanguagesView.ViewModel(appManager: self.appManager)
    }

    private func makeFilter(_ language: NLLanguage, folder: MessageFolder = .junk) -> Filter {
        return self.makeFilter(text: language.filterText, type: .denyLanguage, folder: folder)
    }

    private func makeFilter(text: String, type: FilterType, folder: MessageFolder) -> Filter {
        let filter = Filter(context: self.persistenceManager.context)
        filter.uuid = UUID()
        filter.text = text
        filter.filterType = type
        filter.messageFolder = folder
        filter.filterTarget = .body
        return filter
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(10)
        while !condition() && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(condition(), "The rows did not move")
    }
}
