//
//  FilterListCatalogResponseTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
struct FilterListCatalogResponseTests {

    //MARK: Tests
    @Test
    func test_initData_valid() throws {
        // Prepare
        let data = self.json()

        // Act
        let response = try #require(FilterListCatalogResponse(data: data))

        // Verify
        #expect(response.version == 1)
        #expect(response.lists == [
            FilterListCatalogEntry(id: "ai-he", name: "Hebrew", url: "he.sfsfilters", language: "he"),
            FilterListCatalogEntry(id: "community", name: "Community", url: "https://example.com/list.sfsfilters", language: nil, type: "curated-community-list", locale: "en-US")
        ])
    }

    @Test
    func test_initData_wrongFormat() {
        // Prepare
        let data = self.json(format: FilterExportPayload.formatIdentifier)

        // Act
        let response = FilterListCatalogResponse(data: data)

        // Verify
        #expect(response == nil)
    }

    @Test
    func test_initData_unsupportedVersion() {
        // Prepare
        let newerData = self.json(version: FilterListCatalogResponse.currentVersion + 1)
        let zeroData = self.json(version: 0)

        // Act
        let newerResponse = FilterListCatalogResponse(data: newerData)
        let zeroResponse = FilterListCatalogResponse(data: zeroData)

        // Verify
        #expect(newerResponse == nil)
        #expect(zeroResponse == nil)
    }

    @Test
    func test_initData_garbage() {
        // Prepare
        let data = Data("not json".utf8)

        // Act
        let response = FilterListCatalogResponse(data: data)

        // Verify
        #expect(response == nil)
    }


    //MARK: - Private -
    private func json(format: String = FilterListCatalogResponse.formatIdentifier,
                      version: Int = 1) -> Data {
        let object: [String: Any] = [
            "format": format,
            "version": version,
            "lists": [
                ["id": "ai-he", "name": "Hebrew", "url": "he.sfsfilters", "language": "he"],
                ["id": "community", "name": "Community", "url": "https://example.com/list.sfsfilters", "type": "curated-community-list", "locale": "en-US"]
            ]
        ]
        return try! JSONSerialization.data(withJSONObject: object)
    }
}
