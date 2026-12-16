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
    func test_siriTips_startOnOneOfTheTips() {
        let vm = makeViewModel()
        #expect(vm.showsSiriTips)
        let slot = try! #require(vm.siriTipSlot)
        #expect((HelpSiriTip.allCases.count..<HelpSiriTip.allCases.count * 2).contains(slot))
    }

    @Test
    func test_recenterSiriTips_movesOuterCopyToSameTipInMiddle() {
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
    func test_siriTipLanguage_isNotTheDeviceLanguage() {
        let deviceLanguage = Locale.preferredLanguages.first ?? ""
        for _ in 0..<20 {
            let language = makeViewModel().siriTipLanguage
            #expect(language != nil)
            #expect(!deviceLanguage.hasPrefix(language?.id ?? ""))
        }
    }

    @Test
    func test_siriTips_dismissSavesAndHidesNextTime() {
        let vm = makeViewModel()
        vm.showsSiriTips = false
        #expect(self.defaultsManager.didDismissHelpSiriTips)
        #expect(!makeViewModel().showsSiriTips)
    }

    @Test
    func test_searchFocus_opensTheQuestion() {
        let searchManager = mock_SearchManager()
        searchManager.pendingFocus = .help(.privacy)
        self.appManager.searchManager = searchManager
        let vm = makeViewModel()
        #expect(vm.path == [.faq])
        #expect(vm.faqViewModel.expandedFAQs == [.privacy])
    }

    @Test
    func test_noSearchFocus_startsOnHelp() {
        #expect(makeViewModel().path.isEmpty)
    }
}
