//
//  TipJarViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class TipJarViewModelTests {

    private let appManager = mock_AppManager()
    private let tipJarManager = mock_TipJarManager()
    private let flowManager = mock_FlowManager()
    private let storeKitSession: SKTestSession

    //MARK: Test Lifecycle
    init() throws {
        self.appManager.tipJarManager = self.tipJarManager
        self.appManager.flowManager = self.flowManager
        self.storeKitSession = try SKTestSession(configurationFileNamed: "TipJar")
        self.storeKitSession.disableDialogs = true
    }

    deinit {
        self.storeKitSession.resetToDefaultState()
    }


    //MARK: Tests
    @Test
    func `A cancelled tip leaves Tip Jar as it was`() async throws {
        // Prepare
        let testSubject = try await self.makeTestSubject()
        self.tipJarManager.purchaseClosure = { _ in return .userCancelled }

        // Act
        await testSubject.purchaseSelectedTier()

        // Verify
        #expect(self.tipJarManager.purchaseCounter == 1)
        #expect(testSubject.purchaseState == .idle)
        #expect(self.flowManager.requestToastCounter == 0)
        #expect(!testSubject.shouldDismiss)
    }

    @Test
    func `A failed tip shows the error, then clears it`() async throws {
        // Prepare
        let testSubject = try await self.makeTestSubject()
        self.tipJarManager.purchaseClosure = { _ in return .failure(URLError(.notConnectedToInternet)) }

        // Act
        await testSubject.purchaseSelectedTier()

        // Verify
        #expect(testSubject.purchaseState == .error)
        #expect(self.flowManager.requestToastCounter == 0)
        #expect(!testSubject.shouldDismiss)
        let didClear = await waitUntil { testSubject.purchaseState == .idle }
        #expect(didClear)
    }


    //MARK: - Private -
    private func makeTestSubject() async throws -> TipJarView.ViewModel {
        let identifiers = TipTier.allCases.map(\.rawValue)
        let products = try await Product.products(for: identifiers)
        try #require(products.count == TipTier.allCases.count)
        let testSubject = TipJarView.ViewModel(appManager: self.appManager)
        testSubject.products = products
        testSubject.isLoading = false
        return testSubject
    }
}
