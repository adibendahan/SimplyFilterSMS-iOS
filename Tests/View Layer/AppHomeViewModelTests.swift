//
//  AppHomeViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
@testable import Simply_Filter_SMS

@MainActor
final class AppHomeViewModelTests {

    private var appManager = mock_AppManager()
    private var defaultsManager = mock_DefaultsManager()
    private var networkSyncManager = mock_NetworkSyncManager()

    //MARK: Test Lifecycle
    init() {
        self.appManager = mock_AppManager()
        self.defaultsManager = mock_DefaultsManager()
        self.networkSyncManager = mock_NetworkSyncManager()
        self.appManager.defaultsManager = self.defaultsManager
        self.appManager.networkSyncManager = self.networkSyncManager
        self.defaultsManager.isAppFirstRunClosure = { false }
        self.defaultsManager.lastSeenWhatsNewVersionClosure = { currentWhatsNewVersion }
        self.appManager.flowManager = FlowManager(defaultsManager: self.defaultsManager,
                                                  networkSyncManager: self.networkSyncManager,
                                                  filterListManager: self.appManager.filterListManager)
    }

    //MARK: Tests
    @Test
    func `A nudge waits until the open sheet closes`() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .online }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()
        testSubject.sheetScreen = .about

        // Act
        self.appManager.flowManager.requestToast(.tipPromotion)
        let titleWhileSheetOpen = testSubject.overlayWindow.toastViewModel.title
        testSubject.sheetScreen = nil

        // Verify
        #expect(titleWhileSheetOpen != ToastView.Toast.tipPromotion.title)
        #expect(testSubject.overlayWindow.toastViewModel.title == ToastView.Toast.tipPromotion.title)
    }

    @Test
    func `Turning on a smart filter offers Stay Reachable`() {
        // Prepare
        let flowManager = mock_FlowManager()
        let smartFilterManager = mock_SmartFilterManager()
        smartFilterManager.smartFilterTypesClosure = { [.links] }
        self.appManager.flowManager = flowManager
        self.appManager.smartFilterManager = smartFilterManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()
        flowManager.resetCounters()

        // Act
        testSubject.setRule(at: 0, isOn: true)

        // Verify
        #expect(flowManager.offerStayReachableCounter == 1)
    }

    @Test
    func `Turning off a smart filter does not offer Stay Reachable`() {
        // Prepare
        let flowManager = mock_FlowManager()
        let smartFilterManager = mock_SmartFilterManager()
        smartFilterManager.smartFilterTypesClosure = { [.links] }
        self.appManager.flowManager = flowManager
        self.appManager.smartFilterManager = smartFilterManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()
        flowManager.resetCounters()

        // Act
        testSubject.setRule(at: 0, isOn: false)

        // Verify
        #expect(flowManager.offerStayReachableCounter == 0)
    }

    @Test
    func `A result shows at once over an open sheet`() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .online }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()
        testSubject.sheetScreen = .about

        // Act
        self.appManager.flowManager.requestToast(.filtersImported(added: 1, skipped: 0))

        // Verify
        #expect(testSubject.overlayWindow.toastViewModel.title == ToastView.Toast.filtersImported(added: 1, skipped: 0).title)
    }

    @Test
    func `A requested screen opens as a sheet`() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .online }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        self.appManager.flowManager.requestScreen(.tipJar)

        // Verify
        #expect(testSubject.sheetScreen == .tipJar)
    }

    @Test
    func `Opening offline shows no toast if it was dismissed within the hour`() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .offline }
        self.defaultsManager.lastOfflineToastDismissClosure = { Date().addingTimeInterval(-10 * 60) }

        // Act
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Verify
        withExtendedLifetime(testSubject) {
            #expect(!self.appManager.flowManager.isToastShowing)
        }
    }

    @Test
    func `Opening offline shows the toast again an hour after it was dismissed`() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .offline }
        self.defaultsManager.lastOfflineToastDismissClosure = { Date().addingTimeInterval(-61 * 60) }

        // Act
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Verify
        withExtendedLifetime(testSubject) {
            #expect(self.appManager.flowManager.isToastShowing)
        }
    }

    @Test(arguments: [
        ("simplyfiltersms://tip-jar", Screen.tipJar),
        ("simplyfiltersms://test-filters", .filterTester),
        ("simplyfiltersms://unknown", nil),
        ("https://tip-jar", nil)
    ])
    func `Links open only known screens`(link: String, expectedScreen: Screen?) throws {
        // Prepare
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.handleDeepLink(url: try #require(URL(string: link)))

        // Verify
        #expect(testSubject.sheetScreen == expectedScreen)
    }

    @Test
    func `A link replaces the open sheet`() async throws {
        // Prepare
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()
        testSubject.requestSheet(.about)

        // Act
        testSubject.handleDeepLink(url: try #require(URL(string: "simplyfiltersms://tip-jar")))
        let sheetWhileReplacing = testSubject.sheetScreen
        let didCompleteSheet = testSubject.completeInterruptedSheet()
        let didPresent = await waitUntil { testSubject.sheetScreen == .tipJar }

        // Verify
        #expect(sheetWhileReplacing == nil)
        #expect(didCompleteSheet)
        #expect(didPresent)
    }

    @Test
    func `Opening a filters file shows its preview, then the result`() {
        // Prepare
        let filterTransferManager = self.useImportFile(candidates: [self.makeCandidate()])
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.handleDeepLink(url: self.importFileURL)
        let openedSheet = testSubject.sheetScreen
        filterTransferManager.lastImportResult = FilterTransferResult(added: 1, duplicateCount: 0, invalidCount: 0)
        testSubject.sheetScreen = nil

        // Verify
        #expect(openedSheet == .filterImport)
        #expect(testSubject.overlayWindow.toastViewModel.title == ToastView.Toast.filtersImported(added: 1, skipped: 0).title)
        #expect(filterTransferManager.pendingPreview == .empty)
    }

    @Test
    func `Opening a file without filters shows an alert`() {
        // Prepare
        _ = self.useImportFile(candidates: [])
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.handleDeepLink(url: self.importFileURL)

        // Verify
        #expect(testSubject.showNothingToImportAlert)
        #expect(testSubject.sheetScreen == nil)
    }

    @Test
    func `Opening a file that cannot be read says the import failed`() {
        // Prepare
        let filterTransferManager = self.useImportFile(candidates: [])
        filterTransferManager.readFileClosure = { _ in throw CocoaError(.fileReadNoPermission) }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.handleDeepLink(url: self.importFileURL)

        // Verify
        #expect(testSubject.overlayWindow.toastViewModel.title == ToastView.Toast.filterImportFailed.title)
        #expect(testSubject.sheetScreen == nil)
    }

    @Test
    func `Picking a file reports failures but not cancelling`() {
        // Prepare
        let flowManager = mock_FlowManager()
        self.appManager.flowManager = flowManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.handlePickedFiles(.failure(CocoaError(.userCancelled)))
        let toastsAfterCancelling = flowManager.requestToastCounter
        testSubject.handlePickedFiles(.failure(CocoaError(.fileReadUnknown)))
        testSubject.handlePickedFiles(.success([]))

        // Verify
        #expect(toastsAfterCancelling == 0)
        #expect(flowManager.requestToastCounter == 2)
    }

    @Test
    func `A search result opens its screen at the item`() {
        // Prepare
        let searchManager = mock_SearchManager()
        var focuses: [SearchFocus] = []
        searchManager.setPendingFocusClosure = { focuses.append($0) }
        self.appManager.searchManager = searchManager
        let filter = Filter(context: mock_PersistenceManager().context)
        let filterID = UUID()
        filter.uuid = filterID
        filter.filterType = .allow
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.openSearchResult(.filter(filter))
        let filterScreen = testSubject.searchPushRequest
        testSubject.openSearchResult(.aiLanguage(.hebrew))
        let languageScreen = testSubject.searchPushRequest
        testSubject.openSearchResult(.help(.privacy))

        // Verify
        #expect(filterScreen == .allowFilters)
        #expect(languageScreen == .filterLists)
        #expect(testSubject.sheetScreen == .help)
        #expect(focuses == [.filter(filterID), .aiLanguage(.hebrew), .help(.privacy)])
    }

    @Test
    func `A smart filter found in search is revealed on Home`() {
        // Prepare
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.openSearchResult(.smartFilter(.links))

        // Verify
        #expect(testSubject.revealedSmartFilter == .links)
        #expect(testSubject.searchPushRequest == nil)
    }

    @Test(arguments: [
        ([], "autoFilter_countryAllowlist_empty"~),
        (["+44"], CallingCodeEntry.byCallingCode["+44"]?.summaryName ?? ""),
        (["+44", "+972", "+1"], "\(CallingCodeEntry.byCallingCode["+1"]?.summaryName ?? "") + 2 \("general_more"~)")
    ])
    func `The countries summary names the selected countries`(codes: [String], expectedSummary: String) {
        // Prepare
        let smartFilterManager = mock_SmartFilterManager()
        smartFilterManager.selectedCountriesClosure = { _ in return codes }
        self.appManager.smartFilterManager = smartFilterManager

        // Act
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Verify
        #expect(testSubject.selectedCountriesSummary == expectedSummary)
    }

    @Test
    func `Saving a filter updates the counts`() async {
        // Prepare
        let persistenceManager = mock_PersistenceManager()
        self.appManager.persistenceManager = persistenceManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()
        let filter = Filter(context: persistenceManager.context)
        filter.filterType = .deny
        persistenceManager.fetchFilterRecordsClosure = { return [filter] }
        let countBefore = testSubject.activeCount(for: .deny)

        // Act
        NotificationCenter.default.post(name: .filtersStateChanged, object: nil)
        let didRefresh = await waitUntil { testSubject.activeCount(for: .deny) == 1 }

        // Verify
        #expect(countBefore == 0)
        #expect(didRefresh)
        #expect(testSubject.activeCount(for: .allow) == 0)
    }

    @Test
    func `A language saved twice is counted once, and texts are counted one by one`() {
        // Prepare
        let persistenceManager = mock_PersistenceManager()
        self.appManager.persistenceManager = persistenceManager
        let stored: [(FilterType, String)] = [(.denyLanguage, NLLanguage.arabic.filterText),
                                              (.denyLanguage, NLLanguage.arabic.filterText),
                                              (.denyLanguage, NLLanguage.german.filterText),
                                              (.denyLanguage, "$lang:unknown"),
                                              (.deny, "loan"),
                                              (.deny, "loan")]
        let filters = stored.map { type, text in
            let filter = Filter(context: persistenceManager.context)
            filter.filterType = type
            filter.text = text
            return filter
        }
        persistenceManager.fetchFilterRecordsClosure = { return filters }

        // Act
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(testSubject.blockedLanguagesCount == 2)
        #expect(testSubject.activeCount(for: .deny) == 2)
        #expect(testSubject.activeCount(for: .allow) == 0)
    }

    @Test
    func `Going back before the opened screen covers Home releases the search results`() async throws {
        // Prepare
        let searchManager = mock_SearchManager()
        searchManager.sectionsClosure = { query in
            return query.isEmpty ? [] : [SearchResultSection(kind: .list, results: [.list(.deny)])]
        }
        self.appManager.searchManager = searchManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.search.isCoveredByOpenedScreens = true
        testSubject.search.isPresented = true
        testSubject.search.query = "block"
        _ = await waitUntil { !testSubject.search.results.sections.isEmpty }
        let row = try #require(testSubject.search.results.sections.first?.rows.first)
        testSubject.search.results.select(row)
        testSubject.navigationScreen = .denyFilters
        #expect(testSubject.search.isShowingResults)

        // Act
        testSubject.navigationScreen = nil

        // Verify
        #expect(!testSubject.search.isOverlayMounted)
    }

    @Test(arguments: [
        ("", Screen.filterLists),
        ("removedScreen", Screen.filterLists),
        ("help", Screen.filterLists),
        ("denyLanguageFilters", Screen.denyLanguageFilters)
    ])
    func `The sidebar layout opens the last list, or AI Filtering`(lastTag: String, expectedScreen: Screen) {
        // Prepare
        self.defaultsManager.lastSidebarScreen = lastTag
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)

        // Act
        testSubject.restoreSidebarScreen()

        // Verify
        #expect(testSubject.navigationScreen == expectedScreen)
    }

    @Test
    func `The sidebar layout opens the Allow List while Block All Unknown is on`() {
        // Prepare
        let smartFilterManager = mock_SmartFilterManager()
        smartFilterManager.isSmartFilterActiveClosure = { $0 == .allUnknown }
        self.appManager.smartFilterManager = smartFilterManager
        self.defaultsManager.lastSidebarScreen = Screen.communityLists.tag
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)

        // Act
        testSubject.restoreSidebarScreen()

        // Verify
        #expect(testSubject.navigationScreen == .allowFilters)
    }

    @Test
    func `An open list is not replaced by the last one`() {
        // Prepare
        self.defaultsManager.lastSidebarScreen = Screen.communityLists.tag
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.navigationScreen = .denyFilters

        // Act
        testSubject.restoreSidebarScreen()

        // Verify
        #expect(testSubject.navigationScreen == .denyFilters)
    }

    @Test
    func `Every list that opens from Home is remembered once it appears`() {
        // Prepare
        let viewModels: [Screen: BaseViewModel] = [
            .filterLists: FilterListLanguagesView.ViewModel(appManager: self.appManager),
            .communityLists: CommunityListsView.ViewModel(appManager: self.appManager),
            .allowFilters: FiltersView.ViewModel(filterType: .allow, appManager: self.appManager),
            .denyFilters: FiltersView.ViewModel(filterType: .deny, appManager: self.appManager),
            .denyLanguageFilters: BlockedLanguagesView.ViewModel(appManager: self.appManager)
        ]
        #expect(self.defaultsManager.lastSidebarScreen.isEmpty)

        for screen in Screen.allCases where screen.opensFromHomeList {
            // Act
            viewModels[screen]?.startIfNeeded()

            // Verify
            #expect(self.defaultsManager.lastSidebarScreen == screen.tag)
        }
    }

    @Test
    func `Returning Home asks for a review once the app has been used long enough`() {
        // Prepare
        self.defaultsManager.installDateClosure = { return Date().addingTimeInterval(-10 * 24 * 60 * 60) }
        self.defaultsManager.sessionCounterClosure = { return 6 }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)

        // Act
        testSubject.navigationScreen = .denyFilters
        testSubject.navigationScreen = nil

        // Verify
        #expect(testSubject.didRequestReview)
        #expect(self.defaultsManager.didPromptForReviewSetCounter == 1)
    }

    @Test
    func `Returning Home offers the reminder`() async {
        // Prepare
        let schedulingManager = mock_SchedulingManager()
        schedulingManager.shouldShowInactivityNotificationAlertClosure = { return true }
        self.appManager.schedulingManager = schedulingManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.startIfNeeded()

        // Act
        testSubject.navigationScreen = .denyFilters
        testSubject.navigationScreen = nil
        let didAsk = await waitUntil { testSubject.showInactivityNotificationAlert }

        // Verify
        #expect(didAsk)
    }


    //MARK: Private Variables and Helpers
    private let importFileURL = URL(fileURLWithPath: "/filters.sfsfilters")

    private func useImportFile(candidates: [FilterTransferCandidate]) -> mock_FilterTransferManager {
        let filterTransferManager = mock_FilterTransferManager()
        filterTransferManager.isExportFileClosure = { _ in return true }
        filterTransferManager.readFileClosure = { _ in return Data() }
        filterTransferManager.previewImportClosure = { _ in
            return FilterTransferPreview(candidates: candidates, duplicateCount: 0, invalidCount: 0, forceClearTypes: [])
        }
        self.appManager.filterTransferManager = filterTransferManager
        return filterTransferManager
    }

    private func makeCandidate() -> FilterTransferCandidate {
        return FilterTransferCandidate(text: "loan",
                                       type: .deny,
                                       denyFolder: .junk,
                                       filterTarget: .all,
                                       filterMatching: .contains,
                                       filterCase: .caseInsensitive)
    }
}
