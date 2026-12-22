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
    func `A requested toast is presented`() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Act
        self.appManager.flowManager.requestToast(.saveFailed)

        // Verify
        #expect(testSubject.toastViewModel.title == ToastView.Toast.saveFailed.title)
    }

    @Test
    func `A toast requested earlier is presented at start`() {
        // Prepare
        self.appManager.flowManager.requestToast(.filterExportFailed)

        // Act
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Verify
        #expect(testSubject.toastViewModel.title == ToastView.Toast.filterExportFailed.title)
    }

    @Test
    func `Hiding removes the toast`() {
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
    func `Hiding a toast makes room for a less urgent one`() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.saveFailed)
        testSubject.toastViewModel.show = true

        // Act
        testSubject.toastViewModel.show = false
        self.appManager.flowManager.requestToast(.tipPromotion)

        // Verify
        #expect(testSubject.toastViewModel.title == ToastView.Toast.tipPromotion.title)
        #expect(self.appManager.flowManager.isToastShowing)
    }

    @Test
    func `The offline toast waits for the toast before it to slide out`() async {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        let offlineDelay = ToastView.Toast.offline.showDelay
        self.appManager.flowManager.requestToast(.saveFailed)
        testSubject.toastViewModel.show = true
        self.networkSyncManager.networkStatusClosure = { .offline }
        self.defaultsManager.lastOfflineToastDismissClosure = { Date.distantPast }

        // Act
        testSubject.toastViewModel.show = false
        let titleDuringExit = testSubject.toastViewModel.title
        let isOfflineShown = await waitUntil(timeout: offlineDelay * 0.8) { testSubject.toastViewModel.show }

        // Verify
        #expect(titleDuringExit == ToastView.Toast.saveFailed.title)
        #expect(isOfflineShown)
        #expect(testSubject.toastViewModel.title == ToastView.Toast.offline.title)
    }

    @Test
    func `Tapping the tip toast opens the Tip Jar`() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.tipPromotion)

        // Act
        testSubject.toastViewModel.onTap?()

        // Verify
        #expect(self.appManager.flowManager.nextScreen() == .tipJar)
    }

    @Test
    func `Tapping the reporting toast dismisses it for good and opens its screen`() {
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
    func `Going back online hides the offline toast`() {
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
    func `Hiding the offline toast is remembered`() {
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
    func `Tapping hide several times counts once`() {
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
    func `A toast with a delay shows only after it`() async {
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
    func `A toast without a delay shows right away`() async {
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
    func `A tip plays the confetti of its size`() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Act
        self.appManager.flowManager.requestToast(.tipSuccessful(.large))

        // Verify
        #expect(testSubject.confettiTier == .large)
    }

    @Test
    func `Confetti stops when the thank you toast hides`() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.tipSuccessful(.small))

        // Act
        testSubject.toastViewModel.onHide?()

        // Verify
        #expect(testSubject.confettiTier == nil)
    }

    @Test
    func `A second tip during the first thank you restarts the confetti`() async {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)
        self.appManager.flowManager.requestToast(.tipSuccessful(.small))
        testSubject.toastViewModel.show = true

        // Act
        self.appManager.flowManager.requestToast(.tipSuccessful(.large))
        let tierDuringExit = testSubject.confettiTier
        let isRestarted = await waitUntil { testSubject.confettiTier == .large }

        // Verify
        #expect(tierDuringExit == nil)
        #expect(isRestarted)
    }

    @Test
    func `Other toasts play no confetti`() {
        // Prepare
        let testSubject = OverlayWindowModifier.ViewModel(appManager: self.appManager)

        // Act
        self.appManager.flowManager.requestToast(.onClipboardSet("Email"))

        // Verify
        #expect(testSubject.confettiTier == nil)
    }

    @Test
    func `A replaced toast slides out before the new one shows`() async {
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
    func `A replaced toast sliding out does not end the new one`() {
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
    func `A new toast stays for its own time after replacing another`() async throws {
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
