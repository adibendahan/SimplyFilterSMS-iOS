//
//  FilterTransferPreviewViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class FilterTransferPreviewViewModelTests {

    private let appManager = mock_AppManager()
    private let filterTransferManager = mock_FilterTransferManager()
    private let denyLoan = FilterTransferPreviewViewModelTests.makeCandidate(text: "loan", type: .deny)
    private let denyCasino = FilterTransferPreviewViewModelTests.makeCandidate(text: "casino", type: .deny)
    private let allowBank = FilterTransferPreviewViewModelTests.makeCandidate(text: "bank", type: .allow)

    //MARK: Test Lifecycle
    init() {
        self.appManager.filterTransferManager = self.filterTransferManager
        self.filterTransferManager.pendingPreview = FilterTransferPreview(candidates: [self.denyLoan, self.denyCasino, self.allowBank],
                                                                          duplicateCount: 0,
                                                                          invalidCount: 0,
                                                                          forceClearTypes: [.deny])
    }


    //MARK: Tests
    @Test
    func test_selection_startsFullAndTogglesByGroup() {
        // Prepare
        let testSubject = FilterTransferPreviewView.ViewModel(appManager: self.appManager)
        let denyCandidates = testSubject.candidates(for: .deny)

        // Act
        let stateAtStart = testSubject.selectionState(for: denyCandidates)
        testSubject.toggleSelection(for: [self.denyLoan])
        let stateAfterOne = testSubject.selectionState(for: denyCandidates)
        testSubject.toggleSelection(for: denyCandidates)
        let stateAfterFilling = testSubject.selectionState(for: denyCandidates)
        testSubject.toggleSelection(for: denyCandidates)

        // Verify
        #expect(stateAtStart == .all)
        #expect(stateAfterOne == .some)
        #expect(stateAfterFilling == .all)
        #expect(testSubject.selectionState(for: denyCandidates) == .none)
        #expect(testSubject.selectedCount(for: .deny) == 0)
        #expect(testSubject.selectedCount == 1)
    }

    @Test
    func test_confirmImport_importsOnlyTheSelectedFilters() {
        // Prepare
        var importedTexts: [String] = []
        self.filterTransferManager.importCandidatesClosure = { candidates in
            importedTexts = candidates.map(\.text)
            return FilterTransferResult(added: candidates.count, duplicateCount: 0, invalidCount: 0)
        }
        let testSubject = FilterTransferPreviewView.ViewModel(appManager: self.appManager)
        testSubject.toggleSelection(for: [self.denyLoan])

        // Act
        let shouldClose = testSubject.confirm()

        // Verify
        #expect(shouldClose)
        #expect(importedTexts == ["casino", "bank"])
    }

    @Test
    func test_confirm_nothingSelected_doesNothing() {
        // Prepare
        let testSubject = FilterTransferPreviewView.ViewModel(appManager: self.appManager)
        testSubject.selectedIDs = []

        // Act
        let shouldClose = testSubject.confirm()

        // Verify
        #expect(!shouldClose)
        #expect(self.filterTransferManager.importFiltersCounter == 0)
    }

    @Test
    func test_confirmExport_sharesTheFileAndStaysOpen() {
        // Prepare
        let fileURL = URL(fileURLWithPath: "/filters.sfsfilters")
        self.filterTransferManager.pendingKind = .exportFilters
        self.filterTransferManager.writeExportFileClosure = { _ in return fileURL }
        let testSubject = FilterTransferPreviewView.ViewModel(appManager: self.appManager)

        // Act
        let shouldClose = testSubject.confirm()

        // Verify
        #expect(!shouldClose)
        #expect(testSubject.exportFile?.url == fileURL)
        #expect(self.filterTransferManager.importFiltersCounter == 0)
    }

    @Test(arguments: [(FilterTransferKind.importFilters, true), (.exportFilters, false)])
    func test_willForceClear_onlyWhenImporting(kind: FilterTransferKind, expectedResult: Bool) {
        // Prepare
        self.filterTransferManager.pendingKind = kind

        // Act
        let testSubject = FilterTransferPreviewView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(testSubject.willForceClear(.deny) == expectedResult)
        #expect(!testSubject.willForceClear(.allow))
    }


    //MARK: Private Variables and Helpers
    private static func makeCandidate(text: String, type: FilterType) -> FilterTransferCandidate {
        return FilterTransferCandidate(text: text,
                                       type: type,
                                       denyFolder: .junk,
                                       filterTarget: .all,
                                       filterMatching: .contains,
                                       filterCase: .caseInsensitive)
    }
}
