//
//  URLRequestTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
struct URLRequestTests {

    //MARK: Tests
    @Test
    func `A report request carries the sender, message and type`() throws {
        // Prepare
        let body = ReportMessageRequestBody(sender: "BANK", body: "Hello", type: "junk")

        // Act
        let request = URLRequest(request: ReportMessageRequest(body: body))

        // Verify
        #expect(request.url?.absoluteString == "https://api.ben-dahan.com/report")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let httpBody = try #require(request.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: httpBody) as? [String: Any])
        let classification = try #require(json["classification"] as? [String: Any])
        #expect(classification["sender"] as? String == "BANK")
        #expect(classification["bodies"] as? [String] == ["Hello"])
        #expect(classification["type"] as? String == "junk")
    }

    @Test
    func `The catalog request sends its saved version tag`() {
        // Act
        let request = URLRequest(request: FilterListCatalogRequest(etag: "catalog-etag"))

        // Verify
        #expect(request.url?.absoluteString == "https://grizz-apps-dev.s3.us-east-2.amazonaws.com/simply-filter-sms/4.0.0/catalog.json")
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "If-None-Match") == "catalog-etag")
    }

    @Test
    func `A list request sends its saved version tag`() {
        // Prepare
        let url = URL(string: "https://raw.githubusercontent.com/example/lists/main/list.sfsfilters")!

        // Act
        let request = URLRequest(request: FilterListRequest(url: url, etag: "list-etag"))

        // Verify
        #expect(request.url == url)
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "If-None-Match") == "list-etag")
    }

    @Test
    func `A request without a saved version tag sends none`() {
        // Act
        let request = URLRequest(request: FilterListRequest(url: .filterListCatalogURL, etag: nil))

        // Verify
        #expect(request.value(forHTTPHeaderField: "If-None-Match") == nil)
    }
}
