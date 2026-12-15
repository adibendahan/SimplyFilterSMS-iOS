//
//  PersistenceManagerTests.swift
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
final class PersistenceManagerTests {
    
    //MARK: Test Lifecycle
    init() {
        NotificationCenter.default.addObserver(self,
                                                selector: #selector(contextSaved(notification:)),
                                                name: NSNotification.Name.NSManagedObjectContextDidSave ,
                                                object: nil )
        
        self.testSubject = PersistenceManager(inMemory: true)
    }
    
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }


    //MARK: Tests
    
    @Test
    func test_fetchFilterRecords() {
        // Prepare
        self.testSubject.addFilter(text: "1", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        self.testSubject.addFilter(text: "2", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        
        // Act
        let filters = self.testSubject.fetchFilterRecords()
        
        // Verify
        #expect(filters.count == 2)
        #expect(filters[1].text == "1")
        #expect(filters[1].filterType == .deny)
        #expect(filters[1].messageFolder == .junk)
        #expect(filters[0].text == "2")
        #expect(filters[0].filterType == .allow)
    }
    
    @Test
    func test_fetchFilterRecordsForType() {
        // Prepare
        self.testSubject.addFilter(text: "1", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        self.testSubject.addFilter(text: "2", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        self.testSubject.addFilter(text: "3", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        
        // Act
        let allowFilters = self.testSubject.fetchFilterRecords(for: .allow)
        let denyFilters = self.testSubject.fetchFilterRecords(for: .deny)
        
        // Verify
        #expect(allowFilters.count == 2)
        #expect(denyFilters.count == 1)
        #expect(denyFilters[0].text == "1")
        #expect(denyFilters[0].filterType == .deny)
        #expect(denyFilters[0].messageFolder == .junk)
        #expect(allowFilters[0].text == "2")
        #expect(allowFilters[0].filterType == .allow)
        #expect(allowFilters[1].text == "3")
        #expect(allowFilters[1].filterType == .allow)
    }
    
    
    @Test
    func test_fetchAutomaticFiltersLanguageRecords() {
        // Prepare
        let lang1 = AutomaticFiltersLanguage(context: self.testSubject.context)
        lang1.lang = NLLanguage.hebrew.rawValue
        lang1.isActive = false
        
        let lang2 = AutomaticFiltersLanguage(context: self.testSubject.context)
        lang2.lang = NLLanguage.english.rawValue
        lang2.isActive = false
        
        // Act
        let languages = self.testSubject.fetchAutomaticFiltersLanguageRecords()
        
        // Verify
        #expect(languages.count == 2)
        #expect(languages[0].lang == NLLanguage.english.rawValue)
        #expect(!languages[0].isActive)
        #expect(languages[1].lang == NLLanguage.hebrew.rawValue)
        #expect(!languages[1].isActive)
    }
    
    @Test
    func test_fetchAutomaticFiltersRuleRecords() {
        // Prepare
        let rule1 = AutomaticFiltersRule(context: self.testSubject.context)
        rule1.ruleId = SmartFilterType.links.rawValue
        rule1.isActive = false
        
        let rule2 = AutomaticFiltersRule(context: self.testSubject.context)
        rule2.ruleId = SmartFilterType.shortSender.rawValue
        rule2.isActive = false

        // Act
        let rules = self.testSubject.fetchAutomaticFiltersRuleRecords()

        // Verify
        #expect(rules.count == 2)
        #expect(rules[0].smartFilterType == .links)
        #expect(rules[1].smartFilterType == .shortSender)
    }
    
    @Test
    func test_fetchFilterListsCacheRecords() {
        // Prepare
        let cacheAge = Date()
        let data = self.filterListsCache(records: [self.record(text: "word")]).encoded

        let existingCache = FilterListsCache(context: self.testSubject.context)
        existingCache.uuid = UUID()
        existingCache.data = data
        existingCache.age = cacheAge

        // Act
        let cache = self.testSubject.fetchFilterListsCacheRecords()

        // Verify
        #expect(cache.count == 1)
        #expect(cache[0].data == data)
        #expect(cache[0].age == cacheAge)
    }
    
    @Test
    func test_fetchAutomaticFiltersLanguageRecord() {
        // Prepare
        let supported = AutomaticFiltersLanguage(context: self.testSubject.context)
        supported.lang = NLLanguage.hebrew.rawValue
        supported.isActive = false
        
        // Act
        let hebrew = self.testSubject.fetchAutomaticFiltersLanguageRecord(for: .hebrew)
        let english = self.testSubject.fetchAutomaticFiltersLanguageRecord(for: .english)
        
        // Verify
        #expect(!(hebrew?.isActive ?? true))
        #expect(hebrew?.lang == NLLanguage.hebrew.rawValue)
        #expect(!(hebrew?.isActive ?? true))
        #expect(english == nil)
    }
    
    @Test
    func test_fetchAutomaticFiltersRuleRecord() {
        // Prepare
        let supported = AutomaticFiltersRule(context: self.testSubject.context)
        supported.ruleId = SmartFilterType.links.rawValue
        supported.isActive = false
        
        // Act
        let links = self.testSubject.fetchAutomaticFiltersRuleRecord(for: .links)
        let shortSender = self.testSubject.fetchAutomaticFiltersRuleRecord(for: .shortSender)
        
        // Verify
        #expect(!(links?.isActive ?? true))
        #expect(links?.ruleId == SmartFilterType.links.rawValue)
        #expect(shortSender == nil)
    }
    
    @Test
    func test_isDuplicateFilter() {
        // Prepare
        let filterName = "filterName"
        var isDuplicateFilter = true
        
        // Act
        isDuplicateFilter = self.testSubject.isDuplicateFilter(text: filterName, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil)
        
        // Verify
        #expect(!isDuplicateFilter)
        
        // Prepare
        self.testSubject.addFilter(text: filterName, type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        
        // Act
        isDuplicateFilter = self.testSubject.isDuplicateFilter(text: filterName, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil)
        
        // Verify
        #expect(isDuplicateFilter)
    }

    @Test
    func test_isDuplicateFilter_ignoresCaseWhenEitherFilterIsCaseInsensitive() {
        // Prepare
        _ = self.testSubject.addFilter(text: "dana", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive)
        _ = self.testSubject.addFilter(text: "Levi", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseSensitive)

        // Verify
        #expect(self.testSubject.isDuplicateFilter(text: "Dana", filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive, excluding: nil))
        #expect(self.testSubject.isDuplicateFilter(text: "DANA", filterTarget: .all, filterMatching: .exact, filterCase: .caseSensitive, excluding: nil))
        #expect(self.testSubject.isDuplicateFilter(text: "levi", filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive, excluding: nil))
        #expect(self.testSubject.isDuplicateFilter(text: "Levi", filterTarget: .all, filterMatching: .exact, filterCase: .caseSensitive, excluding: nil))
        #expect(!self.testSubject.isDuplicateFilter(text: "levi", filterTarget: .all, filterMatching: .exact, filterCase: .caseSensitive, excluding: nil))
        #expect(!self.testSubject.isDuplicateFilter(text: "Dana", filterTarget: .sender, filterMatching: .exact, filterCase: .caseInsensitive, excluding: nil))
        #expect(!self.testSubject.isDuplicateFilter(text: "Dana", filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil))
    }

    @Test
    func test_isDuplicateFilter_regexComparesTheExactPattern() {
        // Prepare
        _ = self.testSubject.addFilter(text: "[A-Z]+", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .regex, filterCase: .caseInsensitive)

        // Verify
        #expect(self.testSubject.isDuplicateFilter(text: "[A-Z]+", filterTarget: .all, filterMatching: .regex, filterCase: .caseSensitive, excluding: nil))
        #expect(!self.testSubject.isDuplicateFilter(text: "[a-z]+", filterTarget: .all, filterMatching: .regex, filterCase: .caseInsensitive, excluding: nil))
    }

    @Test
    func test_isDuplicateFilter_excludingIgnoresOnlyThatFilter() {
        // Prepare
        _ = self.testSubject.addFilter(text: "adid", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive)
        _ = self.testSubject.addFilter(text: "Pharmacy", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive)
        let filter = self.testSubject.fetchFilterRecords().first { $0.text == "adid" }!

        // Verify
        #expect(!self.testSubject.isDuplicateFilter(text: "Adid", filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive, excluding: filter))
        #expect(self.testSubject.isDuplicateFilter(text: "pharmacy", filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive, excluding: filter))
    }

    @Test
    func test_updateFilter_caseAndCapitalizationChangesAreNotDuplicatesOfItself() {
        // Prepare
        _ = self.testSubject.addFilter(text: "Dana", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive)
        let filter = self.testSubject.fetchFilterRecords().first!

        // Act
        let savedCaseSensitive = self.testSubject.updateFilter(filter, text: "Dana", denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseSensitive)
        let savedCaseInsensitive = self.testSubject.updateFilter(filter, text: "Dana", denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive)
        self.testSubject.updateFilter(filter, filterText: "DANA")

        // Verify
        #expect(savedCaseSensitive)
        #expect(savedCaseInsensitive)
        #expect(filter.filterCase == .caseInsensitive)
        #expect(filter.text == "DANA")
    }

    @Test
    func test_updateFilter_changeThatDuplicatesAnotherFilterIsSkipped() {
        // Prepare
        _ = self.testSubject.addFilter(text: "Dana", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseSensitive)
        _ = self.testSubject.addFilter(text: "dana", type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseSensitive)
        let filter = self.testSubject.fetchFilterRecords().first { $0.text == "dana" }!

        // Act
        let saved = self.testSubject.updateFilter(filter, text: "dana", denyFolder: .junk, filterTarget: .all, filterMatching: .exact, filterCase: .caseInsensitive)

        // Verify
        #expect(!saved)
        #expect(filter.filterCase == .caseSensitive)
    }

    @Test
    func test_addFilter_deny() async {
        // Prepare
        let filterName = "filterName"
        self.expectingSaveContext()

        // Execute
        self.testSubject.addFilter(text: filterName, type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        
        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        #expect(self.testSubject.isDuplicateFilter(text: filterName, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil))
    }
    
    @Test
    func test_addFilter_allow() async {
        // Prepare
        let filterName = "filterName"
        self.expectingSaveContext()

        // Act
        self.testSubject.addFilter(text: filterName, type: .allow, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)

        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        #expect(self.testSubject.isDuplicateFilter(text: filterName, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil))
    }
    
    @Test
    func test_deleteFiltersWithOffsets() async {
        // Prepare
        self.testSubject.addFilter(text: "1", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        self.testSubject.addFilter(text: "2", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        self.testSubject.addFilter(text: "3", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        let filters = self.testSubject.fetchFilterRecords()
        let indexSetToDelete = IndexSet(arrayLiteral: 0, 2)
        self.expectingSaveContext()
        
        // Act
        self.testSubject.deleteFilters(withOffsets: indexSetToDelete, in: filters)
        
        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        #expect(self.testSubject.isDuplicateFilter(text: "1", filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil) == false)
        #expect(self.testSubject.isDuplicateFilter(text: "2", filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil) == true)
        #expect(self.testSubject.isDuplicateFilter(text: "3", filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil) == false)
    }
    
    @Test
    func test_deleteFiltersSet() async {
        // Prepare
        self.testSubject.addFilter(text: "1", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        self.testSubject.addFilter(text: "2", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        let filters = self.testSubject.fetchFilterRecords()
        let setToDelete: Set<Filter> = Set(arrayLiteral: filters[0], filters[1])
        self.testSubject.addFilter(text: "3", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        self.expectingSaveContext()
        
        // Act
        self.testSubject.deleteFilters(setToDelete)
        
        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        #expect(self.testSubject.isDuplicateFilter(text: "1", filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil) == false)
        #expect(self.testSubject.isDuplicateFilter(text: "2", filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil) == false)
        #expect(self.testSubject.isDuplicateFilter(text: "3", filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive, excluding: nil) == true)
    }

    
    @Test
    func test_updateFilter_savesEveryField() async {
        // Prepare
        self.testSubject.addFilter(text: "1", type: .deny, denyFolder: .junk, filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        let filter = self.testSubject.fetchFilterRecords().first!
        self.expectingSaveContext()
        
        // Act
        let saved = self.testSubject.updateFilter(filter, text: "2", denyFolder: .promotion, filterTarget: .sender, filterMatching: .exact, filterCase: .caseSensitive)
        
        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        let updatedFilter = self.testSubject.fetchFilterRecords().first!
        #expect(saved)
        #expect(updatedFilter.text == "2")
        #expect(updatedFilter.messageFolder == .promotion)
        #expect(updatedFilter.filterTarget == .sender)
        #expect(updatedFilter.filterMatching == .exact)
        #expect(updatedFilter.filterCase == .caseSensitive)
    }

    @Test
    func test_saveCache_filterLists() async throws {
        // Prepare
        let oldDate = Date(timeIntervalSince1970: 0)
        for _ in 0..<2 {
            let existingCache = FilterListsCache(context: self.testSubject.context)
            existingCache.uuid = UUID()
            existingCache.data = self.filterListsCache(records: [self.record(text: "old")]).encoded
            existingCache.age = oldDate
        }
        let legacyCache = self.insertLegacyCache(age: oldDate)
        let cache = self.filterListsCache(records: [self.record(text: "spam")])

        self.expectingSaveContext()

        // Act
        let saved = self.testSubject.saveCache(cache)

        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        let rows = try self.testSubject.context.fetch(FilterListsCache.fetchRequest())
        let legacyRows = try self.testSubject.context.fetch(AutomaticFiltersCache.fetchRequest())
        #expect(saved)
        #expect(rows.count == 1)
        #expect(rows.first?.uuid != nil)
        #expect(rows.first?.age ?? oldDate > oldDate)
        #expect(self.testSubject.cachedFilterLists() == cache)
        #expect(legacyRows == [legacyCache], "the 3.2 row belongs to 3.2 devices")
        #expect(legacyCache.filtersData == self.legacyFiltersData)
        #expect(legacyCache.age == oldDate)
    }

    @Test
    func test_saveCache_keepsRecordsAsDownloaded() {
        // Prepare
        let cache = self.filterListsCache(records: [self.record(text: "spam"),
                                                    self.record(text: "spam", folder: "inbox"),
                                                    self.record(text: "(unclosed", matching: "regex", caseSensitivity: nil)])

        // Act
        _ = self.testSubject.saveCache(cache)

        // Verify
        #expect(self.testSubject.cachedFilterLists() == cache)
    }

    @Test
    func test_cachedFilterLists_noCache() {
        #expect(self.testSubject.cachedFilterLists() == nil)
    }

    @Test
    func test_cachedFilterLists_onlyLegacyCache_readsItConverted() {
        // Prepare
        _ = self.insertLegacyCache(age: Date())

        // Act
        let cache = self.testSubject.cachedFilterLists()

        // Verify
        #expect(cache == FilterListsSnapshot(legacyEncoded: self.legacyFiltersData))
        #expect(cache?.catalog.lists.map(\.language) == ["en"])
    }

    @Test
    func test_cachedFilterLists_newCacheWinsOverLegacy() {
        // Prepare
        _ = self.insertLegacyCache(age: Date())
        let cache = self.filterListsCache(records: [self.record(text: "spam")])
        _ = self.testSubject.saveCache(cache)

        // Act + Verify
        #expect(self.testSubject.cachedFilterLists() == cache)
    }

    @Test
    func test_cachedFilterListCatalog() {
        // Prepare
        let cache = self.filterListsCache(records: [self.record(text: "spam")])
        _ = self.testSubject.saveCache(cache)

        // Act
        let catalog = self.testSubject.cachedFilterListCatalog()

        // Verify
        #expect(catalog == cache.catalog)
    }

    @Test
    func test_cachedFilterListCatalog_onlyLegacyCache_readsItConverted() {
        // Prepare
        _ = self.insertLegacyCache(age: Date())

        // Act
        let catalog = self.testSubject.cachedFilterListCatalog()

        // Verify
        #expect(catalog?.lists.map(\.language) == ["en"])
    }

    @Test
    func test_touchCache() async {
        // Prepare
        let oldDate = Date(timeIntervalSince1970: 0)
        let cache = self.filterListsCache(records: [self.record(text: "spam")])
        _ = self.testSubject.saveCache(cache)
        let cacheRecord = self.testSubject.fetchFilterListsCacheRecords().first
        cacheRecord?.age = oldDate
        let legacyCache = self.insertLegacyCache(age: oldDate)

        self.expectingSaveContext()

        // Act
        self.testSubject.touchCache()

        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        #expect(cacheRecord?.age ?? oldDate > oldDate)
        #expect(self.testSubject.cachedFilterLists() == cache)
        #expect(legacyCache.age == oldDate, "the 3.2 row belongs to 3.2 devices")
    }

    @Test
    func test_blockableLanguages() {
        // Act
        let allLanguages = self.testSubject.blockableLanguages()

        // Verify
        #expect(allLanguages.count == NLLanguage.allSupportedCases.count)
        let currentLocale = Locale.current.language.languageCode.map { NLLanguage(rawValue: $0.identifier) }
        let isCurrentLocaleSpecial = currentLocale == .english || currentLocale == .hebrew
        if isCurrentLocaleSpecial {
            #expect(allLanguages[0] == .english, "English locale should place English first")
        } else if let current = currentLocale {
            #expect(allLanguages[0] == current, "Non-English/Hebrew locale should appear first")
            #expect(allLanguages[1] == .english, "English should appear second after current locale")
        }

        // Prepare
        self.testSubject.addFilter(text: NLLanguage.english.filterText, type: .denyLanguage, denyFolder: .junk, filterTarget: .body, filterMatching: .contains, filterCase: .caseInsensitive)

        // Act
        let remainingLanguages = self.testSubject.blockableLanguages()

        // Verify
        #expect(remainingLanguages.count == NLLanguage.allSupportedCases.count - 1)
        #expect(!remainingLanguages.contains(.english))
    }

    @Test
    func test_selectedCountries_roundTrip() async {
        // Prepare + Act
        self.expectingSaveContext()
        self.testSubject.setSelectedCountries(["+972", "+1"], for: .countryAllowlist)

        // Verify save happened
        #expect(await self.saveExpectation.wait(timeout: 1))

        // Verify round-trip (order-independent)
        let result = self.testSubject.selectedCountries(for: .countryAllowlist)
        #expect(Set(result) == Set(["+972", "+1"]))
    }

    @Test
    func test_selectedCountries_emptyWhenNoRule() {
        // No rule record exists for countryAllowlist
        let result = self.testSubject.selectedCountries(for: .countryAllowlist)
        #expect(result.isEmpty)
    }

    @Test
    func test_setSelectedCountries_overwritesPrevious() async {
        // Prepare
        self.testSubject.setSelectedCountries(["+972", "+1"], for: .countryAllowlist)

        self.expectingSaveContext()

        // Act
        self.testSubject.setSelectedCountries(["+44"], for: .countryAllowlist)

        // Verify
        #expect(await self.saveExpectation.wait(timeout: 1))
        let result = self.testSubject.selectedCountries(for: .countryAllowlist)
        #expect(result == ["+44"])
    }

    // MARK: Private Variables and Helpers
    private var testSubject: PersistenceManagerProtocol = PersistenceManager(inMemory: true)
    private var saveExpectation = TestExpectation("expectASave")
    private var saveNotificationCompleteHandler: ((Notification)->())?
    private let legacyFiltersData = "eyJmaWx0ZXJfbGlzdHMiOnsiZW4iOnsiYWxsb3dfYm9keSI6WyJ5b3VyIGNvZGUiXSwiYWxsb3dfc2VuZGVyIjpbIkFtYmVyLklUIl0sImRlbnlfYm9keSI6WyJDbGFpbSBub3ciXSwiZGVueV9zZW5kZXIiOlsiU3BhbUNvIl19fX0="

    private func waitForSavedNotification(completeHandler: @escaping ((Notification)->()) ) {
        self.saveNotificationCompleteHandler = completeHandler
    }
    
    private func expectingSaveContext() {
        let expectASave = TestExpectation("expectASave")

        self.saveExpectation = expectASave
        self.waitForSavedNotification { (notification) in
            expectASave.fulfill()
        }
    }
    
    private func record(text: String,
                        folder: String = "junk",
                        matching: String = "contains",
                        caseSensitivity: String? = "insensitive") -> FilterExportRecord {
        return FilterExportRecord(text: text,
                                  type: "deny",
                                  folder: folder,
                                  target: "all",
                                  matching: matching,
                                  caseSensitivity: caseSensitivity)
    }

    private func insertLegacyCache(age: Date) -> AutomaticFiltersCache {
        let legacyCache = AutomaticFiltersCache(context: self.testSubject.context)
        legacyCache.uuid = UUID()
        legacyCache.filtersData = self.legacyFiltersData
        legacyCache.age = age
        return legacyCache
    }

    private func filterListsCache(records: [FilterExportRecord]) -> FilterListsSnapshot {
        let payload = FilterExportPayload(format: FilterExportPayload.formatIdentifier,
                                          version: FilterExportPayload.currentVersion,
                                          exportedAt: Date(timeIntervalSince1970: 1_800_000_000),
                                          appVersion: "3.3.0",
                                          name: "Hebrew",
                                          description: nil,
                                          author: nil,
                                          homepage: nil,
                                          locale: nil,
                                          filters: records,
                                          forceClearBeforeImport: nil)
        let entry = FilterListCatalogEntry(id: "ai-he",
                                           name: "Hebrew",
                                           url: "he.sfsfilters",
                                           language: "he")
        let catalog = FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                                version: FilterListCatalogResponse.currentVersion,
                                                lists: [entry])
        let section = FilterListsCacheSection(url: "https://example.com/he.sfsfilters",
                                              etag: "he-etag",
                                              payload: payload)
        return FilterListsSnapshot(catalogETag: "catalog-etag",
                                catalog: catalog,
                                lists: [section])
    }

    @objc func contextSaved(notification: Notification) {
        self.saveNotificationCompleteHandler?(notification)
    }
}
