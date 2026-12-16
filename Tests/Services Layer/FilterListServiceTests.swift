//
//  FilterListServiceTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class FilterListServiceTests {

    var httpService = mock_HTTPService()
    var networkSyncManager = mock_NetworkSyncManager()

    //MARK: Test Lifecycle
    init() {
        self.httpService = mock_HTTPService()
        self.networkSyncManager = mock_NetworkSyncManager()
        self.networkSyncManager.networkStatusClosure = { .online }
        self.testSubject = FilterListService(httpService: self.httpService, networkSyncManager: self.networkSyncManager)
    }
    
    //MARK: Tests
    @Test
    func `The catalog is downloaded from its address`() async {
        // Prepare
        var requestedURL: URL?
        var sentETag: String?
        self.httpService.fetchIfModifiedClosure = { request in
            requestedURL = request.url
            sentETag = request.headers["If-None-Match"]
            return .modified(self.catalogData(), etag: "new-etag")
        }

        // Act
        let response = await self.testSubject.fetchFilterListCatalog(etag: "old-etag")

        // Verify
        #expect(requestedURL?.absoluteString == "https://grizz-apps-dev.s3.us-east-2.amazonaws.com/simply-filter-sms/4.0.0/catalog.json")
        #expect(sentETag == "old-etag")
        #expect(response == .modified(FilterListCatalogResponse(data: self.catalogData())!, etag: "new-etag"))
    }

    @Test
    func `An unchanged list is reported as unchanged`() async {
        // Prepare
        let url = URL(string: "https://example.com/he.sfsfilters")!
        var requestedURL: URL?
        self.httpService.fetchIfModifiedClosure = { request in
            requestedURL = request.url
            return .notModified
        }

        // Act
        let response = await self.testSubject.fetchFilterList(at: url, etag: "etag")

        // Verify
        #expect(requestedURL == url)
        #expect(response == .notModified)
    }

    @Test
    func `A list that cannot be read returns nothing`() async {
        // Prepare
        self.httpService.fetchIfModifiedClosure = { _ in .modified(Data("not json".utf8), etag: "etag") }

        // Act
        let response = await self.testSubject.fetchFilterList(at: URL(string: "https://example.com/he.sfsfilters")!, etag: nil)

        // Verify
        #expect(response == nil)
    }

    @Test
    func `A failed list download returns nothing`() async {
        // Prepare
        self.httpService.fetchIfModifiedClosure = { _ in throw RequestError.noData }

        // Act
        let response = await self.testSubject.fetchFilterList(at: URL(string: "https://example.com/he.sfsfilters")!, etag: nil)

        // Verify
        #expect(response == nil)
    }

    @Test
    func `Nothing is requested while offline`() async {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .offline }

        // Act
        let response = await self.testSubject.fetchFilterListCatalog(etag: nil)

        // Verify
        #expect(response == nil)
        #expect(self.httpService.fetchIfModifiedCounter == 0)
    }
    
    // MARK: Private Variables and Helpers
    private var testSubject: FilterListServiceProtocol = FilterListService(httpService: mock_HTTPService(), networkSyncManager: mock_NetworkSyncManager())

    private func catalogData() -> Data {
        let object: [String: Any] = [
            "format": FilterListCatalogResponse.formatIdentifier,
            "version": 1,
            "lists": [["id": "ai-he", "name": "Hebrew", "url": "he.sfsfilters", "language": "he"]]
        ]
        return try! JSONSerialization.data(withJSONObject: object)
    }
}
