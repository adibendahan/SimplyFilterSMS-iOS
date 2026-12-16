//
//  OverlayWindowViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class OverlayWindowViewModelTests {

    private var appManager = mock_AppManager()
    private var defaultsManager = mock_DefaultsManager()
    private var networkSyncManager = mock_NetworkSyncManager()

    //MARK: Test Lifecycle
    init() {
        self.appManager = mock_AppManager()
        self.defaultsManager = mock_DefaultsManager()
        self.networkSyncManager = mock_NetworkSyncManager()
        self.defaultsManager.isAppFirstRunClosure = { false }
        self.defaultsManager.lastSeenWhatsNewVersionClosure = { currentWhatsNewVersion }
        self.appManager.defaultsManager = self.defaultsManager
        self.appManager.networkSyncManager = self.networkSyncManager
        self.appManager.flowManager = FlowManager(defaultsManager: self.defaultsManager,
                                                  networkSyncManager: self.networkSyncManager,
                                                  filterListManager: self.appManager.filterListManager)
    }

    //MARK: Tests
    @Test
    func test_requestToast_presentsIt() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Act
        self.appManager.flowManager.requestToast(.saveFailed)

        // Verify
        #expect(testSubject.toastViewModel.title == ToastView.Toast.saveFailed.title)
    }

    @Test
    func test_init_presentsToastRequestedBefore() {
        // Prepare
        self.appManager.flowManager.requestToast(.filterExportFailed)

        // Act
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Verify
        #expect(testSubject.toastViewModel.title == ToastView.Toast.filterExportFailed.title)
    }

    @Test
    func test_hide_hidesToast() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.offline)
        testSubject.toastViewModel.show = true

        // Act
        testSubject.hideToast()

        // Verify
        #expect(!testSubject.toastViewModel.show)
    }

    @Test
    func test_tipPromotionTap_requestsTipJar() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.tipPromotion)

        // Act
        testSubject.toastViewModel.onTap?()

        // Verify
        #expect(self.appManager.flowManager.nextScreen() == .tipJar)
    }

    @Test
    func test_reportingExtensionTap_dismissesNudgeAndRequestsSheet() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.enableReportingExtension)

        // Act
        testSubject.toastViewModel.onTap?()

        // Verify
        #expect(self.appManager.flowManager.nextScreen() == .enableReportingExtension)
        #expect(self.defaultsManager.didDismissReportingExtensionNudgeSetCounter == 1)
    }

    @Test
    func test_offlineCancelled_hidesToast() {
        // Prepare
        self.networkSyncManager.networkStatusClosure = { .offline }
        self.defaultsManager.lastOfflineToastDismissClosure = { Date.distantPast }
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.startAppEventToasts()
        testSubject.toastViewModel.show = true

        // Act
        self.networkSyncManager.networkStatusClosure = { .online }
        NotificationCenter.default.post(name: .networkStatusChange, object: NetworkStatus.online)

        // Verify
        #expect(!testSubject.toastViewModel.show)
    }

    @Test
    func test_offlineHideButton_recordsDismiss() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.offline)
        testSubject.toastViewModel.show = true

        // Act
        testSubject.toastViewModel.onButtonTap?()

        // Verify
        #expect(self.defaultsManager.lastOfflineToastDismissSetCounter == 1)
    }

    @Test
    func test_offlineHideButton_repeatedCalls_recordDismissOnce() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.offline)
        testSubject.toastViewModel.show = true

        // Act
        testSubject.toastViewModel.onButtonTap?()
        testSubject.toastViewModel.onButtonTap?()
        testSubject.toastViewModel.onButtonTap?()

        // Verify
        #expect(self.defaultsManager.lastOfflineToastDismissSetCounter == 1)
        #expect(!testSubject.toastViewModel.show)
    }

    @Test
    func test_requestToast_showsAfterItsDelay() async {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        let syncDelay = ToastView.Toast.cloudSyncOperationComplete.showDelay
        let startTime = ContinuousClock.now

        // Act
        self.appManager.flowManager.requestToast(.cloudSyncOperationComplete)
        let isShown = await waitUntil { testSubject.toastViewModel.show }

        // Verify
        #expect(syncDelay > 0)
        #expect(isShown)
        #expect(ContinuousClock.now - startTime >= .seconds(syncDelay))
    }

    @Test
    func test_requestToast_noDelay_showsBeforeDelayedOnesWould() async {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        let syncDelay = ToastView.Toast.cloudSyncOperationComplete.showDelay

        // Act
        self.appManager.flowManager.requestToast(.onClipboardSet("Email"))
        let isShown = await waitUntil(timeout: syncDelay / 2) { testSubject.toastViewModel.show }

        // Verify
        #expect(isShown)
    }

    @Test
    func test_tipSuccessful_playsConfettiForItsTier() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Act
        self.appManager.flowManager.requestToast(.tipSuccessful(.large))

        // Verify
        #expect(testSubject.confettiTier == .large)
    }

    @Test
    func test_tipSuccessfulHidden_stopsConfetti() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.tipSuccessful(.small))

        // Act
        testSubject.toastViewModel.onHide?()

        // Verify
        #expect(testSubject.confettiTier == nil)
    }

    @Test
    func test_otherToast_noConfetti() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Act
        self.appManager.flowManager.requestToast(.onClipboardSet("Email"))

        // Verify
        #expect(testSubject.confettiTier == nil)
    }

    @Test
    func test_replacingShownToast_slidesOldOutThenNewIn() async {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.offline)
        testSubject.toastViewModel.show = true

        // Act
        self.appManager.flowManager.requestToast(.saveFailed)
        let shownDuringExit = testSubject.toastViewModel.show
        let titleDuringExit = testSubject.toastViewModel.title
        let isNewToastShown = await waitUntil { testSubject.toastViewModel.show }

        // Verify
        #expect(!shownDuringExit)
        #expect(titleDuringExit == ToastView.Toast.offline.title)
        #expect(isNewToastShown)
        #expect(testSubject.toastViewModel.title == ToastView.Toast.saveFailed.title)
    }

    @Test
    func test_replacingShownToast_oldExitDoesNotFinishNew() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.offline)
        testSubject.toastViewModel.show = true
        self.appManager.flowManager.requestToast(.saveFailed)

        // Act
        testSubject.toastViewModel.onHide?()
        self.appManager.flowManager.requestToast(.tipPromotion)

        // Verify
        #expect(self.appManager.flowManager.nextToast() == nil)
    }

    @Test
    func test_replacingShownToast_usesNewTimeout() async throws {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.offline)
        testSubject.toastViewModel.show = true
        let clipboardTimeout = try #require(ToastView.Toast.onClipboardSet("Email").timeout)

        // Act
        self.appManager.flowManager.requestToast(.onClipboardSet("Email"))
        let isNewToastShown = await waitUntil { testSubject.toastViewModel.show }
        let shownTime = ContinuousClock.now
        let isNewToastHidden = await waitUntil(timeout: clipboardTimeout + 3) { !testSubject.toastViewModel.show }
        let visibleTime = ContinuousClock.now - shownTime

        // Verify
        #expect(isNewToastShown)
        #expect(isNewToastHidden)
        #expect(visibleTime > .seconds(clipboardTimeout - 0.5))
    }
}
