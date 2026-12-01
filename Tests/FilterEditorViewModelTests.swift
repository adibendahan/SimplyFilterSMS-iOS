//
//  FilterEditorViewModelTests.swift
//  Tests
//

import Foundation
import XCTest
@testable import Simply_Filter_SMS

class FilterEditorViewModelTests: XCTestCase {

    private var appManager = mock_AppManager()

    override func setUp() {
        super.setUp()
        let appManager = mock_AppManager()
        let persistenceManager = mock_PersistenceManager()
        let defaultsManager = mock_DefaultsManager()
        let filterListManager = mock_FilterListManager()
        appManager.persistenceManager = persistenceManager
        appManager.defaultsManager = defaultsManager
        appManager.filterListManager = filterListManager
        self.appManager = appManager
    }

    private func makeViewModel() -> FilterEditorView.ViewModel {
        FilterEditorView.ViewModel(mode: .add(.deny), appManager: appManager)
    }

    // MARK: Siri tip tests

    func test_showsSiriTip_trueWhenNotDismissed() {
        let vm = makeViewModel()
        XCTAssertTrue(vm.showsSiriTip)
        XCTAssertEqual(vm.siriTipIntent?.list, .block)
    }

    func test_showsSiriTip_dismissSavesAndHidesNextSheet() {
        let vm = makeViewModel()
        vm.showsSiriTip = false
        let defaultsManager = self.appManager.defaultsManager as! mock_DefaultsManager
        XCTAssertTrue(defaultsManager.didDismissAddFilterSiriTip)
        XCTAssertFalse(makeViewModel().showsSiriTip)
    }

    func test_siriTipIntent_allowSheetUsesAllowedList() {
        let vm = FilterEditorView.ViewModel(mode: .add(.allow), appManager: appManager)
        XCTAssertEqual(vm.siriTipIntent?.list, .allow)
    }

    func test_siriTipIntent_nilForLanguageSheet() {
        let vm = FilterEditorView.ViewModel(mode: .add(.denyLanguage), appManager: appManager)
        XCTAssertNil(vm.siriTipIntent)
    }

    // MARK: isInvalidRegex tests

    func test_isInvalidRegex_falseWhenNotRegexMatching() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .contains
        vm.filterText = "[unclosed"
        XCTAssertFalse(vm.isInvalidRegex, "isInvalidRegex should be false when matching is not .regex")
    }

    func test_isInvalidRegex_falseWhenEmpty() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .regex
        vm.filterText = ""
        XCTAssertFalse(vm.isInvalidRegex, "isInvalidRegex should be false when filterText is empty")
    }

    func test_isInvalidRegex_trueForInvalidPattern() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .regex
        vm.filterText = "[unclosed"
        XCTAssertTrue(vm.isInvalidRegex, "isInvalidRegex should be true for invalid regex pattern")
    }

    func test_isInvalidRegex_falseForValidPattern() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .regex
        vm.filterText = #"\d{5}"#
        XCTAssertFalse(vm.isInvalidRegex, "isInvalidRegex should be false for valid regex pattern")
    }

    // MARK: regexTestResult tests

    func test_regexTestResult_emptyWhenNotRegex() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .contains
        vm.filterText = #"\d+"#
        vm.regexTestText = "123"
        XCTAssertEqual(vm.regexTestResult, .empty, "regexTestResult should be .empty when matching is not .regex")
    }

    func test_regexTestResult_emptyWhenTestTextEmpty() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .regex
        vm.filterText = #"\d+"#
        vm.regexTestText = ""
        XCTAssertEqual(vm.regexTestResult, .empty, "regexTestResult should be .empty when regexTestText is empty")
    }

    func test_regexTestResult_invalidPatternForBadRegex() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .regex
        vm.filterText = "[unclosed"
        vm.regexTestText = "hello"
        XCTAssertEqual(vm.regexTestResult, .invalidPattern, "regexTestResult should be .invalidPattern for bad regex")
    }

    func test_regexTestResult_matchWhenPatternMatches() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .regex
        vm.filterText = #"\d{5}"#
        vm.regexTestText = "code 12345"
        XCTAssertEqual(vm.regexTestResult, .match, "regexTestResult should be .match when pattern matches test text")
    }

    func test_regexTestResult_noMatchWhenPatternDoesNotMatch() {
        let vm = makeViewModel()
        vm.selectedFilterMatching = .regex
        vm.filterText = #"\d{5}"#
        vm.regexTestText = "hello world"
        XCTAssertEqual(vm.regexTestResult, .noMatch, "regexTestResult should be .noMatch when pattern does not match test text")
    }

    // MARK: Edit mode tests

    private func makeFilter(text: String = "Pharmacy",
                            matching: FilterMatching = .contains) -> Filter {
        let persistenceManager = self.appManager.persistenceManager as! mock_PersistenceManager
        let filter = Filter(context: persistenceManager.context)
        filter.uuid = UUID()
        filter.text = text
        filter.filterType = .deny
        filter.messageFolder = .promotion
        filter.filterTarget = .sender
        filter.filterMatching = matching
        filter.filterCase = .caseSensitive
        return filter
    }

    func test_edit_prefillsFromFilter() {
        let filter = self.makeFilter()
        let vm = FilterEditorView.ViewModel(mode: .edit(filter), appManager: appManager)
        XCTAssertTrue(vm.isEditing)
        XCTAssertEqual(vm.filterText, "Pharmacy")
        XCTAssertEqual(vm.selectedMessageFolder, .promotion)
        XCTAssertEqual(vm.selectedFilterTarget, .sender)
        XCTAssertEqual(vm.selectedFilterMatching, .contains)
        XCTAssertEqual(vm.selectedFilterCase, .caseSensitive)
        XCTAssertTrue(vm.isExpanded)
        XCTAssertNil(vm.siriTipIntent)
        XCTAssertEqual(vm.title, "addFilter_editFilter_deny"~)
        XCTAssertEqual(vm.confirmTitle, "addFilter_save"~)
    }

    func test_edit_canConfirmOnlyAfterAChange() {
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), appManager: appManager)
        XCTAssertFalse(vm.canConfirm)
        vm.selectedFilterTarget = .body
        XCTAssertTrue(vm.canConfirm)
        vm.selectedFilterTarget = .sender
        XCTAssertFalse(vm.canConfirm)
    }

    func test_edit_duplicateCheckExcludesTheEditedFilter() {
        let filter = self.makeFilter()
        let persistenceManager = self.appManager.persistenceManager as! mock_PersistenceManager
        var excluded: Filter?
        persistenceManager.isDuplicateFilterClosure = { _, _, _, _, excludedFilter in
            excluded = excludedFilter
            return false
        }
        let vm = FilterEditorView.ViewModel(mode: .edit(filter), appManager: appManager)
        vm.filterText = "PHARMACY"
        XCTAssertFalse(vm.isDuplicateFilter)
        XCTAssertEqual(excluded, filter)
    }

    func test_edit_duplicateOfAnotherFilterBlocksSave() {
        let persistenceManager = self.appManager.persistenceManager as! mock_PersistenceManager
        persistenceManager.isDuplicateFilterClosure = { _, _, _, _, _ in return true }
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), appManager: appManager)
        vm.filterText = "Adid"
        XCTAssertTrue(vm.isDuplicateFilter)
        XCTAssertFalse(vm.canConfirm)
    }

    func test_edit_confirmSavesEveryFieldOnceAndCallsBack() {
        let filter = self.makeFilter()
        let persistenceManager = self.appManager.persistenceManager as! mock_PersistenceManager
        let flowManager = self.appManager.flowManager as! mock_FlowManager
        var saved: (String, MessageFolder, FilterTarget, FilterMatching, FilterCase)?
        persistenceManager.updateFilterClosure = { _, text, folder, target, matching, filterCase in
            saved = (text, folder, target, matching, filterCase)
            return true
        }
        var savedFilter: Filter?
        let vm = FilterEditorView.ViewModel(mode: .edit(filter), onSaved: { savedFilter = $0 }, appManager: appManager)
        vm.filterText = "Pharm"
        vm.selectedMessageFolder = .junk
        vm.selectedFilterTarget = .body
        vm.selectedFilterMatching = .exact
        vm.selectedFilterCase = .caseInsensitive

        let shouldClose = vm.confirm()

        XCTAssertTrue(shouldClose)
        XCTAssertEqual(persistenceManager.updateFilterCounter, 1)
        XCTAssertEqual(saved?.0, "Pharm")
        XCTAssertEqual(saved?.1, .junk)
        XCTAssertEqual(saved?.2, .body)
        XCTAssertEqual(saved?.3, .exact)
        XCTAssertEqual(saved?.4, .caseInsensitive)
        XCTAssertEqual(savedFilter, filter)
        XCTAssertEqual(persistenceManager.addFilterCounter, 0)
        XCTAssertEqual(flowManager.offerStayReachableCounter, 0)
    }

    func test_edit_failedSaveStaysOpen() {
        let persistenceManager = self.appManager.persistenceManager as! mock_PersistenceManager
        persistenceManager.updateFilterClosure = { _, _, _, _, _, _ in return false }
        var didCallBack = false
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), onSaved: { _ in didCallBack = true }, appManager: appManager)
        vm.selectedFilterTarget = .body

        XCTAssertFalse(vm.confirm())
        XCTAssertFalse(didCallBack)
    }

    func test_edit_matchingOptionsLeaveOutRegex() {
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), appManager: appManager)
        XCTAssertTrue(vm.showsMatchingPicker)
        XCTAssertEqual(vm.matchingOptions, [.contains, .exact])
    }

    func test_edit_regexFilterHidesMatchingPicker() {
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter(text: "[0-9]+", matching: .regex)), appManager: appManager)
        XCTAssertFalse(vm.showsMatchingPicker)
    }

    func test_add_offersAllMatchingOptions() {
        let vm = self.makeViewModel()
        XCTAssertFalse(vm.isEditing)
        XCTAssertTrue(vm.showsMatchingPicker)
        XCTAssertEqual(vm.matchingOptions, FilterMatching.allCases)
        XCTAssertEqual(vm.confirmTitle, "addFilter_add"~)
    }
}
