//
//  HelpViewModelTests.swift
//  Tests
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class HelpViewModelTests {

    private var appManager = mock_AppManager()
    private var defaultsManager = mock_DefaultsManager()

    init() {
        let appManager = mock_AppManager()
        let defaultsManager = mock_DefaultsManager()
        appManager.defaultsManager = defaultsManager
        self.appManager = appManager
        self.defaultsManager = defaultsManager
    }

    private func makeViewModel() -> HelpView.ViewModel {
        HelpView.ViewModel(appManager: self.appManager)
    }

    @Test
    func `The Siri tips start in the middle of their loop`() {
        let vm = makeViewModel()
        #expect(vm.showsSiriTips)
        let slot = try! #require(vm.siriTipSlot)
        #expect((HelpSiriTip.allCases.count..<HelpSiriTip.allCases.count * 2).contains(slot))
    }

    @Test
    func `Reaching the end of the Siri tips loops back to the same tip`() {
        let vm = makeViewModel()
        let tipCount = HelpSiriTip.allCases.count
        vm.siriTipSlot = tipCount * 2 + 1
        vm.recenterSiriTips()
        #expect(vm.siriTipSlot == tipCount + 1)
        vm.siriTipSlot = tipCount - 1
        vm.recenterSiriTips()
        #expect(vm.siriTipSlot == tipCount * 2 - 1)
        #expect(vm.currentSiriTip == HelpSiriTip.allCases.last)
    }

    @Test
    func `The Siri tip about a language never suggests the phone's own`() {
        let deviceLanguage = Locale.preferredLanguages.first ?? ""
        for _ in 0..<20 {
            let language = makeViewModel().siriTipLanguage
            #expect(language != nil)
            #expect(!deviceLanguage.hasPrefix(language?.id ?? ""))
        }
    }

    @Test
    func `Dismissed Siri tips stay hidden`() {
        let vm = makeViewModel()
        vm.showsSiriTips = false
        #expect(self.defaultsManager.didDismissHelpSiriTips)
        #expect(!makeViewModel().showsSiriTips)
    }

    @Test
    func `A question found in search opens with its answer`() {
        let searchManager = mock_SearchManager()
        searchManager.pendingFocus = .help(.privacy)
        self.appManager.searchManager = searchManager
        let vm = makeViewModel()
        #expect(vm.path == [.faq])
        #expect(vm.faqViewModel.expandedFAQs == [.privacy])
    }

    @Test
    func `Help opens on its main page without a search`() {
        #expect(makeViewModel().path.isEmpty)
    }
}
