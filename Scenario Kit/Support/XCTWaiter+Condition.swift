//
//  XCTWaiter+Condition.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 22/12/2026.
//

import XCTest

extension XCTWaiter {
    @MainActor
    static func isMet(within timeout: TimeInterval, _ condition: @escaping () -> Bool) -> Bool {
        let predicate = NSPredicate { _, _ in
            return condition()
        }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: timeout)
        return result == .completed
    }
}
