//
//  FilterListManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import CoreData
import NaturalLanguage
@testable import Simply_Filter_SMS

@MainActor
final class FilterListManagerTests {
    
    var persistenceManager = mock_PersistenceManager()
    var filterListService = mock_FilterListService()
    var networkSyncManager = mock_NetworkSyncManager()

    //MARK: Test Lifecycle
    init() {
        self.filterListService = mock_FilterListService()
        self.networkSyncManager = mock_NetworkSyncManager()
        self.testSubject = FilterListManager(persistenceManager: self.persistenceManager,
                                             filterListService: self.filterListService,
                                             networkSyncManager: self.networkSyncManager)
        self.persistenceManager.resetCounters()
        self.filterListService.resetCounters()
        self.filterListsUpdatedCount = 0
        self.filterListsUpdatedEntryType = nil
        self.filterListsUpdatedObserver = NotificationCenter.default.addObserver(forName: .filterListsUpdated, object: nil, queue: nil) { [weak self] notification in
            let entryType = notification.object as? FilterListCatalogEntryType
            MainActor.assumeIsolated {
                self?.filterListsUpdatedCount += 1
                self?.filterListsUpdatedEntryType = entryType
            }
        }
    }
    
    deinit {
        if let observer = self.filterListsUpdatedObserver {
            NotificationCenter.default.removeObserver(observer)
        }

        self.persistenceManager = mock_PersistenceManager()
        self.filterListService = mock_FilterListService()
    }
    
    
    //MARK: Tests
    @Test
    func `AI Filtering is on when a language is on`() {
        // Prepare
        self.persistenceManager.cachedFilterListCatalogClosure = {
            return self.catalog(["he"])
        }
        
        self.persistenceManager.fetchAutomaticFiltersLanguageRecordsClosure = {
            let automaticFiltersLanguage = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguage.lang = NLLanguage.hebrew.rawValue
            automaticFiltersLanguage.isActive = true
            return [automaticFiltersLanguage]
        }
        
        // Act
        let hasActiveFilterListsResult = self.testSubject.hasActiveFilterLists
        
        // Verify
        #expect(hasActiveFilterListsResult)
        #expect(self.persistenceManager.fetchAutomaticFiltersLanguageRecordsCounter == 1)
        #expect(self.persistenceManager.cachedFilterListCatalogCounter == 1)
    }
    
    @Test
    func `AI Filtering is off when every language is off`() {
        // Prepare
        self.persistenceManager.cachedFilterListCatalogClosure = {
            return self.catalog(["he"])
        }
        
        self.persistenceManager.fetchAutomaticFiltersLanguageRecordsClosure = {
            let automaticFiltersLanguage = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguage.lang = NLLanguage.hebrew.rawValue
            automaticFiltersLanguage.isActive = false
            return [automaticFiltersLanguage]
        }
        
        // Act
        let hasActiveFilterListsResult = self.testSubject.hasActiveFilterLists
        
        // Verify
        #expect(!hasActiveFilterListsResult)
        #expect(self.persistenceManager.fetchAutomaticFiltersLanguageRecordsCounter == 1)
        #expect(self.persistenceManager.cachedFilterListCatalogCounter == 1)
    }
    
    @Test
    func `The title names every language that is on`() {
        // Prepare
        self.persistenceManager.cachedFilterListCatalogClosure = {
            return self.catalog(["he", "en"])
        }
        
        self.persistenceManager.fetchAutomaticFiltersLanguageRecordsClosure = {
            let automaticFiltersLanguageHebrew = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguageHebrew.lang = NLLanguage.hebrew.rawValue
            automaticFiltersLanguageHebrew.isActive = true
            let automaticFiltersLanguageEnglish = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguageEnglish.lang = NLLanguage.english.rawValue
            automaticFiltersLanguageEnglish.isActive = true
            return [automaticFiltersLanguageEnglish, automaticFiltersLanguageHebrew]
        }
        
        // Act
        let activeFilterListsTitleResult = self.testSubject.activeFilterListsTitle
        
        // Verify
        #expect(activeFilterListsTitleResult == "\(NLLanguage.english.localizedName!), \(NLLanguage.hebrew.localizedName!)")
        #expect(self.persistenceManager.fetchAutomaticFiltersLanguageRecordsCounter == 1)
        #expect(self.persistenceManager.cachedFilterListCatalogCounter == 1)
    }
    
    @Test
    func `There is no title when every language is off`() {
        // Prepare
        self.persistenceManager.cachedFilterListCatalogClosure = {
            return self.catalog(["he", "en"])
        }
        
        self.persistenceManager.fetchAutomaticFiltersLanguageRecordsClosure = {
            let automaticFiltersLanguageHebrew = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguageHebrew.lang = NLLanguage.hebrew.rawValue
            automaticFiltersLanguageHebrew.isActive = false
            let automaticFiltersLanguageEnglish = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguageEnglish.lang = NLLanguage.english.rawValue
            automaticFiltersLanguageEnglish.isActive = false
            return [automaticFiltersLanguageEnglish, automaticFiltersLanguageHebrew]
        }
        
        // Act
        let activeFilterListsTitleResult = self.testSubject.activeFilterListsTitle
        
        // Verify
        #expect(activeFilterListsTitleResult == nil)
        #expect(self.persistenceManager.fetchAutomaticFiltersLanguageRecordsCounter == 1)
        #expect(self.persistenceManager.cachedFilterListCatalogCounter == 1)
    }
    
    @Test
    func `The last update is the date of the saved lists`() {
        // Prepare
        let expectedCacheAge = Date()
        
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = expectedCacheAge
            
            return [cacheRecord]
        }
        
        
        // Act
        let cacheAgeResult = self.testSubject.filterListsLastUpdated
        
        // Verify
        #expect(expectedCacheAge == cacheAgeResult)
        #expect(self.persistenceManager.fetchFilterListsCacheRecordsCounter == 1)
    }
    
    @Test
    func `The languages come from the saved catalog`() {
        // Prepare
        self.persistenceManager.cachedFilterListCatalogClosure = {
            return self.catalog(["he", "en"])
        }
        
        // Act
        let languagesResult = self.testSubject.filterListLanguages
        
        // Verify
        #expect(Set(languagesResult) == [.hebrew, .english])
        #expect(self.persistenceManager.cachedFilterListCatalogCounter == 1)
    }
    
    @Test
    func `Rules are counted only for downloaded lists`() {
        // Prepare
        let englishSection = self.section("en", etag: "en-1", text: "en")
        let hebrewPayload = FilterExportPayload(format: FilterExportPayload.formatIdentifier,
                                                version: FilterExportPayload.currentVersion,
                                                exportedAt: Date(timeIntervalSince1970: 1_800_000_000),
                                                appVersion: "3.3.0",
                                                name: nil,
                                                description: nil,
                                                author: nil,
                                                homepage: nil,
                                                locale: nil,
                                                filters: self.payload(text: "a").filters + self.payload(text: "b").filters,
                                                forceClearBeforeImport: nil)
        let hebrewSection = FilterListsCacheSection(url: self.section("he", etag: "he-1", text: "he").url,
                                                    etag: "he-1",
                                                    payload: hebrewPayload)
        self.persistenceManager.cachedFilterListsClosure = {
            return FilterListsSnapshot(catalogETag: "catalog-1",
                                       catalog: self.catalog(["he", "en", "fr"]),
                                       lists: [hebrewSection, englishSection])
        }

        // Act
        let ruleCountsResult = self.testSubject.filterListRuleCounts

        // Verify
        #expect(ruleCountsResult == [.hebrew: 2, .english: 1])
    }

    @Test
    func `There are no rule counts before the first download`() {
        // Act
        let ruleCountsResult = self.testSubject.filterListRuleCounts

        // Verify
        #expect(ruleCountsResult == [:])
    }

    @Test
    func `Each language reports its own state`() {
        // Prepare
        self.persistenceManager.ensuredAutomaticFiltersLanguageRecordClosure = { language in
            let automaticFiltersLanguageRecord = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguageRecord.lang = language.rawValue
            automaticFiltersLanguageRecord.isActive = language == .hebrew
            return automaticFiltersLanguageRecord
        }
        
        // Act
        let resultExpectedTrue = self.testSubject.isFilterListActive(for: .hebrew)
        let resultExpectedFalse = self.testSubject.isFilterListActive(for: .english)
        
        // Verify
        #expect(resultExpectedTrue)
        #expect(!resultExpectedFalse)
        #expect(self.persistenceManager.ensuredAutomaticFiltersLanguageRecordCounter == 2)
    }
    
    @Test
    func `Turning a language on and off is saved`() {
        // Prepare
        let automaticFiltersLanguage = AutomaticFiltersLanguage(context: self.persistenceManager.context)
        var requestedLanguages: [NLLanguage] = []
        self.persistenceManager.ensuredAutomaticFiltersLanguageRecordClosure = { language in
            requestedLanguages.append(language)
            return automaticFiltersLanguage
        }

        // Act
        self.testSubject.setFilterListActive(for: .english, value: true)
        let isActiveAfterTurningOn = automaticFiltersLanguage.isActive
        self.testSubject.setFilterListActive(for: .english, value: false)

        // Verify
        #expect(isActiveAfterTurningOn)
        #expect(!automaticFiltersLanguage.isActive)
        #expect(requestedLanguages == [.english, .english])
        #expect(self.persistenceManager.commitContextCounter == 2)
    }

    @Test
    func `A language saved twice is named once`() {
        // Prepare
        self.persistenceManager.cachedFilterListCatalogClosure = { self.catalog(["he"]) }
        self.persistenceManager.fetchAutomaticFiltersLanguageRecordsClosure = {
            var automaticFiltersLanguages: [AutomaticFiltersLanguage] = []
            for _ in 0..<2 {
                let automaticFiltersLanguage = AutomaticFiltersLanguage(context: self.persistenceManager.context)
                automaticFiltersLanguage.lang = NLLanguage.hebrew.rawValue
                automaticFiltersLanguage.isActive = true
                automaticFiltersLanguages.append(automaticFiltersLanguage)
            }
            return automaticFiltersLanguages
        }

        // Act + Verify
        #expect(self.testSubject.activeFilterListsTitle == NLLanguage.hebrew.localizedName)
    }

    @Test
    func `Languages are sorted, without repeats or Community Lists`() {
        // Prepare
        let communityEntry = FilterListCatalogEntry(id: "community",
                                                    name: "Community",
                                                    url: "community.sfsfilters",
                                                    language: "fr",
                                                    type: "curated-community-list",
                                                    locale: "fr-FR")
        let entries = self.catalog(["de", "he", "en", "he"]).lists + [communityEntry]
        self.persistenceManager.cachedFilterListCatalogClosure = {
            FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                      version: FilterListCatalogResponse.currentVersion,
                                      lists: entries)
        }
        let expectedLanguages: [NLLanguage] = [.german, .hebrew, .english]

        // Act + Verify
        #expect(self.testSubject.filterListLanguages == expectedLanguages.sorted(by: NLLanguage.displayOrder))
    }

    @Test
    func `A refresh that fails to save announces nothing`() async {
        // Prepare
        self.persistenceManager.saveCacheResult = false
        self.filterListService.fetchFilterListCatalogClosure = { _ in .modified(self.catalog(["he"]), etag: "catalog-1") }
        self.filterListService.fetchFilterListClosure = { _, _ in .modified(self.payload(text: "he"), etag: "he-1") }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.persistenceManager.saveCacheCounter == 1)
        #expect(self.filterListsUpdatedCount == 0)
    }

    @Test
    func `An unchanged catalog with nothing saved changes nothing`() async {
        // Prepare
        self.filterListService.fetchFilterListCatalogClosure = { _ in .notModified }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.filterListService.fetchFilterListCounter == 0)
        #expect(self.persistenceManager.saveCacheCounter == 0)
        #expect(self.persistenceManager.touchCacheCounter == 0)
    }

    @Test
    func `Repeated and invalid list addresses are skipped`() async {
        // Prepare
        let invalidEntry = FilterListCatalogEntry(id: "invalid", name: "Invalid", url: "http://[", language: "fr")
        let entries = self.catalog(["he", "he"]).lists + [invalidEntry]
        let catalog = FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                                version: FilterListCatalogResponse.currentVersion,
                                                lists: entries)
        var requestedFiles: [String] = []
        self.filterListService.fetchFilterListCatalogClosure = { _ in .modified(catalog, etag: "catalog-1") }
        self.filterListService.fetchFilterListClosure = { url, _ in
            requestedFiles.append(url.lastPathComponent)
            return .modified(self.payload(text: "he"), etag: "he-1")
        }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(invalidEntry.resolvedURL == nil)
        #expect(requestedFiles == ["he.sfsfilters"])
        #expect(self.persistenceManager.saveCacheCounter == 1)
    }

    @Test
    func `Subscribing to a list without a file fails`() async {
        // Prepare
        let communityList = CommunityListItem(url: "https://example.com/list.sfsfilters",
                                              catalogEntry: nil,
                                              cacheSection: nil,
                                              isActive: false)

        // Act
        let isSubscribed = await self.testSubject.subscribeCommunityList(communityList)

        // Verify
        #expect(!isSubscribed)
        #expect(self.persistenceManager.saveCachedListCounter == 0)
        #expect(self.persistenceManager.ensuredCommunityListRecordCounter == 0)
    }

    @Test
    func `Subscribing during a refresh waits for it to finish`() async {
        // Prepare
        let catalogRequestStarted = TestExpectation("catalog request started")
        var releaseCatalogRequest: CheckedContinuation<Void, Never>?
        var events: [String] = []
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            await withCheckedContinuation { continuation in
                releaseCatalogRequest = continuation
                catalogRequestStarted.fulfill()
            }
            return .modified(self.catalog(["he"]), etag: "catalog-1")
        }
        self.filterListService.fetchFilterListClosure = { _, _ in .modified(self.payload(text: "he"), etag: "he-1") }
        self.persistenceManager.saveCacheClosure = { _ in events.append("refreshed") }
        self.persistenceManager.saveCachedListClosure = { _ in
            events.append("subscribed")
            return true
        }
        let cacheSection = FilterListsCacheSection(url: "https://example.com/list.sfsfilters", etag: nil, payload: self.payload(text: "spam"))
        let communityList = CommunityListItem(url: cacheSection.url, catalogEntry: nil, cacheSection: cacheSection, isActive: false)

        // Act
        let refresh = Task { await self.testSubject.refreshFilterLists() }
        #expect(await catalogRequestStarted.wait(timeout: 1))
        Task { releaseCatalogRequest?.resume() }
        let isSubscribed = await self.testSubject.subscribeCommunityList(communityList)
        await refresh.value

        // Verify
        #expect(isSubscribed)
        #expect(events == ["refreshed", "subscribed"])
    }
    
    @Test
    func `The first refresh downloads every list`() async {
        // Prepare
        var catalogETag: String? = "unset"
        var listETags: [String?] = []
        self.filterListService.fetchFilterListCatalogClosure = { etag in
            catalogETag = etag
            return .modified(self.catalog(["he", "en"]), etag: "catalog-1")
        }
        self.filterListService.fetchFilterListClosure = { url, etag in
            listETags.append(etag)
            return .modified(self.payload(text: url.lastPathComponent), etag: "\(url.lastPathComponent)-1")
        }
        var savedCache: FilterListsSnapshot?
        self.persistenceManager.saveCacheClosure = { savedCache = $0 }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(catalogETag == nil)
        #expect(listETags == [nil, nil])
        #expect(savedCache == FilterListsSnapshot(catalogETag: "catalog-1",
                                             catalog: self.catalog(["he", "en"]),
                                             lists: [self.section("he", etag: "he.sfsfilters-1", text: "he.sfsfilters"),
                                                     self.section("en", etag: "en.sfsfilters-1", text: "en.sfsfilters")]))
        #expect(self.filterListsUpdatedCount == 1)
    }

    @Test
    func `Saved lists that cannot be read are downloaded again`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Date()

            return [cacheRecord]
        }
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            return .modified(self.catalog(["he"]), etag: "catalog-1")
        }
        self.filterListService.fetchFilterListClosure = { url, _ in
            return .modified(self.payload(text: url.lastPathComponent), etag: "\(url.lastPathComponent)-1")
        }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.filterListService.fetchFilterListCatalogCounter == 1)
        #expect(self.persistenceManager.saveCacheCounter == 1)
    }

    @Test
    func `A refresh checks for changes even when the lists are recent`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = { self.cache(["he"]) }
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Date()

            return [cacheRecord]
        }
        var catalogETag: String?
        self.filterListService.fetchFilterListCatalogClosure = { etag in
            catalogETag = etag
            return .notModified
        }
        self.filterListService.fetchFilterListClosure = { _, _ in .notModified }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(catalogETag == "catalog-1")
        #expect(self.filterListService.fetchFilterListCounter == 1)
        #expect(self.persistenceManager.saveCacheCounter == 0)
    }

    @Test
    func `A refresh without changes only updates the check date`() async {
        // Prepare
        let cache = self.cache(["he", "en"])
        self.persistenceManager.cachedFilterListsClosure = { cache }
        var catalogETag: String?
        var listETags: [String?] = []
        self.filterListService.fetchFilterListCatalogClosure = { etag in
            catalogETag = etag
            return .notModified
        }
        self.filterListService.fetchFilterListClosure = { _, etag in
            listETags.append(etag)
            return .notModified
        }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(catalogETag == "catalog-1")
        #expect(listETags == ["he-1", "en-1"])
        #expect(self.persistenceManager.saveCacheCounter == 0)
        #expect(self.persistenceManager.touchCacheCounter == 1)
        #expect(self.filterListsUpdatedCount == 0)
    }

    @Test
    func `A refresh replaces only the list that changed`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = { self.cache(["he", "en"]) }
        self.filterListService.fetchFilterListCatalogClosure = { _ in .notModified }
        self.filterListService.fetchFilterListClosure = { url, _ in
            guard url.lastPathComponent == "he.sfsfilters" else { return .notModified }
            let payload = self.payload(text: "new")
            return .modified(payload, etag: "he-2")
        }
        var savedCache: FilterListsSnapshot?
        self.persistenceManager.saveCacheClosure = { savedCache = $0 }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(savedCache?.lists == [self.section("he", etag: "he-2", text: "new"),
                                    self.section("en", etag: "en-1", text: "en")])
        #expect(self.filterListsUpdatedCount == 1)
    }

    @Test
    func `An update to a language that is on is announced as AI Filtering`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = { self.cache(["he", "en"]) }
        self.persistenceManager.fetchAutomaticFiltersLanguageRecordsClosure = {
            let automaticFiltersLanguage = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguage.lang = NLLanguage.hebrew.rawValue
            automaticFiltersLanguage.isActive = true
            return [automaticFiltersLanguage]
        }
        self.filterListService.fetchFilterListCatalogClosure = { _ in .notModified }
        self.filterListService.fetchFilterListClosure = { url, _ in
            guard url.lastPathComponent == "he.sfsfilters" else { return .notModified }
            return .modified(self.payload(text: "new"), etag: "he-2")
        }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.filterListsUpdatedCount == 1)
        #expect(self.filterListsUpdatedEntryType == .aiFilteringLanguage)
    }

    @Test
    func `An update to a language that is off names no list`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = { self.cache(["he", "en"]) }
        self.persistenceManager.fetchAutomaticFiltersLanguageRecordsClosure = {
            let automaticFiltersLanguage = AutomaticFiltersLanguage(context: self.persistenceManager.context)
            automaticFiltersLanguage.lang = NLLanguage.english.rawValue
            automaticFiltersLanguage.isActive = true
            return [automaticFiltersLanguage]
        }
        self.filterListService.fetchFilterListCatalogClosure = { _ in .notModified }
        self.filterListService.fetchFilterListClosure = { url, _ in
            guard url.lastPathComponent == "he.sfsfilters" else { return .notModified }
            return .modified(self.payload(text: "new"), etag: "he-2")
        }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.filterListsUpdatedCount == 1)
        #expect(self.filterListsUpdatedEntryType == nil)
    }

    @Test
    func `A failed list download keeps the saved lists and the check date`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = { self.cache(["he", "en"]) }
        self.filterListService.fetchFilterListCatalogClosure = { _ in .notModified }
        self.filterListService.fetchFilterListClosure = { url, _ in
            guard url.lastPathComponent == "he.sfsfilters" else { return .notModified }
            return nil
        }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.filterListService.fetchFilterListCounter == 2)
        #expect(self.persistenceManager.saveCacheCounter == 0)
        #expect(self.persistenceManager.touchCacheCounter == 0)
    }

    @Test
    func `A failed catalog download changes nothing`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = { self.cache(["he"]) }
        self.filterListService.fetchFilterListCatalogClosure = { _ in nil }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.filterListService.fetchFilterListCounter == 0)
        #expect(self.persistenceManager.saveCacheCounter == 0)
        #expect(self.persistenceManager.touchCacheCounter == 0)
    }

    @Test
    func `A refresh drops lists that left the catalog`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = { self.cache(["he", "en"]) }
        self.filterListService.fetchFilterListCatalogClosure = { _ in .modified(self.catalog(["he"]), etag: "catalog-2") }
        self.filterListService.fetchFilterListClosure = { _, _ in .notModified }
        var savedCache: FilterListsSnapshot?
        self.persistenceManager.saveCacheClosure = { savedCache = $0 }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(savedCache?.lists == [self.section("he", etag: "he-1", text: "he")])
        #expect(self.filterListsUpdatedCount == 1)
    }

    @Test
    func `A new file with the same filters is saved without an announcement`() async {
        // Prepare
        self.persistenceManager.cachedFilterListsClosure = {
            FilterListsSnapshot(catalogETag: "catalog-1",
                             catalog: self.catalog(["he"]),
                             lists: [self.section("he", etag: "he-1", text: "he")])
        }
        self.filterListService.fetchFilterListCatalogClosure = { _ in .notModified }
        self.filterListService.fetchFilterListClosure = { _, _ in .modified(self.payload(text: "he"), etag: "he-2") }

        // Act
        await self.testSubject.refreshFilterLists()

        // Verify
        #expect(self.persistenceManager.saveCacheCounter == 1)
        #expect(self.filterListsUpdatedCount == 0)
    }

    @Test
    func `Two refreshes at once share one download`() async {
        // Prepare
        let firstCatalogRequestStarted = TestExpectation("first catalog request started")
        var releaseFirstCatalogRequest: CheckedContinuation<Void, Never>?
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            let isFirstRequest = self.filterListService.fetchFilterListCatalogCounter == 1
            if isFirstRequest {
                await withCheckedContinuation { continuation in
                    releaseFirstCatalogRequest = continuation
                    firstCatalogRequestStarted.fulfill()
                }
            }
            return .modified(self.catalog(["he"]), etag: "catalog-1")
        }
        self.filterListService.fetchFilterListClosure = { _, _ in .modified(self.payload(text: "he"), etag: "he-1") }

        // Act
        let firstCall = Task {
            await self.testSubject.refreshFilterLists()
        }
        #expect(await firstCatalogRequestStarted.wait(timeout: 1))
        Task {
            releaseFirstCatalogRequest?.resume()
        }
        await self.testSubject.refreshFilterLists()
        await firstCall.value

        // Verify
        #expect(self.filterListService.fetchFilterListCatalogCounter == 1)
        #expect(self.persistenceManager.saveCacheCounter == 1)
    }
    
    @Test
    func `The daily check is skipped when already done today`() {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Date()

            return [cacheRecord]
        }
        self.persistenceManager.cachedFilterListCatalogClosure = { self.catalog(["he"]) }
        self.networkSyncManager.networkStatusClosure = { .online }

        // Act
        self.testSubject.updateFilterListsWhenOnline()

        // Verify
        #expect(self.networkSyncManager.networkStatusGetCounter == 0)
        #expect(self.filterListService.fetchFilterListCatalogCounter == 0)
    }

    @Test
    func `The daily check runs again when the saved catalog is an older version`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Date()

            return [cacheRecord]
        }
        self.persistenceManager.cachedFilterListCatalogClosure = {
            FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                      version: FilterListCatalogResponse.currentVersion - 1,
                                      lists: self.catalog(["he"]).lists)
        }
        self.networkSyncManager.networkStatusClosure = { .online }
        let catalogRequested = TestExpectation("catalog requested")
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            catalogRequested.fulfill()
            return nil
        }

        // Act
        self.testSubject.updateFilterListsWhenOnline()

        // Verify
        #expect(await catalogRequested.wait(timeout: 1))
        #expect(self.filterListService.fetchFilterListCatalogCounter == 1)
    }

    @Test
    func `The daily check runs again when the saved catalog is empty`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Date()

            return [cacheRecord]
        }
        self.persistenceManager.cachedFilterListCatalogClosure = {
            FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                      version: FilterListCatalogResponse.currentVersion,
                                      lists: [])
        }
        self.networkSyncManager.networkStatusClosure = { .online }
        let catalogRequested = TestExpectation("catalog requested")
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            catalogRequested.fulfill()
            return nil
        }

        // Act
        self.testSubject.updateFilterListsWhenOnline()

        // Verify
        #expect(await catalogRequested.wait(timeout: 1))
        #expect(self.filterListService.fetchFilterListCatalogCounter == 1)
    }

    @Test
    func `The daily check runs again when the saved catalog cannot be read`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Date()

            return [cacheRecord]
        }
        self.persistenceManager.cachedFilterListCatalogClosure = { nil }
        self.networkSyncManager.networkStatusClosure = { .online }
        let catalogRequested = TestExpectation("catalog requested")
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            catalogRequested.fulfill()
            return nil
        }

        // Act
        self.testSubject.updateFilterListsWhenOnline()

        // Verify
        #expect(await catalogRequested.wait(timeout: 1))
        #expect(self.filterListService.fetchFilterListCatalogCounter == 1)
    }

    @Test
    func `The daily check runs when not done today`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Calendar.current.date(byAdding: .day, value: -1, to: Date())

            return [cacheRecord]
        }
        self.networkSyncManager.networkStatusClosure = { .online }
        let catalogRequested = TestExpectation("catalog requested")
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            catalogRequested.fulfill()
            return nil
        }

        // Act
        self.testSubject.updateFilterListsWhenOnline()

        // Verify
        #expect(await catalogRequested.wait(timeout: 1))
        #expect(self.filterListService.fetchFilterListCatalogCounter == 1)
    }

    @Test
    func `The daily check waits until the phone is back online`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = { [] }
        self.networkSyncManager.networkStatusClosure = { .offline }
        let catalogRequested = TestExpectation("catalog requested")
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            catalogRequested.fulfill()
            return nil
        }

        // Act
        self.testSubject.updateFilterListsWhenOnline()
        let fetchedWhileOffline = self.filterListService.fetchFilterListCatalogCounter
        NotificationCenter.default.post(name: .networkStatusChange, object: NetworkStatus.offline)
        NotificationCenter.default.post(name: .networkStatusChange, object: NetworkStatus.online)

        // Verify
        #expect(await catalogRequested.wait(timeout: 1))
        #expect(fetchedWhileOffline == 0)
        #expect(self.filterListService.fetchFilterListCatalogCounter == 1)
    }

    @Test
    func `The update counts as finished at once when already done today`() {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = {
            let cacheRecord = FilterListsCache(context: self.persistenceManager.context)
            cacheRecord.uuid = UUID()
            cacheRecord.age = Date()

            return [cacheRecord]
        }
        self.persistenceManager.cachedFilterListCatalogClosure = { self.catalog(["he"]) }
        var didFinish = false

        // Act
        self.testSubject.updateFilterListsWhenOnline()
        self.testSubject.onFilterListsUpdateFinished { didFinish = true }

        // Verify
        #expect(didFinish)
    }

    @Test
    func `The update finishes only after the refresh`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = { [] }
        self.networkSyncManager.networkStatusClosure = { .online }
        var didFinish = false
        var didFinishBeforeFetch = true
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            didFinishBeforeFetch = didFinish
            return nil
        }
        let updateFinished = TestExpectation("updateFinished")

        // Act
        self.testSubject.updateFilterListsWhenOnline()
        self.testSubject.onFilterListsUpdateFinished {
            didFinish = true
            updateFinished.fulfill()
        }

        // Verify
        #expect(await updateFinished.wait(timeout: 1))
        #expect(!didFinishBeforeFetch)
    }

    @Test
    func `The update finishes without a download when offline`() async {
        // Prepare
        self.persistenceManager.fetchFilterListsCacheRecordsClosure = { [] }
        self.networkSyncManager.networkStatusClosure = { .offline }
        let updateFinished = TestExpectation("updateFinished")

        // Act
        self.testSubject.updateFilterListsWhenOnline()
        self.testSubject.onFilterListsUpdateFinished { updateFinished.fulfill() }

        // Verify
        #expect(await updateFinished.wait(timeout: 1))
        #expect(self.filterListService.fetchFilterListCatalogCounter == 0)
    }

    private var testSubject: FilterListManagerProtocol = FilterListManager(persistenceManager: mock_PersistenceManager())
    private var filterListsUpdatedCount = 0
    private var filterListsUpdatedObserver: NSObjectProtocol?
    private var filterListsUpdatedEntryType: FilterListCatalogEntryType?

    private func catalog(_ languages: [String]) -> FilterListCatalogResponse {
        var entries: [FilterListCatalogEntry] = []

        for language in languages {
            let entry = FilterListCatalogEntry(id: "ai-\(language)",
                                               name: language,
                                               url: "\(language).sfsfilters",
                                               language: language)
            entries.append(entry)
        }

        return FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                         version: FilterListCatalogResponse.currentVersion,
                                         lists: entries)
    }

    private func payload(text: String) -> FilterExportPayload {
        return FilterExportPayload(format: FilterExportPayload.formatIdentifier,
                                   version: FilterExportPayload.currentVersion,
                                   exportedAt: Date(timeIntervalSince1970: 1_800_000_000),
                                   appVersion: "3.3.0",
                                   name: nil,
                                   description: nil,
                                   author: nil,
                                   homepage: nil,
                                   locale: nil,
                                   filters: [FilterExportRecord(text: text, type: "deny", folder: "junk", target: "all", matching: "contains", caseSensitivity: "insensitive")],
                                   forceClearBeforeImport: nil)
    }

    private func section(_ language: String, etag: String, text: String) -> FilterListsCacheSection {
        return FilterListsCacheSection(url: URL(string: "\(language).sfsfilters", relativeTo: .filterListCatalogURL)!.absoluteString,
                                       etag: etag,
                                       payload: self.payload(text: text))
    }

    private func cache(_ languages: [String]) -> FilterListsSnapshot {
        return FilterListsSnapshot(catalogETag: "catalog-1",
                                catalog: self.catalog(languages),
                                lists: languages.map({ self.section($0, etag: "\($0)-1", text: $0) }))
    }
}
