//
//  FAQViewModelTests.swift
//  Tests
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
struct FAQViewModelTests {

    private func makeViewModel() -> FAQView.ViewModel {
        return FAQView.ViewModel(appManager: mock_AppManager())
    }

    @Test
    func test_emptySearch_showsAllQuestions() {
        let vm = makeViewModel()
        #expect(vm.visibleItems == HelpFAQ.allCases)
        vm.searchQuery = "   "
        #expect(vm.visibleItems == HelpFAQ.allCases)
    }

    @Test
    func test_search_matchesQuestion() {
        let vm = makeViewModel()
        vm.searchQuery = HelpFAQ.communityLists.question
        #expect(vm.visibleItems.contains(.communityLists))
        #expect(vm.visibleItems.count < HelpFAQ.allCases.count)
    }

    @Test
    func test_search_matchesAnswerWithoutBoldMarkers() {
        let vm = makeViewModel()
        let answer = HelpFAQ.smartFilters.answer.replacingOccurrences(of: "**", with: "")
        vm.searchQuery = String(answer.prefix(30))
        #expect(vm.visibleItems.contains(.smartFilters))
    }

    @Test
    func test_search_withNoMatch_isEmpty() {
        let vm = makeViewModel()
        vm.searchQuery = "zzqqxxnomatch"
        #expect(vm.visibleItems.isEmpty)
    }

    @Test
    func test_search_expandsEveryResult() {
        let vm = makeViewModel()
        vm.setExpanded(.privacy, open: true)
        vm.searchQuery = HelpFAQ.communityLists.question
        #expect(vm.expandedFAQs == Set(vm.visibleItems))
    }

    @Test
    func test_search_resultsCollapseOneByOne() {
        let vm = makeViewModel()
        vm.searchQuery = "a"
        let first = try! #require(vm.visibleItems.first)
        vm.setExpanded(first, open: false)
        #expect(!vm.expandedFAQs.contains(first))
        #expect(vm.expandedFAQs.count == vm.visibleItems.count - 1)
        vm.setExpanded(first, open: true)
        #expect(vm.expandedFAQs == Set(vm.visibleItems))
    }

    @Test
    func test_clearingSearch_collapsesAll() {
        let vm = makeViewModel()
        vm.searchQuery = "a"
        vm.searchQuery = ""
        #expect(vm.expandedFAQs.isEmpty)
    }

    @Test
    func test_withoutSearch_opensOneAnswerAtATime() {
        let vm = makeViewModel()
        vm.setExpanded(.privacy, open: true)
        vm.setExpanded(.folders, open: true)
        #expect(vm.expandedFAQs == [.folders])
    }

    @Test
    func test_highlighting_marksEveryMatchIgnoringCase() {
        let text = AttributedString("Junk goes to junk.").highlighting("JUNK")
        let highlighted = text.runs.filter { $0.backgroundColor != nil }
        let words = highlighted.map { String(text[$0.range].characters) }
        #expect(words == ["Junk", "junk"])
    }

    @Test
    func test_highlighting_emptyQueryChangesNothing() {
        let text = AttributedString("Junk").highlighting("")
        #expect(text.runs.allSatisfy { $0.backgroundColor == nil })
    }
}
