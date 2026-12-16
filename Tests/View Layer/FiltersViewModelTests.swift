//
//  FiltersViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class FiltersViewModelTests {
    
    private var testSubject: FiltersView.ViewModel = FiltersView.ViewModel(filterType: .deny)
    private var persistenceManager = mock_PersistenceManager()
    private var defaultsManager = mock_DefaultsManager()
    private var filterListManager = mock_FilterListManager()
    private var smartFilterManager = mock_SmartFilterManager()
    private var appManager = mock_AppManager()
    
    //MARK: Test Lifecycle
    init() {
        let appManager = mock_AppManager()
        self.appManager = appManager
        self.persistenceManager = mock_PersistenceManager()
        self.defaultsManager = mock_DefaultsManager()
        appManager.persistenceManager = self.persistenceManager
        appManager.defaultsManager = self.defaultsManager
        appManager.filterListManager = self.filterListManager
        appManager.smartFilterManager = self.smartFilterManager
        
        self.testSubject = FiltersView.ViewModel(filterType: .deny, appManager: appManager)
        self.persistenceManager.resetCounters()
        self.defaultsManager.resetCounters()
        self.filterListManager.resetCounters()
        self.smartFilterManager.resetCounters()
        self.appManager.resetCounters()
    }
    
    //MARK: Tests
    
    @Test
    func test_refresh() {
        // Prepare
        self.defaultsManager.isAppFirstRunClosure = { return false }
        self.smartFilterManager.isSmartFilterActiveClosure = { smartFilterType in
            switch smartFilterType {
            case .allUnknown:
                return true
            default:
                return false
            }
        }
        
        self.persistenceManager.blockableLanguagesClosure = {
            return [.hebrew, .english]
        }
        
        // Act
        self.testSubject.refresh()
        
        // Verify
        #expect(self.persistenceManager.fetchFilterRecordsForTypeCounter == 1)
        #expect(self.smartFilterManager.isSmartFilterActiveCounter == 1)
        #expect(self.persistenceManager.blockableLanguagesCounter == 1)
        #expect(self.testSubject.isAllUnknownFilteringOn == true)
        #expect(self.testSubject.canBlockAnotherLanguage == true)
    }

    @Test
    func test_canAddFilter_textListsIgnoreBlockableLanguages() {
        // Prepare
        self.persistenceManager.blockableLanguagesClosure = { return [] }

        // Act
        let testSubject = FiltersView.ViewModel(filterType: .deny, appManager: self.appManager)

        // Verify
        #expect(testSubject.canAddFilter)
    }

    @Test
    func test_canAddFilter_languageListNeedsABlockableLanguage() {
        // Prepare
        self.persistenceManager.blockableLanguagesClosure = { return [] }
        let testSubject = FiltersView.ViewModel(filterType: .denyLanguage, appManager: self.appManager)
        #expect(!testSubject.canAddFilter)
        self.persistenceManager.blockableLanguagesClosure = { return [.hebrew] }

        // Act
        testSubject.refresh()

        // Verify
        #expect(testSubject.canAddFilter)
    }

    @Test
    func test_showFilterEditor_editsTheRowsFilter() {
        // Prepare
        let filter = Filter(context: self.persistenceManager.context)
        filter.uuid = UUID()
        filter.text = "Pharmacy"
        filter.filterType = .deny
        let rowModel = FilterRowView.ViewModel(filter: filter, appManager: self.appManager)

        // Act
        self.testSubject.showFilterEditor(for: rowModel)

        // Verify
        #expect(self.testSubject.filterEditorViewModel?.isEditing == true)
        #expect(self.testSubject.filterEditorViewModel?.filterText == "Pharmacy")
    }

    @Test
    func test_rowSummary_readsAsASentence() {
        // Prepare
        let filter = Filter(context: self.persistenceManager.context)
        filter.uuid = UUID()
        filter.text = "Bank"
        filter.filterType = .deny
        filter.messageFolder = .transaction
        filter.filterTarget = .sender
        filter.filterMatching = .exact
        filter.filterCase = .caseSensitive
        let allowFilter = Filter(context: self.persistenceManager.context)
        allowFilter.uuid = UUID()
        allowFilter.text = "^[0-9]+$"
        allowFilter.filterType = .allow
        allowFilter.filterTarget = .all
        allowFilter.filterMatching = .regex
        allowFilter.filterCase = .caseSensitive

        // Act
        let denyRow = FilterRowView.ViewModel(filter: filter, appManager: self.appManager)
        let allowRow = FilterRowView.ViewModel(filter: allowFilter, appManager: self.appManager)

        // Verify
        let withCase = String(format: "filterSummary_caseSensitive"~, "filterSummary_sender_exact"~)
        #expect(denyRow.optionsSummary == withCase)
        #expect(denyRow.leadingIconName == FilterTarget.sender.icon)
        #expect(denyRow.optionIconNames == [FilterMatching.exact.icon, FilterCase.caseSensitive.icon])
        #expect(allowRow.optionIconNames == [])
        #expect(allowRow.optionsSummary == "filterSummary_all_regex"~)
        #expect(allowRow.leadingIconColor == FilterType.allow.iconColor)
    }

    @Test
    func test_folderSections_groupBlockedRowsByFolder() {
        // Prepare
        let folders: [(String, MessageFolder, FilterMatching)] = [("Bet", .promotion, .contains), ("Cash", .junk, .contains), ("^[0-9]+$", .transaction, .regex)]
        var filters: [Filter] = []
        for (text, folder, matching) in folders {
            let filter = Filter(context: self.persistenceManager.context)
            filter.uuid = UUID()
            filter.text = text
            filter.filterType = .deny
            filter.messageFolder = folder
            filter.filterMatching = matching
            filters.append(filter)
        }
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in return filters }

        // Act
        self.testSubject.refresh()

        // Verify
        #expect(self.testSubject.folderSections == [.junk, .transaction, .promotion])
        #expect(self.testSubject.rowViewModels(in: .promotion).map(\.filter.text) == ["Bet"])
        #expect(self.testSubject.rowViewModels(in: .transaction).map(\.filter.text) == ["^[0-9]+$"])
    }

    @Test
    func test_languageRow_showsItsFolderIcon() {
        // Prepare
        let filter = self.makeFilter()
        filter.filterType = .denyLanguage
        filter.messageFolder = .promotion

        // Act
        let rowModel = FilterRowView.ViewModel(filter: filter, appManager: self.appManager)

        // Verify
        #expect(rowModel.leadingIconName == MessageFolder.promotion.iconName)
    }

    @Test
    func test_moveFilter_toTheCurrentFolder_onlyClosesThePicker() {
        // Prepare
        let filter = self.makeFilter()
        filter.filterType = .denyLanguage
        filter.messageFolder = .transaction
        let rowModel = FilterRowView.ViewModel(filter: filter, appManager: self.appManager)
        self.testSubject.showFolderPicker(for: rowModel)

        // Act
        self.testSubject.moveFilter(rowModel, to: .transaction)

        // Verify
        #expect(self.testSubject.folderPickerRowViewModel == nil)
        #expect(self.persistenceManager.updateFilterCounter == 0)
    }

    @Test
    func test_moveFilter_savesTheNewFolderOnly() {
        // Prepare
        let filter = self.makeFilter()
        filter.filterType = .denyLanguage
        filter.text = "ar"
        filter.filterTarget = .body
        let rowModel = FilterRowView.ViewModel(filter: filter, appManager: self.appManager)
        var saved: (String, MessageFolder, FilterTarget)? = nil
        self.persistenceManager.updateFilterClosure = { _, text, folder, target, _, _ in
            saved = (text, folder, target)
            return true
        }
        self.testSubject.showFolderPicker(for: rowModel)
        #expect(self.testSubject.folderPickerRowViewModel != nil)

        // Act
        self.testSubject.moveFilter(rowModel, to: .promotion)

        // Verify
        #expect(self.persistenceManager.updateFilterCounter == 1)
        #expect(saved?.0 == "ar")
        #expect(saved?.1 == .promotion)
        #expect(saved?.2 == .body)
        #expect(self.testSubject.folderPickerRowViewModel == nil)
    }

    @Test
    func test_deleteFiltersOffsets() {
        // Prepare
        let filter = self.makeFilter()
        var stored = [filter]
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in stored }
        self.persistenceManager.deleteFiltersClosure = { deleted in
            stored.removeAll { deleted.contains($0) }
        }
        self.testSubject.refresh()
        #expect(self.testSubject.rowViewModels.count == 1)
        
        // Act
        self.testSubject.deleteFilters(withOffsets: IndexSet(arrayLiteral: 0),
                                       rowViewModels: self.testSubject.rowViewModels)
        
        // Verify
        #expect(self.persistenceManager.deleteFiltersCounter == 1)
        #expect(self.testSubject.filters.isEmpty)
    }
    
    @Test
    func test_deleteFilters() {
        // Prepare
        let filter = self.makeFilter()
        var stored = [filter]
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in stored }
        self.persistenceManager.deleteFiltersClosure = { deleted in
            stored.removeAll { deleted.contains($0) }
        }
        self.testSubject.refresh()
        
        // Act
        self.testSubject.deleteFilters(Set(arrayLiteral: filter))
        
        // Verify
        #expect(self.persistenceManager.deleteFiltersCounter == 1)
        #expect(self.testSubject.filters.isEmpty)
    }
    
    @Test
    func test_folderSections_keepRowFolderAfterContextReset() throws {
        // Prepare
        let filter = self.makeFilter()
        filter.messageFolder = .promotion
        try self.persistenceManager.context.save()
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in [filter] }
        self.testSubject.refresh()
        #expect(self.testSubject.folderSections == [.promotion])

        // Act
        self.persistenceManager.context.reset()

        // Verify
        #expect(self.testSubject.folderSections == [.promotion])
        #expect(self.testSubject.rowViewModels(in: .promotion).count == 1)
    }

    @Test
    func test_rowText_followsRemoteRenameAfterContextReset() throws {
        // Prepare
        let filter = self.makeFilter()
        try self.persistenceManager.context.save()
        var stored = [filter]
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in stored }
        self.testSubject.refresh()
        #expect(self.testSubject.rowViewModels.first?.text == "newFilter")

        // Act
        self.persistenceManager.context.reset()
        let renamed = self.makeFilter()
        renamed.uuid = self.testSubject.rowViewModels.first?.id
        renamed.text = "renamedFilter"
        stored = [renamed]
        self.testSubject.refresh()

        // Verify
        #expect(self.testSubject.rowViewModels.count == 1)
        #expect(self.testSubject.rowViewModels.first?.text == "renamedFilter")
    }

    @Test
    func test_addedFilter_isListedAndHighlighted() throws {
        // Prepare
        let filter = self.makeFilter()
        self.persistenceManager.addFilterClosure = { _, _, _, _, _, _ in return filter }
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in return [filter] }
        self.testSubject.showAddFilter()
        let editor = try #require(self.testSubject.addFilterViewModel)
        editor.filterText = "newFilter"

        // Act
        let shouldClose = editor.confirm()

        // Verify
        #expect(shouldClose)
        #expect(self.persistenceManager.addFilterCounter == 1)
        #expect(self.testSubject.newlyAddedFilter == filter)
        #expect(self.testSubject.filters == [filter])
    }

    @Test
    func test_searchFocus_revealsOnlyAListedFilter() {
        // Prepare
        let searchManager = mock_SearchManager()
        self.appManager.searchManager = searchManager
        let filter = self.makeFilter()
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in return [filter] }
        self.testSubject.refresh()

        // Act
        searchManager.pendingFocus = .filter(UUID())
        self.testSubject.revealSearchFocus()
        let revealedAfterUnknown = self.testSubject.revealedFilterID
        searchManager.pendingFocus = filter.uuid.map { .filter($0) }
        self.testSubject.revealSearchFocus()

        // Verify
        #expect(revealedAfterUnknown == nil)
        #expect(self.testSubject.revealedFilterID == filter.uuid)
    }

    private func makeFilter() -> Filter {
        let filter = Filter(context: self.persistenceManager.context)
        filter.messageFolder = .junk
        filter.filterType = .deny
        filter.text = "newFilter"
        filter.uuid = UUID()
        
        return filter
    }
}
