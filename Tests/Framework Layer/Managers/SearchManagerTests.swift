//
//  SearchManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
@testable import Simply_Filter_SMS

@MainActor
final class SearchManagerTests {

    private var persistenceManager = mock_PersistenceManager()
    private var smartFilterManager = mock_SmartFilterManager()
    private var filterListManager = mock_FilterListManager()
    private var defaultsManager = mock_DefaultsManager()
    private var testSubject: SearchManager!

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = mock_PersistenceManager()
        self.smartFilterManager = mock_SmartFilterManager()
        self.filterListManager = mock_FilterListManager()
        self.defaultsManager = mock_DefaultsManager()
        self.testSubject = SearchManager(persistenceManager: self.persistenceManager,
                                         defaultsManager: self.defaultsManager,
                                         smartFilterManager: self.smartFilterManager,
                                         filterListManager: self.filterListManager)
    }


    //MARK: Tests
    @Test
    func `An empty search looks for nothing`() {
        // Act
        let sections = self.testSubject.sections(matching: "   ")

        // Verify
        #expect(sections.isEmpty)
        #expect(self.persistenceManager.fetchFilterRecordsForTypeCounter == 0)
        #expect(self.smartFilterManager.smartFilterTypesGetCounter == 0)
    }

    @Test
    func `Results follow the order of Home`() {
        // Prepare
        let query = "zeta"
        let denyFilter = self.makeFilter(text: "zeta deal", type: .deny)
        let allowFilter = self.makeFilter(text: "ZetaBank", type: .allow)
        self.filterListManager.communityListsClosure = { [self.makeCommunityList(name: "Zeta Scams")] }
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { filterType in
            switch filterType {
            case .deny:
                return [denyFilter]
            case .allow:
                return [allowFilter]
            case .denyLanguage:
                return []
            }
        }

        // Act
        let sections = self.testSubject.sections(matching: query)

        // Verify
        #expect(sections.map(\.kind) == [.communityList, .allowFilter, .denyFilter])
    }

    @Test
    func `Filters are found regardless of letter case and accents`() {
        // Prepare
        let filter = self.makeFilter(text: "Café Promo", type: .deny)
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { $0 == .deny ? [filter] : [] }

        // Act
        let sections = self.testSubject.sections(matching: "cafe promo")

        // Verify
        #expect(sections.map(\.kind) == [.denyFilter])
        #expect(sections.first?.results.count == 1)
    }

    @Test
    func `A blocked language is found by its name`() {
        // Prepare
        let filter = self.makeFilter(text: NLLanguage.russian.filterText, type: .denyLanguage)
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { $0 == .denyLanguage ? [filter] : [] }
        let languageName = NLLanguage.russian.localizedName ?? ""

        // Act
        let sections = self.testSubject.sections(matching: languageName)

        // Verify
        #expect(sections.contains { $0.kind == .languageFilter })
    }

    @Test
    func `A smart filter is found by its title`() {
        // Prepare
        self.smartFilterManager.smartFilterTypesClosure = { SmartFilterType.allCases }

        // Act
        let sections = self.testSubject.sections(matching: SmartFilterType.links.title)
        let smartSection = sections.first { $0.kind == .smartFilter }

        // Verify
        #expect(smartSection?.results.map(\.id) == [SearchResult.smartFilter(.links).id])
    }

    @Test
    func `A list screen is found by its title`() {
        // Act
        let sections = self.testSubject.sections(matching: SearchList.allow.title)
        let listSection = sections.first { $0.kind == .list }

        // Verify
        #expect(listSection?.results.map(\.id) == [SearchResult.list(.allow).id])
    }

    @Test
    func `Every screen indexed in Spotlight leads back to its result`() {
        // Prepare
        let listIDs = SearchList.allCases.map { SearchResult.list($0).id }
        let actionIDs = [SearchResult.action(.testFilters).id, SearchResult.action(.reportMessage).id]

        // Act
        let resolvedIDs = (listIDs + actionIDs).map { self.testSubject.spotlightResult(for: $0)?.id }

        // Verify
        #expect(resolvedIDs == listIDs + actionIDs)
        #expect(self.testSubject.spotlightResult(for: SearchResult.action(.tipJar).id) == nil)
    }

    @Test
    func `Export is found only when there are filters`() {
        // Prepare
        let query = SearchAction.exportFilters.title

        // Act
        let withoutFilters = self.testSubject.sections(matching: query)
        self.persistenceManager.fetchFilterRecordsClosure = { [self.makeFilter(text: "x", type: .deny)] }
        let withFilters = self.testSubject.sections(matching: query)

        // Verify
        let exportID = SearchResult.action(.exportFilters).id
        #expect(!withoutFilters.flatMap(\.results).contains { $0.id == exportID })
        #expect(withFilters.flatMap(\.results).contains { $0.id == exportID })
    }

    @Test
    func `The item to reveal is taken once, only by its own screen`() {
        // Prepare
        self.testSubject.setPendingFocus(.communityList("list-1"))

        // Act
        let filterFocus = self.testSubject.takeFocus(\.filterID)
        let faqFocus = self.testSubject.takeFocus(\.faq)
        let languageFocus = self.testSubject.takeFocus(\.language)
        let listFocus = self.testSubject.takeFocus(\.communityListID)
        let secondListFocus = self.testSubject.takeFocus(\.communityListID)

        // Verify
        #expect(filterFocus == nil)
        #expect(faqFocus == nil)
        #expect(languageFocus == nil)
        #expect(listFocus == "list-1")
        #expect(secondListFocus == nil)
    }


    @Test
    func `Recent searches are newest first, without repeats`() {
        // Act
        self.testSubject.recordSearch("promo")
        self.testSubject.recordSearch("bank")
        self.testSubject.recordSearch("Promo ")

        // Verify
        #expect(self.testSubject.recentQueries == ["Promo", "bank"])
        #expect(self.testSubject.lastQuery == "Promo")
    }

    @Test
    func `Recent searches keep only the newest`() {
        // Act
        for index in 0..<(kSearchHistoryMaxCount + 2) {
            self.testSubject.recordSearch("query \(index)")
        }

        // Verify
        #expect(self.testSubject.recentQueries.count == kSearchHistoryMaxCount)
        #expect(self.testSubject.recentQueries.first == "query \(kSearchHistoryMaxCount + 1)")
    }

    @Test
    func `A new session forgets the last search`() {
        // Prepare
        self.testSubject.recordSearch("promo")

        // Act
        self.testSubject.resetSession()

        // Verify
        #expect(self.testSubject.lastQuery == nil)
        #expect(self.testSubject.recentQueries.isEmpty == !kSearchHistoryKeepsAcrossLaunches)
    }

    @Test
    func `Clearing recent searches forgets them all`() {
        // Prepare
        self.testSubject.recordSearch("promo")

        // Act
        self.testSubject.clearRecentQueries()

        // Verify
        #expect(self.testSubject.recentQueries.isEmpty)
        #expect(self.testSubject.lastQuery == nil)
    }

    @Test
    func `Forgetting the last search keeps the recent ones`() {
        // Prepare
        self.testSubject.recordSearch("promo")

        // Act
        self.testSubject.forgetLastQuery()

        // Verify
        #expect(self.testSubject.lastQuery == nil)
        #expect(self.testSubject.recentQueries == ["promo"])
    }


    @Test
    func `Suggestions never repeat`() {
        // Prepare
        self.defaultsManager.didTipClosure = { true }
        self.smartFilterManager.smartFilterTypesClosure = { SmartFilterType.allCases }

        // Act
        let ids = self.testSubject.suggestions.map(\.id)

        // Verify
        #expect(ids.count == kSearchSuggestionCount)
        #expect(Set(ids).count == ids.count)
    }

    @Test
    func `Suggestions never offer what is already on`() {
        // Prepare
        self.defaultsManager.didTipClosure = { true }
        self.defaultsManager.didOpenStayReachable = true
        self.smartFilterManager.smartFilterTypesClosure = { SmartFilterType.allCases }
        self.smartFilterManager.isSmartFilterActiveClosure = { _ in true }
        let offIDs = SmartFilterType.allCases.map { SearchResult.smartFilter($0).id } + [SearchResult.action(.stayReachable).id]

        // Act
        let drawnIDs = (0..<50).flatMap { _ in self.testSubject.suggestions.map(\.id) }

        // Verify
        #expect(Set(drawnIDs).isDisjoint(with: offIDs))
    }

    @Test
    func `The most useful suggestions come first`() {
        // Prepare
        self.defaultsManager.didTipClosure = { true }
        let highIDs = [SearchResult.action(.testFilters), .action(.stayReachable), .help(.notFiltering)].map(\.id)
        let mediumIDs = [SearchResult.action(.improveAIFiltering), .action(.reportMessage), .help(.siriShortcuts), .help(.allowByCountry)].map(\.id)

        // Act
        let draws = (0..<200).map { _ in self.testSubject.suggestions.map(\.id) }
        let gradeDraws = draws.map { ids in
            return ids.map { highIDs.contains($0) ? 0 : mediumIDs.contains($0) ? 1 : 2 }
        }

        // Verify
        #expect(gradeDraws.contains { Set($0).count > 1 })
        #expect(gradeDraws.allSatisfy { $0 == $0.sorted() })
    }

    @Test
    func `A language is suggested only while none is on`() {
        // Prepare
        self.defaultsManager.didTipClosure = { true }
        self.filterListManager.filterListLanguagesClosure = { [.german, .russian] }
        let languageIDs = [NLLanguage.german, .russian].map { SearchResult.aiLanguage($0).id }

        // Act
        let idsWhileOff = (0..<300).flatMap { _ in self.testSubject.suggestions.map(\.id) }
        self.filterListManager.isFilterListActiveClosure = { $0 == .russian }
        let idsWhileOn = (0..<50).flatMap { _ in self.testSubject.suggestions.map(\.id) }

        // Verify
        #expect(!Set(idsWhileOff).isDisjoint(with: languageIDs))
        #expect(Set(idsWhileOn).isDisjoint(with: languageIDs))
    }

    @Test
    func `A language is found by its own name and its translated name`() {
        // Prepare
        self.filterListManager.filterListLanguagesClosure = { [.german, .russian] }

        for query in ["Deutsch", NLLanguage.german.localizedName ?? ""] {
            // Act
            let sections = self.testSubject.sections(matching: query)
            let languageSection = sections.first { $0.kind == .aiLanguage }

            // Verify
            #expect(languageSection?.results.map(\.id) == [SearchResult.aiLanguage(.german).id])
        }
    }

    @Test
    func `Every result has its own ID and kind`() {
        // Prepare
        let lists = SearchList.allCases.map { SearchResult.list($0) }
        let actions = SearchAction.allCases.map { SearchResult.action($0) }
        let smartFilters = SmartFilterType.allCases.map { SearchResult.smartFilter($0) }
        let faqs = HelpFAQ.allCases.map { SearchResult.help($0) }
        let filters = [FilterType.allow, .deny, .denyLanguage].map { SearchResult.filter(self.makeFilter(text: "x", type: $0)) }

        // Act
        let ids = (lists + actions + smartFilters + faqs + filters).map(\.id)

        // Verify
        #expect(Set(ids).count == ids.count)
        #expect(filters.map(\.kind) == [.allowFilter, .denyFilter, .languageFilter])
    }

    @Test
    func `Every action except import and export has a screen`() {
        // Act
        let actionsWithoutScreen = SearchAction.allCases.filter { $0.screen == nil }

        // Verify
        #expect(actionsWithoutScreen == [.exportFilters, .importFilters])
    }

    @Test
    func `The Tip Jar is suggested last, until the user tips`() {
        // Prepare
        let tipJarID = SearchResult.action(.tipJar).id

        // Act
        self.defaultsManager.didTipClosure = { false }
        let beforeTipping = self.testSubject.suggestions.map(\.id)
        self.defaultsManager.didTipClosure = { true }
        let afterTipping = self.testSubject.suggestions.map(\.id)

        // Verify
        #expect(beforeTipping.last == tipJarID)
        #expect(!afterTipping.contains(tipJarID))
    }


    //MARK: Helpers
    private func makeFilter(text: String, type: FilterType) -> Filter {
        let filter = Filter(context: self.persistenceManager.context)
        filter.uuid = UUID()
        filter.text = text
        filter.filterType = type
        return filter
    }

    private func makeCommunityList(name: String) -> CommunityListItem {
        return CommunityListItem(url: "https://lists.example.com/\(UUID().uuidString).sfsfilters",
                                 name: name,
                                 description: nil,
                                 author: nil,
                                 homepage: nil,
                                 locale: nil,
                                 cacheSection: nil,
                                 isActive: false,
                                 isCurated: false)
    }
}
