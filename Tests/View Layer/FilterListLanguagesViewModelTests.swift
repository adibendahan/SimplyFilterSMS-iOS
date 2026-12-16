//
//  FilterListLanguagesViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
@testable import Simply_Filter_SMS

@MainActor
final class FilterListLanguagesViewModelTests {

    //MARK: Test Lifecycle
    init() {
        self.filterListManager = mock_FilterListManager()
        self.appManager = mock_AppManager()
        self.appManager.filterListManager = self.filterListManager
        self.filterListManager.filterListLanguagesClosure = { [.english, .hebrew, .arabic] }
        self.filterListManager.filterListRuleCountsClosure = { [.english: 833, .hebrew: 382] }
        self.filterListManager.isFilterListActiveClosure = { $0 == .english || $0 == .hebrew }
    }


    //MARK: Tests
    @Test
    func test_headline_countsActiveLanguages() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.activeLanguagesCount == 2)
        #expect(viewModel.headline == String.localizedStringWithFormat("autoFilter_languagesOn"~, 2))
    }

    @Test
    func test_badgeTitle_splitsAroundTheNumber() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        let title = viewModel.badgeTitle
        #expect(title.number == String.localizedStringWithFormat("%ld", 2))
        #expect(title.text == viewModel.headline)
    }

    @Test
    func test_badgeTitle_noLanguages_isOnePart() {
        // Prepare
        self.filterListManager.isFilterListActiveClosure = { _ in false }

        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.badgeTitle.prefix == viewModel.headline)
        #expect(viewModel.badgeTitle.number == "")
        #expect(viewModel.badgeOffTitle == viewModel.headline)
    }

    @Test
    func test_footer_sumsRulesOfActiveLanguages() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.footer == String.localizedStringWithFormat("autoFilter_rulesFromLanguages"~, 1215, 2))
    }

    @Test
    func test_footer_noActiveLanguages_asksToTurnOneOn() {
        // Prepare
        self.filterListManager.isFilterListActiveClosure = { _ in false }

        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.activeLanguagesCount == 0)
        #expect(viewModel.footer == "autoFilter_turnOnHint"~)
    }

    @Test
    func test_footer_endsWithLastUpdated() {
        // Prepare
        let lastUpdated = Date(timeIntervalSince1970: 1_800_000_000)
        self.filterListManager.filterListsLastUpdatedClosure = { lastUpdated }

        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.footer.hasSuffix(". " + lastUpdated.lastUpdatedText))
    }

    @Test
    func test_toggle_updatesHeadlineAndFooter() {
        // Prepare
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Act
        viewModel.languages[1].state = false

        // Verify
        #expect(self.filterListManager.setFilterListActiveCounter == 1)
        #expect(viewModel.activeLanguagesCount == 1)
        #expect(viewModel.footer == String.localizedStringWithFormat("autoFilter_rulesFromLanguages"~, 833, 1))
    }

    @Test
    func test_ruleCountTexts_onlyForDownloadedLists() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.ruleCountTexts[.hebrew] == String.localizedStringWithFormat("autoFilter_ruleCount"~, 382))
        #expect(viewModel.ruleCountTexts[.english] == String.localizedStringWithFormat("autoFilter_ruleCount"~, 833))
        #expect(viewModel.ruleCountTexts[.arabic] == nil)
    }

    @Test
    func test_nativeNames_hiddenWhenSameAsPhoneLanguage() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        let expectedHebrewName: String?
        if NLLanguage.hebrew.nativeName == NLLanguage.hebrew.localizedName {
            expectedHebrewName = nil
        }
        else {
            expectedHebrewName = "עברית"
        }
        #expect(viewModel.nativeNames[.hebrew] == expectedHebrewName)
    }

    @Test(arguments: [true, false])
    func test_backOnline_endsLoadingWhetherOrNotTheListsArrive(didArrive: Bool) async {
        // Prepare
        let networkSyncManager = mock_NetworkSyncManager()
        networkSyncManager.networkStatusClosure = { .offline }
        self.appManager.networkSyncManager = networkSyncManager
        self.filterListManager.filterListLanguagesClosure = { [] }
        self.filterListManager.refreshFilterListsClosure = {
            guard didArrive else { return }
            self.filterListManager.filterListLanguagesClosure = { [.english] }
        }
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)
        viewModel.startMonitoring()

        // Act
        NotificationCenter.default.post(name: .networkStatusChange, object: NetworkStatus.online)
        let isLoadingAfterReconnecting = viewModel.isLoading
        let didEndLoading = await waitUntil(timeout: 2) { !viewModel.isLoading }

        // Verify
        #expect(isLoadingAfterReconnecting)
        #expect(didEndLoading)
        #expect(viewModel.isOnline)
        #expect(self.filterListManager.refreshFilterListsCounter == 1)
        #expect(viewModel.languages.isEmpty == !didArrive)
    }

    @Test
    func test_searchFocus_revealsTheLanguage() {
        // Prepare
        let searchManager = mock_SearchManager()
        searchManager.pendingFocus = .aiLanguage(.hebrew)
        self.appManager.searchManager = searchManager
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Act
        viewModel.revealSearchFocus()

        // Verify
        #expect(viewModel.revealedLanguage == .hebrew)
    }

    @Test
    func test_searchFocus_languageNotListed_revealsNothing() {
        // Prepare
        let searchManager = mock_SearchManager()
        searchManager.pendingFocus = .aiLanguage(.german)
        self.appManager.searchManager = searchManager
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Act
        viewModel.revealSearchFocus()

        // Verify
        #expect(viewModel.revealedLanguage == nil)
    }

    //MARK: Private
    private var filterListManager = mock_FilterListManager()
    private var appManager = mock_AppManager()
}
