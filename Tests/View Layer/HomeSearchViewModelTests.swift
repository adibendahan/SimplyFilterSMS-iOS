//
//  HomeSearchViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class HomeSearchViewModelTests {

    private let appManager = mock_AppManager()
    private let searchManager = mock_SearchManager()
    private var openedIDs: [String] = []

    //MARK: Test Lifecycle
    init() {
        self.appManager.searchManager = self.searchManager
    }


    //MARK: Tests
    @Test
    func `Typing completes from recent searches and selects the added part`() {
        // Prepare
        self.searchManager.recentQueries = ["Pharmacy"]
        let testSubject = self.makeViewModel()

        // Act
        testSubject.query = "ph"

        // Verify
        #expect(testSubject.fieldRequest?.action == .complete(typed: "ph", addition: "armacy"))
    }

    @Test
    func `A completion is not completed again`() {
        // Prepare
        self.searchManager.recentQueries = ["pharmacy", "pharmacy sale"]
        let testSubject = self.makeViewModel()
        testSubject.query = "ph"
        let completionRequest = testSubject.fieldRequest

        // Act
        testSubject.query = "pharmacy"

        // Verify
        #expect(testSubject.fieldRequest == completionRequest)
    }

    @Test
    func `Deleting does not complete the text again`() {
        // Prepare
        self.searchManager.recentQueries = ["pharmacy"]
        let testSubject = self.makeViewModel()
        testSubject.query = "pha"
        testSubject.query = "pharmacy"
        let completionRequest = testSubject.fieldRequest

        // Act
        testSubject.query = "pha"
        testSubject.query = "ph"

        // Verify
        #expect(testSubject.fieldRequest == completionRequest)
    }

    @Test
    func `Typing updates the results`() async {
        // Prepare
        let testSubject = self.makeViewModel()

        // Act
        testSubject.query = "loan"
        let didUpdate = await waitUntil { testSubject.results.query == "loan" }

        // Verify
        #expect(didUpdate)
        #expect(testSubject.isShowingResults)
    }

    @Test
    func `Opening search restores the last one`() async {
        // Prepare
        self.searchManager.lastQuery = "loan"
        let testSubject = self.makeViewModel()

        // Act
        testSubject.isPresented = true
        let didRestore = await waitUntil { testSubject.query == "loan" }

        // Verify
        #expect(didRestore)
        #expect(testSubject.fieldRequest?.action == .selectAll)
        #expect(testSubject.results.query == "loan")
    }

    @Test
    func `Clearing the search forgets it`() async {
        // Prepare
        let testSubject = self.makeViewModel()
        testSubject.isPresented = true
        testSubject.query = "loan"

        // Act
        testSubject.query = ""
        let didForget = await waitUntil { self.searchManager.forgetLastQueryCounter == 1 }

        // Verify
        #expect(didForget)
    }

    @Test
    func `Picking a result opens it, closes search and remembers the query`() async throws {
        // Prepare
        self.searchManager.sectionsClosure = { _ in return [SearchResultSection(kind: .list, results: [.list(.deny)])] }
        let testSubject = self.makeViewModel()
        testSubject.isPresented = true
        testSubject.query = "block"
        _ = await waitUntil { !testSubject.results.sections.isEmpty }
        let row = try #require(testSubject.results.sections.first?.rows.first)

        // Act
        testSubject.results.select(row)
        let didClose = await waitUntil { !testSubject.isPresented }

        // Verify
        #expect(self.openedIDs == [SearchResult.list(.deny).id])
        #expect(self.searchManager.recordSearchCounter == 1)
        #expect(didClose)
        #expect(testSubject.query == "")
        #expect(!testSubject.isShowingResults)
    }

    @Test
    func `On iPhone the results stay up until the opened screen covers them`() async throws {
        // Prepare
        self.searchManager.sectionsClosure = { query in
            return query.isEmpty ? [] : [SearchResultSection(kind: .list, results: [.list(.deny)])]
        }
        let testSubject = self.makeViewModel()
        testSubject.isCoveredByOpenedScreens = true
        testSubject.isPresented = true
        testSubject.query = "block"
        _ = await waitUntil { !testSubject.results.sections.isEmpty }
        let row = try #require(testSubject.results.sections.first?.rows.first)

        // Act
        testSubject.results.select(row)

        // Verify
        #expect(!testSubject.isPresented)
        #expect(testSubject.query == "")
        #expect(testSubject.isShowingResults)
        #expect(!testSubject.results.sections.isEmpty)

        testSubject.releaseHeldResults()
        #expect(!testSubject.isOverlayMounted)
        #expect(testSubject.results.sections.isEmpty)
    }

    @Test
    func `Widening the window while a result opens releases the results`() async throws {
        // Prepare
        self.searchManager.sectionsClosure = { query in
            return query.isEmpty ? [] : [SearchResultSection(kind: .list, results: [.list(.deny)])]
        }
        let testSubject = self.makeViewModel()
        testSubject.isCoveredByOpenedScreens = true
        testSubject.isPresented = true
        testSubject.query = "block"
        _ = await waitUntil { !testSubject.results.sections.isEmpty }
        let row = try #require(testSubject.results.sections.first?.rows.first)
        testSubject.results.select(row)

        // Act
        testSubject.isCoveredByOpenedScreens = false

        // Verify
        #expect(!testSubject.isOverlayMounted)
    }

    @Test
    func `Closing search keeps the results in place while they fade`() async {
        // Prepare
        self.searchManager.sectionsClosure = { query in
            return query.isEmpty ? [] : [SearchResultSection(kind: .list, results: [.list(.deny)])]
        }
        let testSubject = self.makeViewModel()
        testSubject.isPresented = true
        testSubject.query = "block"
        _ = await waitUntil { !testSubject.results.sections.isEmpty }

        // Act
        testSubject.query = ""
        testSubject.isPresented = false

        // Verify
        #expect(!testSubject.isShowingOverlay)
        #expect(testSubject.isOverlayMounted)
        #expect(!testSubject.results.sections.isEmpty)
        let didRelease = await waitUntil { !testSubject.isOverlayMounted }
        #expect(didRelease)
        #expect(testSubject.results.sections.isEmpty)
    }


    //MARK: Private Variables and Helpers
    private func makeViewModel() -> HomeSearchModifier.ViewModel {
        return HomeSearchModifier.ViewModel(appManager: self.appManager,
                                            onOpen: { [weak self] result in
                                                self?.openedIDs.append(result.id)
                                            })
    }
}
