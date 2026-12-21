//
//  CommunityListsViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class CommunityListsViewModelTests {

    //MARK: Test Lifecycle
    init() {
        self.filterListManager = mock_FilterListManager()
        self.appManager = mock_AppManager()
        self.appManager.filterListManager = self.filterListManager
        self.filterListManager.communityListsClosure = { [self.curatedList, self.userList] }
    }


    //MARK: Tests
    @Test
    func `Every list is shown with its state`() {
        // Act
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.rowViewModels.map(\.id) == [self.curatedList.url, self.userList.url])
        #expect(viewModel.rowViewModels.map(\.isActive) == [false, true])
    }

    @Test
    func `Lists are split into curated ones and the user's own`() {
        // Act
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.curatedRowViewModels.map(\.id) == [self.curatedList.url])
        #expect(viewModel.userRowViewModels.map(\.id) == [self.userList.url])
    }

    @Test
    func `The headline counts the active lists`() {
        // Act
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.activeListsCount == 1)
        #expect(viewModel.headline == String.localizedStringWithFormat("communityLists_active_count"~, 1))
    }

    @Test
    func `The badge shows the number of active lists`() {
        // Act
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)

        // Verify
        let title = viewModel.badgeTitle
        #expect(title.count == 1)
        #expect(title.text == viewModel.headline)
    }

    @Test
    func `The badge shows the off title when no list is on`() {
        // Prepare
        self.filterListManager.communityListsClosure = { [self.curatedList] }

        // Act
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(viewModel.activeListsCount == 0)
        #expect(viewModel.badgeTitle.text == viewModel.badgeOffTitle)
    }

    @Test
    func `The footer starts with the last update`() {
        // Prepare
        self.filterListManager.filterListsLastUpdatedClosure = { Date() }
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)

        // Act
        let footer = String(viewModel.addedByYouFooter().characters)

        // Verify
        let lastUpdatedFooter = viewModel.lastUpdatedFooter ?? ""
        #expect(!lastUpdatedFooter.isEmpty)
        #expect(footer == lastUpdatedFooter + " " + "communityLists_createList"~ + " · " + "communityLists_submitList"~)
    }

    @Test
    func `Turning on a list is saved`() {
        // Prepare
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)
        var changes: [(String, Bool)] = []
        self.filterListManager.setCommunityListActiveClosure = { communityList, value in
            changes.append((communityList.url, value))
        }

        // Act
        viewModel.rowViewModels[0].updateCommunityList(isActive: true)

        // Verify
        #expect(changes.map(\.0) == [self.curatedList.url])
        #expect(changes.map(\.1) == [true])
    }

    @Test
    func `A refresh keeps the rows of existing lists`() {
        // Prepare
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)
        let curatedRow = viewModel.rowViewModels[0]
        let switchedOn = CommunityListItem(url: self.curatedList.url, name: self.curatedList.name, description: nil, author: nil, homepage: nil,
                                           locale: nil, cacheSection: nil, isActive: true, isCurated: true)
        self.filterListManager.communityListsClosure = { [switchedOn] }

        // Act
        viewModel.refresh()

        // Verify
        #expect(viewModel.rowViewModels[0] === curatedRow)
        #expect(curatedRow.isActive)
        #expect(viewModel.rowViewModels.count == 1)
    }

    @Test
    func `Swiping to delete removes that list`() {
        // Prepare
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)
        var removedURLs: [String] = []
        self.filterListManager.removeCommunityListClosure = { removedURLs.append($0.url) }

        // Act
        viewModel.removeCommunityLists(at: IndexSet([0]))

        // Verify
        #expect(removedURLs == [self.userList.url])
    }

    @Test
    func `Adding a list opens an empty sheet`() {
        // Prepare
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)

        // Act
        viewModel.presentAddCommunityList()

        // Verify
        #expect(viewModel.addCommunityListViewModel != nil)
        #expect(viewModel.addCommunityListViewModel?.previewState == .empty)
    }

    @Test
    func `A new list appears as soon as the sheet starts closing`() {
        // Prepare
        self.filterListManager.communityListsClosure = { [] }
        let viewModel = CommunityListsView.ViewModel(appManager: self.appManager)
        viewModel.presentAddCommunityList()
        self.filterListManager.communityListsClosure = { [self.userList] }

        // Act
        viewModel.addCommunityListViewModel = nil

        // Verify
        #expect(viewModel.userRowViewModels.map(\.id) == [self.userList.url])
    }

    @Test
    func `Entering an address previews its list`() async {
        // Prepare
        let viewModel = self.makeAddListViewModel()
        self.filterListManager.previewCommunityListClosure = { _ in .success(self.previewedList) }

        // Act
        viewModel.urlText = self.previewedList.url
        await self.waitForPreview(viewModel)

        // Verify
        #expect(viewModel.previewState == .loaded(self.previewedList))
        #expect(viewModel.canSubscribe)
    }

    @Test
    func `The preview groups the filters by type`() async {
        // Prepare
        let viewModel = self.makeAddListViewModel()
        let denyLoan = FilterExportRecord(text: "loan", type: "deny", folder: "junk", target: "body", matching: "contains", caseSensitivity: "insensitive")
        let denyPrize = FilterExportRecord(text: "prize", type: "deny", folder: "junk", target: "body", matching: "contains", caseSensitivity: "insensitive")
        let allowBank = FilterExportRecord(text: "MyBank", type: "allow", folder: nil, target: "sender", matching: "exact", caseSensitivity: "insensitive")
        let invalid = FilterExportRecord(text: "   ", type: "deny", folder: "junk", target: "body", matching: "contains", caseSensitivity: "insensitive")
        let payload = FilterExportPayload(format: FilterExportPayload.formatIdentifier,
                                          version: FilterExportPayload.currentVersion,
                                          exportedAt: Date(),
                                          appVersion: "4.0.0",
                                          name: "New",
                                          description: nil,
                                          author: nil,
                                          homepage: nil,
                                          locale: "he-IL",
                                          filters: [denyLoan, allowBank, denyPrize, invalid],
                                          forceClearBeforeImport: nil)
        let section = FilterListsCacheSection(url: self.previewedList.url, etag: nil, payload: payload)
        let listWithFilters = CommunityListItem(url: self.previewedList.url,
                                                name: "New",
                                                description: nil,
                                                author: nil,
                                                homepage: nil,
                                                locale: Locale(identifier: "he-IL"),
                                                cacheSection: section,
                                                isActive: false,
                                                isCurated: false)
        self.filterListManager.previewCommunityListClosure = { _ in .success(listWithFilters) }

        // Act
        viewModel.urlText = listWithFilters.url
        await self.waitForPreview(viewModel)

        // Verify
        #expect(viewModel.isLoaded)
        #expect(viewModel.filterTypes == [.allow, .deny])
        #expect(viewModel.candidates(for: .deny).map(\.text) == ["loan", "prize"])
        #expect(viewModel.candidates(for: .allow).map(\.text) == ["MyBank"])
    }

    @Test
    func `The preview shows why a list was refused`() async {
        // Prepare
        let viewModel = self.makeAddListViewModel()
        self.filterListManager.previewCommunityListClosure = { _ in .failure(.invalidLocale) }

        // Act
        viewModel.urlText = "https://lists.example.com/nolocale.sfsfilters"
        await self.waitForPreview(viewModel)

        // Verify
        #expect(viewModel.previewState == .failed(.invalidLocale))
        #expect(!viewModel.canSubscribe)
    }

    @Test
    func `Clearing the address clears the preview`() async {
        // Prepare
        let viewModel = self.makeAddListViewModel()
        self.filterListManager.previewCommunityListClosure = { _ in .success(self.previewedList) }
        viewModel.urlText = self.previewedList.url
        await self.waitForPreview(viewModel)

        // Act
        viewModel.urlText = "   "

        // Verify
        #expect(viewModel.previewState == .empty)
        #expect(!viewModel.canSubscribe)
    }

    @Test
    func `Subscribing uses the previewed list`() async {
        // Prepare
        let viewModel = self.makeAddListViewModel()
        var subscribedURLs: [String] = []
        self.filterListManager.previewCommunityListClosure = { _ in .success(self.previewedList) }
        self.filterListManager.subscribeCommunityListClosure = { communityList in
            subscribedURLs.append(communityList.url)
            return true
        }
        viewModel.urlText = self.previewedList.url
        await self.waitForPreview(viewModel)

        // Act
        let isSubscribed = await viewModel.subscribe()

        // Verify
        #expect(isSubscribed)
        #expect(subscribedURLs == [self.previewedList.url])
        #expect(!viewModel.didFailToSubscribe)
    }

    @Test
    func `A failed subscription is shown`() async {
        // Prepare
        let viewModel = self.makeAddListViewModel()
        self.filterListManager.previewCommunityListClosure = { _ in .success(self.previewedList) }
        self.filterListManager.subscribeCommunityListClosure = { _ in false }
        viewModel.urlText = self.previewedList.url
        await self.waitForPreview(viewModel)

        // Act
        let isSubscribed = await viewModel.subscribe()

        // Verify
        #expect(!isSubscribed)
        #expect(viewModel.didFailToSubscribe)
    }

    @Test
    func `Subscribing without a preview does nothing`() async {
        // Prepare
        let viewModel = self.makeAddListViewModel()

        // Act
        let isSubscribed = await viewModel.subscribe()

        // Verify
        #expect(!isSubscribed)
        #expect(self.filterListManager.subscribeCommunityListCounter == 0)
    }


    @Test
    func `A list shows a flag only when it has a region`() {
        // Prepare
        let withRegion = self.curatedList
        let withoutRegion = CommunityListItem(url: self.userURL, name: "Mine", description: nil, author: nil, homepage: nil,
                                              locale: Locale(identifier: "he"), cacheSection: nil, isActive: false, isCurated: false)

        // Act
        let regionLabel = withRegion.localeLabel
        let languageLabel = withoutRegion.localeLabel

        // Verify
        #expect(Locale.Region("US").flagEmoji == "🇺🇸")
        #expect(Locale.Region("IL").flagEmoji == "🇮🇱")
        #expect(Locale.Region("419").flagEmoji == nil)
        #expect(regionLabel?.hasPrefix("🇺🇸 ") == true)
        #expect(languageLabel == Locale.current.localizedString(forLanguageCode: "he")?.localizedCapitalized)
        #expect(self.userList.localeLabel == nil)
    }


    //MARK: Private Variables and Helpers
    private var appManager: mock_AppManager!
    private var filterListManager: mock_FilterListManager!

    private let curatedList = CommunityListItem(url: "https://lists.example.com/curated.sfsfilters",
                                                name: "Curated",
                                                description: "Blocks scams",
                                                author: "Jane Doe",
                                                homepage: URL(string: "https://example.com"),
                                                locale: Locale(identifier: "en-US"),
                                                cacheSection: nil,
                                                isActive: false,
                                                isCurated: true)

    private let userURL = "https://lists.example.com/mine.sfsfilters"

    private let userList = CommunityListItem(url: "https://lists.example.com/mine.sfsfilters",
                                             name: "Mine",
                                             description: nil,
                                             author: nil,
                                             homepage: nil,
                                             locale: nil,
                                             cacheSection: nil,
                                             isActive: true,
                                             isCurated: false)

    private let previewedList = CommunityListItem(url: "https://lists.example.com/new.sfsfilters",
                                                  name: "New",
                                                  description: nil,
                                                  author: nil,
                                                  homepage: nil,
                                                  locale: Locale(identifier: "he-IL"),
                                                  cacheSection: nil,
                                                  isActive: false,
                                                  isCurated: false)

    private func makeAddListViewModel() -> AddCommunityListView.ViewModel {
        return AddCommunityListView.ViewModel(previewDelay: .zero, appManager: self.appManager)
    }

    private func waitForPreview(_ viewModel: AddCommunityListView.ViewModel) async {
        for _ in 0..<200 {
            switch viewModel.previewState {
            case .loaded, .failed:
                return
            case .empty, .loading:
                try? await Task.sleep(for: .milliseconds(10))
            }
        }
        Issue.record("preview never finished")
    }
}
