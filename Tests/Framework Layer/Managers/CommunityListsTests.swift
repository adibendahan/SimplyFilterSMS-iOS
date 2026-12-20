//
//  CommunityListsTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
import IdentityLookup
@testable import Simply_Filter_SMS

@MainActor
final class CommunityListsTests {

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = PersistenceManager(inMemory: true)
        self.filterListService = mock_FilterListService()
        self.networkSyncManager = mock_NetworkSyncManager()
        self.networkSyncManager.networkStatusClosure = { .online }
        self.filterListManager = FilterListManager(persistenceManager: self.persistenceManager,
                                                   filterListService: self.filterListService,
                                                   networkSyncManager: self.networkSyncManager)
        self.messageEvaluationManager = MessageEvaluationManager(persistenceManager: self.persistenceManager)
        self.catalogEntries = []
        self.listsByURL = [:]
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            let catalog = FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                                    version: FilterListCatalogResponse.currentVersion,
                                                    lists: self.catalogEntries)
            return .modified(catalog, etag: nil)
        }
        self.filterListService.fetchFilterListClosure = { url, _ in
            guard let payload = self.listsByURL[url.absoluteString] else { return nil }
            return .modified(payload, etag: "\(url.lastPathComponent)-1")
        }
    }


    //MARK: Tests
    @Test
    func `A curated list starts off and filters once turned on`() async {
        // Prepare
        self.catalogEntries = [self.curatedEntry]
        self.listsByURL[self.curatedURL] = self.payload(name: "Scam Guard", filters: [self.denyRecord("loan")])

        // Act
        await self.filterListManager.refreshFilterLists()

        // Verify
        let communityLists = self.filterListManager.communityLists
        #expect(communityLists.map(\.url) == [self.curatedURL])
        #expect(communityLists.first?.name == "Scam Guard")
        #expect(communityLists.first?.description == "Blocks scams")
        #expect(communityLists.first?.homepage == URL(string: "https://example.com"))
        #expect(communityLists.first?.isCurated == true)
        #expect(communityLists.first?.isActive == false)
        #expect(communityLists.first?.locale?.identifier == "en-US", "the catalog's locale beats the file's")
        #expect(self.filterListManager.filterListLanguages.isEmpty, "a Community List isn't an AI Filtering language")
        #expect(self.evaluate(body: "fast loan").action == .allow)

        self.filterListManager.setCommunityListActive(self.communityList(self.curatedURL), value: true)
        #expect(self.filterListManager.activeCommunityListsCount == 1)
        #expect(self.evaluate(body: "fast loan").match == .filterList("Scam Guard"))
    }

    @Test
    func `A subscribed list filters messages until it is turned off`() async {
        // Prepare
        await self.filterListManager.refreshFilterLists()
        let allowSender = FilterExportRecord(text: "MyBank", type: "allow", folder: nil, target: "sender", matching: "exact", caseSensitivity: "insensitive")
        self.listsByURL[self.userURL] = self.payload(name: "Mine", filters: [self.denyRecord("loan"), allowSender])

        // Act
        await self.subscribe(self.userURL)

        // Verify
        let blocked = self.evaluate(body: "fast loan")
        #expect(blocked.action == .junk)
        #expect(blocked.match == .filterList("Mine"))
        #expect(self.evaluate(body: "loan approved", sender: "MyBank").action == .allow)
        #expect(self.filterListManager.communityLists.first?.isCurated == false)
        #expect(self.filterListManager.communityLists.first?.locale?.identifier == "he-IL")

        self.filterListManager.setCommunityListActive(self.communityList(self.userURL), value: false)
        #expect(self.evaluate(body: "fast loan").action == .allow)
    }

    @Test
    func `Subscribing saves the previewed file without downloading again`() async {
        // Prepare
        await self.filterListManager.refreshFilterLists()
        let lastUpdated = self.filterListManager.filterListsLastUpdated
        self.listsByURL[self.userURL] = self.payload(filters: [self.denyRecord("loan")])
        self.filterListService.resetCounters()

        // Act
        await self.subscribe(self.userURL)

        // Verify
        #expect(self.filterListService.fetchFilterListCounter == 1, "only the preview downloads the file")
        #expect(self.filterListService.fetchFilterListCatalogCounter == 0)
        #expect(self.filterListManager.filterListsLastUpdated == lastUpdated, "the daily check still runs")
        #expect(self.persistenceManager.cachedFilterLists()?.cacheSection(for: self.userURL)?.etag == "mine.sfsfilters-1")
        #expect(self.evaluate(body: "fast loan").action == .junk)
    }

    @Test
    func `Subscribing fails before the first lists download`() async {
        // Prepare
        self.listsByURL[self.userURL] = self.payload(filters: [self.denyRecord("loan")])
        let preview = await self.filterListManager.previewCommunityList(at: URL(string: self.userURL)!)
        guard case .success(let communityList) = preview else {
            Issue.record("preview failed")
            return
        }

        // Act
        let isSubscribed = await self.filterListManager.subscribeCommunityList(communityList)

        // Verify
        #expect(!isSubscribed)
        #expect(self.filterListManager.communityLists.isEmpty)
        #expect(self.evaluate(body: "fast loan").action == .allow)
    }

    @Test
    func `A refresh updates subscribed lists and drops removed ones`() async {
        // Prepare
        await self.filterListManager.refreshFilterLists()
        self.listsByURL[self.userURL] = self.payload(filters: [self.denyRecord("loan")])
        await self.subscribe(self.userURL)

        // Act
        self.listsByURL[self.userURL] = self.payload(filters: [self.denyRecord("casino")])
        await self.filterListManager.refreshFilterLists()

        // Verify
        #expect(self.evaluate(body: "casino bonus").action == .junk, "a list outside the catalog still refreshes")

        self.filterListManager.removeCommunityList(self.communityList(self.userURL))
        await self.filterListManager.refreshFilterLists()
        #expect(self.filterListManager.communityLists.isEmpty)
        #expect(self.persistenceManager.cachedFilterLists()?.lists.first(where: { $0.url == self.userURL }) == nil)
    }

    @Test
    func `An update to an active Community List is announced as Community Lists`() async {
        // Prepare
        await self.filterListManager.refreshFilterLists()
        self.listsByURL[self.userURL] = self.payload(filters: [self.denyRecord("loan")])
        await self.subscribe(self.userURL)
        let observer = NotificationCenter.default.addObserver(forName: .filterListsUpdated, object: nil, queue: nil) { [weak self] notification in
            let entryType = notification.object as? FilterListCatalogEntryType
            MainActor.assumeIsolated {
                self?.announcedEntryType = entryType
            }
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        // Act
        self.listsByURL[self.userURL] = self.payload(filters: [self.denyRecord("casino")])
        await self.filterListManager.refreshFilterLists()

        // Verify
        #expect(self.announcedEntryType == .curatedCommunityList)
    }

    @Test
    func `Removing a curated list only turns it off`() async {
        // Prepare
        self.catalogEntries = [self.curatedEntry]
        self.listsByURL[self.curatedURL] = self.payload(filters: [self.denyRecord("loan")])
        await self.filterListManager.refreshFilterLists()
        self.filterListManager.setCommunityListActive(self.communityList(self.curatedURL), value: true)

        // Act
        self.filterListManager.removeCommunityList(self.communityList(self.curatedURL))

        // Verify
        #expect(self.filterListManager.communityLists.map(\.isActive) == [false])
    }

    @Test
    func `A curated list that leaves the catalog is removed even when on`() async {
        // Prepare
        self.catalogEntries = [self.curatedEntry]
        self.listsByURL[self.curatedURL] = self.payload(filters: [self.denyRecord("loan")])
        await self.filterListManager.refreshFilterLists()
        self.filterListManager.setCommunityListActive(self.communityList(self.curatedURL), value: true)

        // Act
        self.catalogEntries = []
        await self.filterListManager.refreshFilterLists()

        // Verify
        #expect(self.filterListManager.communityLists.isEmpty)
        #expect(self.persistenceManager.fetchCommunityListRecords().isEmpty)
        #expect(self.evaluate(body: "fast loan").action == .allow)
    }

    @Test
    func `A Community List allow beats an AI Filtering deny`() async {
        // Prepare
        self.catalogEntries = [FilterListCatalogEntry(id: "ai-en", name: "English", url: self.englishURL, language: "en")]
        self.listsByURL[self.englishURL] = self.payload(filters: [self.denyRecord("loan")])
        self.listsByURL[self.userURL] = self.payload(filters: [self.allowRecord("loan")])
        await self.filterListManager.refreshFilterLists()
        self.filterListManager.setFilterListActive(for: .english, value: true)
        #expect(self.evaluate(body: "fast loan").action == .junk)

        // Act
        await self.subscribe(self.userURL)

        // Verify
        #expect(self.evaluate(body: "fast loan").action == .allow, "allow lists run before deny lists, whoever owns them")
    }

    @Test
    func `The user's deny filter beats a Community List allow`() async {
        // Prepare
        await self.filterListManager.refreshFilterLists()
        self.listsByURL[self.userURL] = self.payload(filters: [self.allowRecord("loan")])
        await self.subscribe(self.userURL)
        #expect(self.evaluate(body: "fast loan").action == .allow)

        // Act
        _ = self.persistenceManager.addFilter(text: "loan",
                                              type: .deny,
                                              denyFolder: .junk,
                                              filterTarget: .body,
                                              filterMatching: .contains,
                                              filterCase: .caseInsensitive)

        // Verify
        #expect(self.evaluate(body: "fast loan").action == .junk, "the user's own deny filters run before every list's allow records")
    }

    @Test
    func `AI Filtering matches before Community Lists`() async {
        // Prepare
        self.catalogEntries = [self.curatedEntry,
                               FilterListCatalogEntry(id: "ai-en", name: "English", url: self.englishURL, language: "en")]
        self.listsByURL[self.curatedURL] = self.payload(name: "Scam Guard", filters: [self.denyRecord("loan")])
        self.listsByURL[self.englishURL] = self.payload(filters: [self.denyRecord("loan")])
        await self.filterListManager.refreshFilterLists()

        // Act
        self.filterListManager.setCommunityListActive(self.communityList(self.curatedURL), value: true)
        self.filterListManager.setFilterListActive(for: .english, value: true)

        // Verify
        #expect(self.evaluate(body: "fast loan").match == .filterList(NLLanguage.english.localizedName!))
    }

    @Test
    func `A list name or author too wide for its row is refused`() async {
        // Prepare
        await self.filterListManager.refreshFilterLists()
        let url = URL(string: self.otherURL)!
        let longestName = String(repeating: "n", count: CommunityListItem.maxNameWidth)
        let longestAuthor = String(repeating: "a", count: CommunityListItem.maxAuthorWidth)
        let widestJapaneseName = String(repeating: "日", count: CommunityListItem.maxNameWidth / 2)

        // Act
        self.listsByURL[self.otherURL] = self.payload(name: "  \(longestName)  ", author: longestAuthor, filters: [])
        let atTheLimit = await self.filterListManager.previewCommunityList(at: url)
        self.listsByURL[self.otherURL] = self.payload(name: longestName + "n", filters: [])
        let longName = await self.filterListManager.previewCommunityList(at: url)
        self.listsByURL[self.otherURL] = self.payload(author: longestAuthor + "a", filters: [])
        let longAuthor = await self.filterListManager.previewCommunityList(at: url)
        self.listsByURL[self.otherURL] = self.payload(name: widestJapaneseName, filters: [])
        let japaneseAtTheLimit = await self.filterListManager.previewCommunityList(at: url)
        self.listsByURL[self.otherURL] = self.payload(name: widestJapaneseName + "日", filters: [])
        let wideJapaneseName = await self.filterListManager.previewCommunityList(at: url)

        // Verify
        #expect(atTheLimit.failure == nil)
        #expect(longName.failure == .nameTooLong)
        #expect(longAuthor.failure == .authorTooLong)
        #expect(japaneseAtTheLimit.failure == nil)
        #expect(wideJapaneseName.failure == .nameTooLong)
    }

    @Test
    func `A link is previewed only when its list is valid, new and reachable`() async {
        // Prepare
        await self.filterListManager.refreshFilterLists()
        self.listsByURL[self.userURL] = self.payload(filters: [])
        await self.subscribe(self.userURL)

        // Act
        let httpLink = await self.filterListManager.previewCommunityList(at: URL(string: "http://lists.example.com/a.sfsfilters")!)
        let listed = await self.filterListManager.previewCommunityList(at: URL(string: self.userURL)!)
        let notAList = await self.filterListManager.previewCommunityList(at: URL(string: "https://lists.example.com/page.html")!)
        self.listsByURL[self.curatedURL] = self.payload(name: nil, filters: [])
        let noName = await self.filterListManager.previewCommunityList(at: URL(string: self.curatedURL)!)
        self.listsByURL[self.curatedURL] = self.payload(description: "  ", filters: [])
        let blankDescription = await self.filterListManager.previewCommunityList(at: URL(string: self.curatedURL)!)
        self.listsByURL[self.curatedURL] = self.payload(author: nil, filters: [])
        let noAuthor = await self.filterListManager.previewCommunityList(at: URL(string: self.curatedURL)!)
        self.listsByURL[self.curatedURL] = self.payload(homepage: "http://example.com", filters: [])
        let httpHomepage = await self.filterListManager.previewCommunityList(at: URL(string: self.curatedURL)!)
        self.listsByURL[self.curatedURL] = self.payload(locale: nil, filters: [])
        let noLocale = await self.filterListManager.previewCommunityList(at: URL(string: self.curatedURL)!)
        self.listsByURL[self.otherURL] = self.payload(name: "Fresh", filters: [])
        let valid = await self.filterListManager.previewCommunityList(at: URL(string: self.otherURL)!)
        self.networkSyncManager.networkStatusClosure = { .offline }
        let offline = await self.filterListManager.previewCommunityList(at: URL(string: "https://lists.example.com/b.sfsfilters")!)

        // Verify
        #expect(httpLink.failure == .invalidURL)
        #expect(listed.failure == .alreadySubscribed)
        #expect(notAList.failure == .notAList)
        #expect(noName.failure == .missingName)
        #expect(blankDescription.failure == .missingDescription)
        #expect(noAuthor.failure == .missingAuthor)
        #expect(httpHomepage.failure == .invalidHomepage)
        #expect(noLocale.failure == .invalidLocale)
        let previewed = try? valid.get()
        #expect(previewed?.name == "Fresh")
        #expect(previewed?.author == "Jane Doe")
        #expect(previewed?.locale?.identifier == "he-IL")
        #expect(previewed?.isActive == false)
        #expect(previewed?.isCurated == false)
        #expect(offline.failure == .offline)
    }

    @Test
    func `A curated file without details uses the catalog's`() async {
        // Prepare
        self.catalogEntries = [self.curatedEntry]
        self.listsByURL[self.curatedURL] = self.payload(name: nil, description: nil, author: nil, homepage: nil, locale: nil, filters: [self.denyRecord("loan")])

        // Act
        await self.filterListManager.refreshFilterLists()
        self.filterListManager.setCommunityListActive(self.communityList(self.curatedURL), value: true)

        // Verify
        let communityList = self.filterListManager.communityLists.first
        #expect(communityList?.name == "Scam Guard")
        #expect(communityList?.author == "Scam Guard Team")
        #expect(communityList?.locale?.identifier == "en-US")
        #expect(self.evaluate(body: "fast loan").match == .filterList("Scam Guard"))
    }

    @Test
    func `The catalog's details override the curated file's`() async {
        // Prepare
        self.catalogEntries = [FilterListCatalogEntry(id: "community-scam",
                                                      name: "Our Title",
                                                      url: self.curatedURL,
                                                      language: nil,
                                                      type: FilterListCatalogEntryType.curatedCommunityList.rawValue,
                                                      locale: "en-US",
                                                      description: "Our subtitle",
                                                      author: "Our Team",
                                                      homepage: "https://ours.example.com")]
        self.listsByURL[self.curatedURL] = self.payload(name: "Their Title", author: "Their Author", filters: [self.denyRecord("loan")])

        // Act
        await self.filterListManager.refreshFilterLists()
        self.filterListManager.setCommunityListActive(self.communityList(self.curatedURL), value: true)

        // Verify
        let communityList = self.filterListManager.communityLists.first
        #expect(communityList?.name == "Our Title")
        #expect(communityList?.description == "Our subtitle")
        #expect(communityList?.author == "Our Team")
        #expect(communityList?.homepage == URL(string: "https://ours.example.com"))
        #expect(self.evaluate(body: "fast loan").match == .filterList("Our Title"))
    }

    @Test
    func `Catalog entries with an unknown type or missing details are ignored`() async {
        // Prepare
        let curatedType = FilterListCatalogEntryType.curatedCommunityList.rawValue
        self.catalogEntries = [FilterListCatalogEntry(id: "future", name: "Future", url: self.userURL, language: "en", type: "something-new"),
                               FilterListCatalogEntry(id: "ai-none", name: "None", url: self.englishURL, language: nil),
                               FilterListCatalogEntry(id: "no-locale", name: "No Locale", url: self.curatedURL, language: nil, type: curatedType),
                               FilterListCatalogEntry(id: "bad-locale", name: "Bad Locale", url: self.curatedURL, language: nil, type: curatedType, locale: "zz-99")]
        self.listsByURL[self.userURL] = self.payload(filters: [])
        self.listsByURL[self.englishURL] = self.payload(filters: [])
        self.listsByURL[self.curatedURL] = self.payload(filters: [])

        // Act
        await self.filterListManager.refreshFilterLists()

        // Verify
        #expect(self.filterListManager.communityLists.isEmpty)
        #expect(self.filterListManager.filterListLanguages.isEmpty)
    }

    @Test
    func `A catalog entry with a language and no type is an AI Filtering list`() {
        let untyped = FilterListCatalogEntry(id: "ai-he", name: "Hebrew", url: "he.sfsfilters", language: "he")
        let typed = FilterListCatalogEntry(id: "ai-he", name: "Hebrew", url: "he.sfsfilters", language: "he", type: "ai-filtering-language")

        #expect(untyped.entryType == .aiFilteringLanguage)
        #expect(typed.entryType == .aiFilteringLanguage)
        #expect(self.curatedEntry.entryType == .curatedCommunityList)
    }

    @Test
    func `Duplicate records of a Community List merge into one`() {
        // Prepare
        let earlierDate = Date(timeIntervalSince1970: 100)
        let first = CommunityList(context: self.persistenceManager.context)
        first.url = self.userURL
        first.subscribedDate = Date(timeIntervalSince1970: 200)
        let second = CommunityList(context: self.persistenceManager.context)
        second.url = self.userURL
        second.isActive = true
        second.subscribedDate = earlierDate

        // Act
        let ensured = self.persistenceManager.ensuredCommunityListRecord(for: self.userURL)
        _ = self.persistenceManager.commitContext()

        // Verify
        #expect(ensured.isActive)
        #expect(ensured.subscribedDate == earlierDate)
        #expect(self.persistenceManager.fetchCommunityListRecords().count == 1)
    }

    @Test
    func `Subscribed lists appear in the order they were added`() {
        // Prepare
        let firstURL = "https://lists.example.com/zeta.sfsfilters"
        let secondURL = "https://lists.example.com/alpha.sfsfilters"
        let firstRecord = self.persistenceManager.ensuredCommunityListRecord(for: firstURL)
        firstRecord.subscribedDate = Date(timeIntervalSince1970: 100)
        let secondRecord = self.persistenceManager.ensuredCommunityListRecord(for: secondURL)
        secondRecord.subscribedDate = Date(timeIntervalSince1970: 200)
        _ = self.persistenceManager.commitContext()

        // Act
        let communityLists = self.filterListManager.communityLists

        // Verify
        #expect(communityLists.map(\.url) == [firstURL, secondURL])
    }

    @Test
    func `A list without a name shows its file name`() {
        #expect(FilterExportPayload.displayName(name: nil, url: "https://example.com/lists/simply.sfsfilters") == "simply")
        #expect(FilterExportPayload.displayName(name: "", url: "https://example.com/lists/simply.sfsfilters") == "simply")
        #expect(FilterExportPayload.displayName(name: "Named", url: self.userURL) == "Named")
    }

    @Test
    func `Only HTTPS homepages are accepted`() {
        #expect(CommunityListItem.homepageURL(from: "https://example.com") == URL(string: "https://example.com"))
        #expect(CommunityListItem.homepageURL(from: "http://example.com") == nil)
        #expect(CommunityListItem.homepageURL(from: "javascript:alert(1)") == nil)
        #expect(CommunityListItem.homepageURL(from: "mailto:a@example.com") == nil)
        #expect(CommunityListItem.homepageURL(from: nil) == nil)
    }

    @Test
    func `Only real language and region codes are accepted`() {
        #expect(Locale.listLocale(from: "en-US")?.identifier == "en-US")
        #expect(Locale.listLocale(from: "he")?.identifier == "he")
        #expect(Locale.listLocale(from: "zz-99") == nil)
        #expect(Locale.listLocale(from: "english") == nil)
        #expect(Locale.listLocale(from: "") == nil)
        #expect(Locale.listLocale(from: nil) == nil)
    }


    //MARK: Private Variables and Helpers
    private var persistenceManager: PersistenceManager!
    private var filterListService: mock_FilterListService!
    private var networkSyncManager: mock_NetworkSyncManager!
    private var filterListManager: FilterListManager!
    private var messageEvaluationManager: MessageEvaluationManager!
    private var catalogEntries: [FilterListCatalogEntry] = []
    private var listsByURL: [String: FilterExportPayload] = [:]
    private var announcedEntryType: FilterListCatalogEntryType?

    private var curatedEntry: FilterListCatalogEntry {
        return FilterListCatalogEntry(id: "community-scam",
                                      name: "Scam Guard",
                                      url: self.curatedURL,
                                      language: nil,
                                      type: FilterListCatalogEntryType.curatedCommunityList.rawValue,
                                      locale: "en-US",
                                      description: "Blocks scams",
                                      author: "Scam Guard Team",
                                      homepage: "https://example.com")
    }

    private let curatedURL = "https://github.com/example/rules/releases/latest/download/simply.sfsfilters"
    private let englishURL = "https://lists.example.com/en.sfsfilters"
    private let userURL = "https://lists.example.com/mine.sfsfilters"
    private let otherURL = "https://lists.example.com/other.sfsfilters"

    private func payload(name: String? = "Test List",
                         description: String? = "Blocks scams",
                         author: String? = "Jane Doe",
                         homepage: String? = "https://example.com",
                         locale: String? = "he-IL",
                         filters: [FilterExportRecord]) -> FilterExportPayload {
        return FilterExportPayload(format: FilterExportPayload.formatIdentifier,
                                   version: FilterExportPayload.currentVersion,
                                   exportedAt: Date(timeIntervalSince1970: 0),
                                   appVersion: "4.0.0",
                                   name: name,
                                   description: description,
                                   author: author,
                                   homepage: homepage,
                                   locale: locale,
                                   filters: filters,
                                   forceClearBeforeImport: nil)
    }

    private func subscribe(_ url: String) async {
        let preview = await self.filterListManager.previewCommunityList(at: URL(string: url)!)
        guard case .success(let communityList) = preview else {
            Issue.record("preview failed for \(url)")
            return
        }
        let isSubscribed = await self.filterListManager.subscribeCommunityList(communityList)
        #expect(isSubscribed, "subscribing failed for \(url)")
    }

    private func communityList(_ url: String) -> CommunityListItem {
        guard let communityList = self.filterListManager.communityLists.first(where: { $0.url == url }) else {
            Issue.record("no community list for \(url)")
            return CommunityListItem(url: url, catalogEntry: nil, cacheSection: nil, isActive: false)
        }
        return communityList
    }

    private func denyRecord(_ text: String) -> FilterExportRecord {
        return FilterExportRecord(text: text, type: "deny", folder: "junk", target: "body", matching: "contains", caseSensitivity: "insensitive")
    }

    private func allowRecord(_ text: String) -> FilterExportRecord {
        return FilterExportRecord(text: text, type: "allow", folder: nil, target: "body", matching: "contains", caseSensitivity: "insensitive")
    }

    private func evaluate(body: String, sender: String = "1234567") -> MessageEvaluationResult {
        return self.messageEvaluationManager.evaluateMessage(body: body, sender: sender)
    }
}

private extension Result {
    var failure: Failure? {
        guard case .failure(let error) = self else { return nil }
        return error
    }
}
