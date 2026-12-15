//
//  AppHomeViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class AppHomeViewModelTests {

    private var appManager = mock_AppManager()
    private var defaultsManager = mock_DefaultsManager()
    private var networkSyncManager = mock_NetworkSyncManager()

    //MARK: Test Lifecycle
    init() {
        self.appManager = mock_AppManager()
        self.defaultsManager = mock_DefaultsManager()
        self.networkSyncManager = mock_NetworkSyncManager()
        self.appManager.defaultsManager = self.defaultsManager
        self.appManager.networkSyncManager = self.networkSyncManager
        self.defaultsManager.isAppFirstRunClosure = { false }
        self.defaultsManager.lastSeenWhatsNewVersionClosure = { currentWhatsNewVersion }
        self.appManager.flowManager = FlowManager(defaultsManager: self.defaultsManager,
                                                  networkSyncManager: self.networkSyncManager,
                                                  filterListManager: self.appManager.filterListManager)
    }

    //MARK: Tests
    @Test
    func test_nudgeWhileSheetOpen_waitsUntilDismissed() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .online }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.sheetScreen = .about

        // Act
        self.appManager.flowManager.requestToast(.tipPromotion)
        let titleWhileSheetOpen = testSubject.overlayWindow.toastViewModel.title
        testSubject.sheetScreen = nil

        // Verify
        #expect(titleWhileSheetOpen != ToastView.Toast.tipPromotion.title)
        #expect(testSubject.overlayWindow.toastViewModel.title == ToastView.Toast.tipPromotion.title)
    }

    @Test
    func test_smartFilterTurnedOn_offersStayReachable() {
        // Prepare
        let flowManager = mock_FlowManager()
        let smartFilterManager = mock_SmartFilterManager()
        smartFilterManager.smartFilterTypesClosure = { [.links] }
        self.appManager.flowManager = flowManager
        self.appManager.smartFilterManager = smartFilterManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        flowManager.resetCounters()

        // Act
        testSubject.rules[0].state = true

        // Verify
        #expect(flowManager.offerStayReachableCounter == 1)
    }

    @Test
    func test_smartFilterTurnedOff_doesNotOfferStayReachable() {
        // Prepare
        let flowManager = mock_FlowManager()
        let smartFilterManager = mock_SmartFilterManager()
        smartFilterManager.smartFilterTypesClosure = { [.links] }
        self.appManager.flowManager = flowManager
        self.appManager.smartFilterManager = smartFilterManager
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        flowManager.resetCounters()

        // Act
        testSubject.rules[0].state = false

        // Verify
        #expect(flowManager.offerStayReachableCounter == 0)
    }

    @Test
    func test_resultWhileSheetOpen_showsImmediately() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .online }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)
        testSubject.sheetScreen = .about

        // Act
        self.appManager.flowManager.requestToast(.filtersImported(added: 1, skipped: 0))

        // Verify
        #expect(testSubject.overlayWindow.toastViewModel.title == ToastView.Toast.filtersImported(added: 1, skipped: 0).title)
    }

    @Test
    func test_screenRequest_presentsSheet() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .online }
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)

        // Act
        self.appManager.flowManager.requestScreen(.tipJar)

        // Verify
        #expect(testSubject.sheetScreen == .tipJar)
    }

    @Test
    func test_launch_offlineDismissedRecently_noOfflineToast() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .offline }
        self.defaultsManager.lastOfflineToastDismissClosure = { Date().addingTimeInterval(-10 * 60) }

        // Act
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)

        // Verify
        withExtendedLifetime(testSubject) {
            #expect(!self.appManager.flowManager.isToastShowing)
        }
    }

    @Test
    func test_launch_offlineDismissedOverAnHourAgo_showsOffline() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .offline }
        self.defaultsManager.lastOfflineToastDismissClosure = { Date().addingTimeInterval(-61 * 60) }

        // Act
        let testSubject = AppHomeView.ViewModel(appManager: self.appManager)

        // Verify
        withExtendedLifetime(testSubject) {
            #expect(self.appManager.flowManager.isToastShowing)
        }
    }
}
