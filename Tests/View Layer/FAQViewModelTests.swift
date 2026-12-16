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
    func `An empty search shows every question`() {
        let vm = makeViewModel()
        #expect(vm.visibleItems == HelpFAQ.allCases)
        vm.searchQuery = "   "
        #expect(vm.visibleItems == HelpFAQ.allCases)
    }

    @Test
    func `A question is found by its text`() {
        let vm = makeViewModel()
        vm.searchQuery = HelpFAQ.communityLists.question
        #expect(vm.visibleItems.contains(.communityLists))
        #expect(vm.visibleItems.count < HelpFAQ.allCases.count)
    }

    @Test
    func `A question is found by its answer, ignoring bold markers`() {
        let vm = makeViewModel()
        let answer = HelpFAQ.smartFilters.answer.replacingOccurrences(of: "**", with: "")
        vm.searchQuery = String(answer.prefix(30))
        #expect(vm.visibleItems.contains(.smartFilters))
    }

    @Test
    func `A search without a match shows no questions`() {
        let vm = makeViewModel()
        vm.searchQuery = "zzqqxxnomatch"
        #expect(vm.visibleItems.isEmpty)
    }

    @Test
    func `Searching opens every result`() {
        let vm = makeViewModel()
        vm.setExpanded(.privacy, open: true)
        vm.searchQuery = HelpFAQ.communityLists.question
        #expect(vm.expandedFAQs == Set(vm.visibleItems))
    }

    @Test
    func `Search results open and close one at a time`() {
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
    func `Clearing the search closes every answer`() {
        let vm = makeViewModel()
        vm.searchQuery = "a"
        vm.searchQuery = ""
        #expect(vm.expandedFAQs.isEmpty)
    }

    @Test
    func `Without a search, only one answer is open`() {
        let vm = makeViewModel()
        vm.setExpanded(.privacy, open: true)
        vm.setExpanded(.folders, open: true)
        #expect(vm.expandedFAQs == [.folders])
    }

    @Test
    func `Every match is highlighted in any letter case`() {
        let text = AttributedString("Junk goes to junk.").highlighting("JUNK")
        let highlighted = text.runs.filter { $0.backgroundColor != nil }
        let words = highlighted.map { String(text[$0.range].characters) }
        #expect(words == ["Junk", "junk"])
    }

    @Test
    func `An empty search highlights nothing`() {
        let text = AttributedString("Junk").highlighting("")
        #expect(text.runs.allSatisfy { $0.backgroundColor == nil })
    }
}
