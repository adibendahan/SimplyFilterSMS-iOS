//
//  TestExpectation.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import os

final class TestExpectation: Sendable {

    //MARK: - Initialization -
    init(_ description: String) {
        self.description = description
    }


    //MARK: - Public API -
    func fulfill() {
        let wasFulfilled = self.isFulfilled.withLock { isFulfilled in
            let previousValue = isFulfilled
            isFulfilled = true
            return previousValue
        }

        if wasFulfilled {
            Issue.record("\(self.description) was fulfilled more than once")
        }
    }

    func wait(timeout: TimeInterval) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(timeout)

        while !self.isFulfilled.withLock({ $0 }) && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }

        return self.isFulfilled.withLock { $0 }
    }


    //MARK: - Private -
    private let description: String
    private let isFulfilled = OSAllocatedUnfairLock(initialState: false)
}
