//
//  HTTPServiceTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import os
import Testing
@testable import Simply_Filter_SMS

@Suite(.serialized)
final class HTTPServiceTests {

    //MARK: Test Lifecycle
    init() {
        URLProtocol.registerClass(StubURLProtocol.self)
        StubURLProtocol.reset()
    }

    deinit {
        URLProtocol.unregisterClass(StubURLProtocol.self)
        StubURLProtocol.reset()
    }


    //MARK: Tests
    @Test
    func `A changed file returns its data and new version tag`() async throws {
        // Prepare
        let data = Data("list".utf8)
        StubURLProtocol.respond(statusCode: 200, headers: ["ETag": "\"he-2\""], data: data)
        let request = FilterListRequest(url: self.listURL, etag: "\"he-1\"")

        // Act
        let result = try await self.testSubject.fetchIfModified(request: request)

        // Verify
        #expect(result == .modified(data, etag: "\"he-2\""))
        #expect(StubURLProtocol.lastRequest?.url == self.listURL)
        #expect(StubURLProtocol.lastRequest?.value(forHTTPHeaderField: "If-None-Match") == "\"he-1\"")
    }

    @Test
    func `An unchanged file returns no data`() async throws {
        // Prepare
        StubURLProtocol.respond(statusCode: 304, headers: [:], data: Data())
        let request = FilterListRequest(url: self.listURL, etag: "\"he-1\"")

        // Act
        let result = try await self.testSubject.fetchIfModified(request: request)

        // Verify
        #expect(result == .notModified)
    }

    @Test
    func `A file without a version tag still downloads`() async throws {
        // Prepare
        let data = Data("list".utf8)
        StubURLProtocol.respond(statusCode: 200, headers: [:], data: data)
        let request = FilterListRequest(url: self.listURL, etag: nil)

        // Act
        let result = try await self.testSubject.fetchIfModified(request: request)

        // Verify
        #expect(result == .modified(data, etag: nil))
        #expect(StubURLProtocol.lastRequest?.value(forHTTPHeaderField: "If-None-Match") == nil)
    }

    @Test
    func `A server error is reported with its status code`() async {
        // Prepare
        StubURLProtocol.respond(statusCode: 500, headers: [:], data: Data())
        let request = FilterListRequest(url: self.listURL, etag: nil)

        // Act
        var thrownStatusCode: Int?
        do {
            _ = try await self.testSubject.fetchIfModified(request: request)
        } catch RequestError.badStatus(let statusCode) {
            thrownStatusCode = statusCode
        } catch {
        }

        // Verify
        #expect(thrownStatusCode == 500)
    }


    @Test
    func `A response is decoded`() async throws {
        // Prepare
        StubURLProtocol.respond(statusCode: 200, headers: [:], data: Data(#"{"statusCode": 200, "message": "ok"}"#.utf8))

        // Act
        let response = try await self.testSubject.execute(type: ReportMessageResponse.self,
                                                          request: FilterListRequest(url: self.listURL, etag: nil))

        // Verify
        #expect(response.statusCode == 200)
        #expect(response.message == "ok")
    }

    @Test
    func `A response that cannot be read fails`() async {
        // Prepare
        StubURLProtocol.respond(statusCode: 502, headers: [:], data: Data("<html>Bad Gateway</html>".utf8))

        // Act
        var didThrowNoData = false
        do {
            _ = try await self.testSubject.execute(type: ReportMessageResponse.self,
                                                   request: FilterListRequest(url: self.listURL, etag: nil))
        } catch RequestError.noData {
            didThrowNoData = true
        } catch {
        }

        // Verify
        #expect(didThrowNoData)
    }


    //MARK: Private Variables and Helpers
    private let testSubject = HTTPService()
    private let listURL = URL(string: "https://filters.example.com/he.sfsfilters")!
}

private class StubURLProtocol: URLProtocol {
    private struct Stub {
        var statusCode = 200
        var headers: [String: String] = [:]
        var data = Data()
        var lastRequest: URLRequest?
    }

    private static let stub = OSAllocatedUnfairLock(initialState: Stub())

    static var lastRequest: URLRequest? {
        return self.stub.withLock { $0.lastRequest }
    }

    static func respond(statusCode: Int, headers: [String: String], data: Data) {
        self.stub.withLock { stub in
            stub.statusCode = statusCode
            stub.headers = headers
            stub.data = data
        }
    }

    static func reset() {
        self.stub.withLock { stub in
            stub = Stub()
        }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        return request.url?.host == "filters.example.com"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override func startLoading() {
        let request = self.request
        let stub = Self.stub.withLock { stub in
            stub.lastRequest = request
            return stub
        }

        guard let url = request.url,
              let response = HTTPURLResponse(url: url,
                                             statusCode: stub.statusCode,
                                             httpVersion: "HTTP/1.1",
                                             headerFields: stub.headers) else {
            self.client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        self.client?.urlProtocol(self, didLoad: stub.data)
        self.client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {
    }
}
