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
    func `The headline counts the active languages`() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.activeLanguagesCount == 2)
        #expect(viewModel.headline == String.localizedStringWithFormat("autoFilter_languagesOn"~, 2))
    }

    @Test
    func `The badge shows the number of active languages`() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        let title = viewModel.badgeTitle
        #expect(title.number == String.localizedStringWithFormat("%ld", 2))
        #expect(title.text == viewModel.headline)
    }

    @Test
    func `The badge shows no number when every language is off`() {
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
    func `The footer adds up the rules of the active languages`() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.footer == String.localizedStringWithFormat("autoFilter_rulesFromLanguages"~, 1215, 2))
    }

    @Test
    func `The footer asks to turn on a language when none is on`() {
        // Prepare
        self.filterListManager.isFilterListActiveClosure = { _ in false }

        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.activeLanguagesCount == 0)
        #expect(viewModel.footer == "autoFilter_turnOnHint"~)
    }

    @Test
    func `The footer ends with the last update`() {
        // Prepare
        let lastUpdated = Date(timeIntervalSince1970: 1_800_000_000)
        self.filterListManager.filterListsLastUpdatedClosure = { lastUpdated }

        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.footer.hasSuffix(". " + lastUpdated.lastUpdatedText))
    }

    @Test
    func `Turning off a language updates the count and the footer`() {
        // Prepare
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Act
        viewModel.setLanguage(at: 1, isOn: false)

        // Verify
        #expect(self.filterListManager.setFilterListActiveCounter == 1)
        #expect(viewModel.activeLanguagesCount == 1)
        #expect(viewModel.footer == String.localizedStringWithFormat("autoFilter_rulesFromLanguages"~, 833, 1))
    }

    @Test
    func `A rule count shows only for downloaded lists`() {
        // Act
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.ruleCountTexts[.hebrew] == String.localizedStringWithFormat("autoFilter_ruleCount"~, 382))
        #expect(viewModel.ruleCountTexts[.english] == String.localizedStringWithFormat("autoFilter_ruleCount"~, 833))
        #expect(viewModel.ruleCountTexts[.arabic] == nil)
    }

    @Test
    func `A language's own name is hidden when it repeats the translated one`() {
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

    @Test(arguments: [
        (NetworkStatus.offline, false),
        (NetworkStatus.online, true)
    ])
    func `The spinner shows until the connection is known`(firstStatus: NetworkStatus, isLoadingAfterwards: Bool) {
        // Prepare
        let networkSyncManager = mock_NetworkSyncManager()
        networkSyncManager.networkStatusClosure = { .unknown }
        self.appManager.networkSyncManager = networkSyncManager
        self.filterListManager.filterListLanguagesClosure = { [] }
        let viewModel = FilterListLanguagesView.ViewModel(appManager: self.appManager)
        viewModel.startIfNeeded()
        let isLoadingWhileUnknown = viewModel.isLoading

        // Act
        NotificationCenter.default.post(name: .networkStatusChange, object: firstStatus)

        // Verify
        #expect(isLoadingWhileUnknown)
        #expect(viewModel.isLoading == isLoadingAfterwards)
    }

    @Test(arguments: [true, false])
    func `Loading ends once back online, whether or not the lists arrive`(didArrive: Bool) async {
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
        viewModel.startIfNeeded()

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
    func `A language found in search is revealed`() {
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
    func `A language that is not listed is not revealed`() {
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
