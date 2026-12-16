//
//  PauseBeforeTest.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 17/12/2026.
//

import Testing

struct PauseBeforeTest: SuiteTrait, TestTrait, TestScoping {
    let isRecursive = true

    private let duration: Duration = .seconds(3)

    func scopeProvider(for test: Test, testCase: Test.Case?) -> Self? {
        return testCase == nil ? nil : self
    }

    func provideScope(for test: Test,
                      testCase: Test.Case?,
                      performing function: @Sendable @concurrent () async throws -> Void) async throws {
        try await Task.sleep(for: self.duration)
        try await function()
    }
}

extension Trait where Self == PauseBeforeTest {
    static var pauseBeforeTest: Self {
        return Self()
    }
}
