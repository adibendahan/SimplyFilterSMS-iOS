//
//  FilterEditorViewModelTests.swift
//  Tests
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class FilterEditorViewModelTests {

    private var appManager = mock_AppManager()

    init() {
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

    @Test
    func `The Siri tip shows until it is dismissed`() {
        let vm = makeViewModel()
        #expect(vm.showsSiriTip)
        #expect(vm.siriTipIntent?.list == .block)
    }

    @Test
    func `A dismissed Siri tip stays hidden`() {
        let vm = makeViewModel()
        vm.showsSiriTip = false
        let defaultsManager = self.appManager.defaultsManager as! mock_DefaultsManager
        #expect(defaultsManager.didDismissAddFilterSiriTip)
        #expect(!makeViewModel().showsSiriTip)
    }

    @Test
    func `The Siri tip for an allow filter adds to the allow list`() {
        let vm = FilterEditorView.ViewModel(mode: .add(.allow), appManager: appManager)
        #expect(vm.siriTipIntent?.list == .allow)
    }

    @Test
    func `There is no Siri tip for a language block`() {
        let vm = FilterEditorView.ViewModel(mode: .add(.denyLanguage), appManager: appManager)
        #expect(vm.siriTipIntent == nil)
    }

    // MARK: Regex tests

    @Test(arguments: [
        (FilterMatching.contains, "[unclosed", false),
        (.regex, "", false),
        (.regex, "[unclosed", true),
        (.regex, #"\d{5}"#, false)
    ])
    func `An invalid regex is detected only when matching by regex`(matching: FilterMatching, text: String, expectedResult: Bool) {
        let vm = makeViewModel()
        vm.selectedFilterMatching = matching
        vm.filterText = text
        #expect(vm.isInvalidRegex == expectedResult)
    }

    @Test(arguments: [
        (FilterMatching.contains, #"\d+"#, "123", FilterEditorView.RegexTestResult.empty),
        (.regex, #"\d+"#, "", .empty),
        (.regex, "[unclosed", "hello", .invalidPattern),
        (.regex, #"\d{5}"#, "code 12345", .match),
        (.regex, #"\d{5}"#, "hello world", .noMatch)
    ])
    func `Testing a regex shows whether it matches`(matching: FilterMatching, text: String, testText: String, expectedResult: FilterEditorView.RegexTestResult) {
        let vm = makeViewModel()
        vm.selectedFilterMatching = matching
        vm.filterText = text
        vm.regexTestText = testText
        #expect(vm.regexTestResult == expectedResult)
    }

    // MARK: Add mode tests

    @Test
    func `A new filter needs valid text`() {
        let vm = makeViewModel()
        let canConfirmEmpty = vm.canConfirm
        vm.filterText = "loan"
        let canConfirmText = vm.canConfirm
        vm.selectedFilterMatching = .regex
        vm.filterText = "[unclosed"
        #expect(!canConfirmEmpty)
        #expect(canConfirmText)
        #expect(!vm.canConfirm)
    }

    @Test
    func `Adding a filter saves the chosen options`() {
        // Prepare
        let filter = self.makeFilter()
        let flowManager = self.appManager.flowManager as! mock_FlowManager
        var saved: (String, FilterType, MessageFolder, FilterTarget, FilterMatching, FilterCase)?
        self.persistenceManager.addFilterClosure = { text, type, folder, target, matching, filterCase in
            saved = (text, type, folder, target, matching, filterCase)
            return filter
        }
        var savedFilter: Filter?
        let vm = FilterEditorView.ViewModel(mode: .add(.deny), onSaved: { savedFilter = $0 }, appManager: self.appManager)
        vm.filterText = "Sale"
        vm.selectedMessageFolder = .promotion
        vm.selectedFilterTarget = .body
        vm.selectedFilterMatching = .exact
        vm.selectedFilterCase = .caseSensitive

        // Act
        let shouldClose = vm.confirm()

        // Verify
        #expect(shouldClose)
        #expect(saved?.0 == "Sale")
        #expect(saved?.1 == .deny)
        #expect(saved?.2 == .promotion)
        #expect(saved?.3 == .body)
        #expect(saved?.4 == .exact)
        #expect(saved?.5 == .caseSensitive)
        #expect(savedFilter == filter)
        #expect(flowManager.offerStayReachableCounter == 1)
    }

    // MARK: Edit mode tests

    @Test
    func `Editing starts with the filter's own values`() {
        // Prepare
        let filter = self.makeFilter()

        // Act
        let vm = FilterEditorView.ViewModel(mode: .edit(filter), appManager: self.appManager)

        // Verify
        #expect(vm.isEditing)
        #expect(vm.filterText == "Pharmacy")
        #expect(vm.selectedMessageFolder == .promotion)
        #expect(vm.selectedFilterTarget == .sender)
        #expect(vm.selectedFilterMatching == .contains)
        #expect(vm.selectedFilterCase == .caseSensitive)
        #expect(vm.isExpanded)
        #expect(vm.siriTipIntent == nil)
        #expect(vm.title == "addFilter_editFilter_deny"~)
        #expect(vm.confirmTitle == "addFilter_save"~)
    }

    @Test
    func `An edit can be saved only after a change`() {
        // Prepare
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), appManager: self.appManager)
        #expect(!vm.canConfirm)

        // Act
        vm.selectedFilterTarget = .body
        let canConfirmAfterChange = vm.canConfirm
        vm.selectedFilterTarget = .sender
        let canConfirmAfterRevert = vm.canConfirm

        // Verify
        #expect(canConfirmAfterChange)
        #expect(!canConfirmAfterRevert)
    }

    @Test
    func `An edited filter is not a duplicate of itself`() {
        // Prepare
        let filter = self.makeFilter()
        var excluded: Filter?
        self.persistenceManager.isDuplicateFilterClosure = { _, _, _, _, excludedFilter in
            excluded = excludedFilter
            return false
        }
        let vm = FilterEditorView.ViewModel(mode: .edit(filter), appManager: self.appManager)

        // Act
        vm.filterText = "PHARMACY"

        // Verify
        #expect(!vm.isDuplicateFilter)
        #expect(excluded == filter)
    }

    @Test
    func `An edit that duplicates another filter cannot be saved`() {
        // Prepare
        self.persistenceManager.isDuplicateFilterClosure = { _, _, _, _, _ in
            return true
        }
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), appManager: self.appManager)

        // Act
        vm.filterText = "Adid"

        // Verify
        #expect(vm.isDuplicateFilter)
        #expect(!vm.canConfirm)
    }

    @Test
    func `Saving an edit saves every field once`() {
        // Prepare
        let filter = self.makeFilter()
        let flowManager = self.appManager.flowManager as! mock_FlowManager
        var saved: (String, MessageFolder, FilterTarget, FilterMatching, FilterCase)?
        self.persistenceManager.updateFilterClosure = { _, text, folder, target, matching, filterCase in
            saved = (text, folder, target, matching, filterCase)
            return true
        }
        var savedFilter: Filter?
        let vm = FilterEditorView.ViewModel(mode: .edit(filter), onSaved: { savedFilter = $0 }, appManager: self.appManager)
        vm.filterText = "Pharm"
        vm.selectedMessageFolder = .junk
        vm.selectedFilterTarget = .body
        vm.selectedFilterMatching = .exact
        vm.selectedFilterCase = .caseInsensitive

        // Act
        let shouldClose = vm.confirm()

        // Verify
        #expect(shouldClose)
        #expect(self.persistenceManager.updateFilterCounter == 1)
        #expect(saved?.0 == "Pharm")
        #expect(saved?.1 == .junk)
        #expect(saved?.2 == .body)
        #expect(saved?.3 == .exact)
        #expect(saved?.4 == .caseInsensitive)
        #expect(savedFilter == filter)
        #expect(self.persistenceManager.addFilterCounter == 0)
        #expect(flowManager.offerStayReachableCounter == 0)
    }

    @Test
    func `A failed save keeps the editor open`() {
        // Prepare
        self.persistenceManager.updateFilterClosure = { _, _, _, _, _, _ in
            return false
        }
        var didCallBack = false
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), onSaved: { _ in didCallBack = true }, appManager: self.appManager)
        vm.selectedFilterTarget = .body

        // Act
        let shouldClose = vm.confirm()

        // Verify
        #expect(!shouldClose)
        #expect(!didCallBack)
    }

    @Test
    func `A text filter cannot be changed into a regex`() {
        // Act
        let vm = FilterEditorView.ViewModel(mode: .edit(self.makeFilter()), appManager: self.appManager)

        // Verify
        #expect(vm.showsMatchingPicker)
        #expect(vm.matchingOptions == [.contains, .exact])
    }

    @Test
    func `A regex filter cannot change its matching`() {
        // Prepare
        let filter = self.makeFilter(text: "[0-9]+", matching: .regex)

        // Act
        let vm = FilterEditorView.ViewModel(mode: .edit(filter), appManager: self.appManager)

        // Verify
        #expect(!vm.showsMatchingPicker)
    }

    @Test
    func `A new filter offers every kind of matching`() {
        // Act
        let vm = self.makeViewModel()

        // Verify
        #expect(!vm.isEditing)
        #expect(vm.showsMatchingPicker)
        #expect(vm.matchingOptions == FilterMatching.allCases)
        #expect(vm.confirmTitle == "addFilter_add"~)
    }

    // MARK: Private Variables and Helpers
    private var persistenceManager: mock_PersistenceManager {
        return self.appManager.persistenceManager as! mock_PersistenceManager
    }

    private func makeFilter(text: String = "Pharmacy",
                            matching: FilterMatching = .contains) -> Filter {
        let filter = Filter(context: self.persistenceManager.context)
        filter.uuid = UUID()
        filter.text = text
        filter.filterType = .deny
        filter.messageFolder = .promotion
        filter.filterTarget = .sender
        filter.filterMatching = matching
        filter.filterCase = .caseSensitive
        return filter
    }
}
