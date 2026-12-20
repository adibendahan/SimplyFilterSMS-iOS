//
//  mock_HTTPService.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 15/02/2022.
//

import Foundation
@testable import Simply_Filter_SMS

final class mock_HTTPService: HTTPServiceProtocol, @unchecked Sendable {
    
    var executeCounter = 0
    var fetchIfModifiedCounter = 0
    
    var executeClosure: ((URLRequestProtocol) throws -> (Any))?
    var fetchIfModifiedClosure: ((URLRequestProtocol) throws -> (FetchResult<Data>))?
    
    func execute<T>(type: T.Type, request: URLRequestProtocol) async throws -> T where T : Decodable {
        
        self.executeCounter += 1
        guard let response = try self.executeClosure?(request) as? T else { throw RequestError.noData }
        return response
    }

    func fetchIfModified(request: URLRequestProtocol) async throws -> FetchResult<Data> {
        self.fetchIfModifiedCounter += 1
        return try self.fetchIfModifiedClosure?(request) ?? .notModified
    }

    func resetCounters() {
        self.executeCounter = 0
        self.fetchIfModifiedCounter = 0
    }
}
