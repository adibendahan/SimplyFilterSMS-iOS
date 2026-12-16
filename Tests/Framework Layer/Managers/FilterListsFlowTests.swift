//
//  FilterListsFlowTests.swift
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
final class FilterListsFlowTests {

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = PersistenceManager(inMemory: true)
        self.filterListService = mock_FilterListService()
        self.filterListManager = FilterListManager(persistenceManager: self.persistenceManager,
                                                   filterListService: self.filterListService)
        self.smartFilterManager = SmartFilterManager(persistenceManager: self.persistenceManager)
        self.messageEvaluationManager = MessageEvaluationManager(persistenceManager: self.persistenceManager)
    }


    //MARK: Tests
    @Test
    func `Downloaded lists filter messages only while their language is on`() async {
        // Prepare
        self.filterListService.fetchFilterListCatalogClosure = { _ in
            return .modified(self.catalog, etag: "catalog-1")
        }
        self.filterListService.fetchFilterListClosure = { url, _ in
            return self.listResponse(for: url)
        }
        self.smartFilterManager.setSmartFilterActive(for: .links, value: true)

        let beforeRefresh = self.evaluate(body: "הלוואה מהירה", sender: "1234567")
        #expect(beforeRefresh.action == .allow, "nothing is blocked before the lists are downloaded")

        // Act
        await self.filterListManager.refreshFilterLists()
        self.filterListManager.setFilterListActive(for: .hebrew, value: true)
        self.filterListManager.setFilterListActive(for: .english, value: false)

        // Verify
        #expect(Set(self.filterListManager.filterListLanguages) == [.hebrew, .english])

        let allowedSender = self.evaluate(body: "הלוואה מהירה", sender: "BituahLeumi")
        #expect(allowedSender.action == .allow, "an allowed sender beats the list's blocked phrases")
        #expect(allowedSender.match == .filterList(NLLanguage.hebrew.localizedName!))

        let allowedSenderWithLink = self.evaluate(body: "check https://link.com", sender: "BituahLeumi")
        #expect(allowedSenderWithLink.action == .junk, "the user's links rule beats a list's allowed sender")

        let blockedPhrase = self.evaluate(body: "הלוואה מהירה", sender: "1234567")
        #expect(blockedPhrase.action == .junk)
        #expect(blockedPhrase.match == .filterList(NLLanguage.hebrew.localizedName!))

        let englishOff = self.evaluate(body: "fast loan", sender: "1234567")
        #expect(englishOff.action == .allow, "a list whose language is off doesn't block")

        self.filterListManager.setFilterListActive(for: .english, value: true)

        let englishOn = self.evaluate(body: "fast loan", sender: "1234567")
        #expect(englishOn.action == .promotion, "the English list lives at an absolute URL and blocks to its record's folder")
    }


    //MARK: Private Variables and Helpers
    private var persistenceManager: PersistenceManager!
    private var filterListService: mock_FilterListService!
    private var filterListManager: FilterListManager!
    private var smartFilterManager: SmartFilterManager!
    private var messageEvaluationManager: MessageEvaluationManager!

    private let hebrewListURL = "https://grizz-apps-dev.s3.us-east-2.amazonaws.com/simply-filter-sms/3.3.0/ai/he.sfsfilters"
    private let englishListURL = "https://lists.example.com/en.sfsfilters"

    private var catalog: FilterListCatalogResponse {
        let hebrew = FilterListCatalogEntry(id: "ai-he",
                                            name: "Hebrew",
                                            url: "../3.3.0/ai/he.sfsfilters",
                                            language: "he")
        let english = FilterListCatalogEntry(id: "ai-en",
                                             name: "English",
                                             url: self.englishListURL,
                                             language: "en")
        return FilterListCatalogResponse(format: FilterListCatalogResponse.formatIdentifier,
                                         version: FilterListCatalogResponse.currentVersion,
                                         lists: [hebrew, english])
    }

    private func listResponse(for url: URL) -> FetchResult<FilterExportPayload>? {
        switch url.absoluteString {
        case self.hebrewListURL:
            let allowSender = FilterExportRecord(text: "(?i)^BituahLeumi$",
                                                 type: "allow",
                                                 folder: nil,
                                                 target: "sender",
                                                 matching: "regex",
                                                 caseSensitivity: nil)
            let denyBody = FilterExportRecord(text: "הלוואה",
                                              type: "deny",
                                              folder: "junk",
                                              target: "body",
                                              matching: "contains",
                                              caseSensitivity: "insensitive")
            return .modified(self.payload(filters: [allowSender, denyBody]), etag: "he-1")

        case self.englishListURL:
            let denyBody = FilterExportRecord(text: "loan",
                                              type: "deny",
                                              folder: "promotion",
                                              target: "body",
                                              matching: "contains",
                                              caseSensitivity: "insensitive")
            return .modified(self.payload(filters: [denyBody]), etag: "en-1")

        default:
            Issue.record("unexpected list URL: \(url.absoluteString)")
            return nil
        }
    }

    private func payload(filters: [FilterExportRecord]) -> FilterExportPayload {
        return FilterExportPayload(format: FilterExportPayload.formatIdentifier,
                                   version: FilterExportPayload.currentVersion,
                                   exportedAt: Date(),
                                   appVersion: "3.3.0",
                                   name: nil,
                                   description: nil,
                                   author: nil,
                                   homepage: nil,
                                   locale: nil,
                                   filters: filters,
                                   forceClearBeforeImport: nil)
    }

    private func evaluate(body: String, sender: String) -> MessageEvaluationResult {
        return self.messageEvaluationManager.evaluateMessage(body: body, sender: sender)
    }
}
