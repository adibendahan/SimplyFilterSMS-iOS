//
//  FlowManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class FlowManagerTests {

    private var defaultsManager: mock_DefaultsManager!
    private var networkSyncManager: mock_NetworkSyncManager!
    private var filterListManager: mock_FilterListManager!
    private var isFirstRun = false
    private var lastSeenWhatsNewVersion = 0
    private var networkStatus: NetworkStatus = .online
    private var testSubject: FlowManager!

    init() {
        self.isFirstRun = false
        self.lastSeenWhatsNewVersion = 0
        self.networkStatus = .online
        self.defaultsManager = mock_DefaultsManager()
        self.networkSyncManager = mock_NetworkSyncManager()
        self.filterListManager = mock_FilterListManager()
        self.networkSyncManager.networkStatusClosure = { [weak self] in
            return self?.networkStatus ?? .online
        }
        self.defaultsManager.lastOfflineToastDismissClosure = { Date.distantPast }
        self.defaultsManager.isAppFirstRunClosure = { [weak self] in
            return self?.isFirstRun ?? false
        }
        self.defaultsManager.lastSeenWhatsNewVersionClosure = { [weak self] in
            return self?.lastSeenWhatsNewVersion ?? 0
        }
        self.testSubject = self.makeTestSubject()
    }

    private func makeTestSubject() -> FlowManager {
        return FlowManager(defaultsManager: self.defaultsManager,
                           networkSyncManager: self.networkSyncManager,
                           filterListManager: self.filterListManager)
    }

    private func postNetworkStatus(_ networkStatus: NetworkStatus) {
        self.networkStatus = networkStatus
        NotificationCenter.default.post(name: .networkStatusChange, object: networkStatus)
    }

    @Test
    func `The first run screen comes before a file and What's New`() {
        self.isFirstRun = true
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.enableWhatsNew()

        #expect(self.testSubject.nextScreen() == .enableExtension)
        #expect(self.testSubject.nextScreen() == nil)
    }

    @Test
    func `An import waits until the first run screen closes`() {
        self.isFirstRun = true
        #expect(self.testSubject.recordLaunch(.filterImport))

        #expect(self.testSubject.nextScreen() == .enableExtension)

        self.isFirstRun = false
        #expect(self.testSubject.nextScreen() == nil)

        self.testSubject.completeScreen(.enableExtension)
        #expect(self.testSubject.nextScreen() == .filterImport)
    }

    @Test
    func `After the first run, a file comes before What's New`() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.enableWhatsNew()

        #expect(self.testSubject.nextScreen() == .filterImport)
    }

    @Test
    func `What's New waits until it is enabled`() {
        #expect(self.testSubject.nextScreen() == nil)
        self.testSubject.enableWhatsNew()
        #expect(self.testSubject.nextScreen() == .whatsNew)
    }

    @Test
    func `What's New is skipped when a file opened the app`() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.completeScreen(.filterImport)
        self.testSubject.enableWhatsNew()

        #expect(self.testSubject.nextScreen() == nil)
    }

    @Test
    func `The last link that opened the app wins`() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        #expect(self.testSubject.recordLaunch(.tipJar))

        #expect(self.testSubject.nextScreen() == .tipJar)
    }

    @Test
    func `The first run screen comes before a screen the user asked for`() {
        self.isFirstRun = true
        self.testSubject.requestScreen(.about)

        #expect(self.testSubject.nextScreen() == .enableExtension)
    }

    @Test
    func `After the first run, a requested screen opens`() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion
        self.testSubject.requestScreen(.about)

        #expect(self.testSubject.nextScreen() == .about)
    }

    @Test
    func `What's New opens on request even when a file opened the app`() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.completeScreen(.filterImport)
        self.testSubject.requestScreen(.whatsNew)

        #expect(self.testSubject.nextScreen() == .whatsNew)
    }

    @Test
    func `A link to Enable Extension is ignored during the first run`() {
        self.isFirstRun = true
        #expect(!self.testSubject.recordLaunch(.enableExtension))
        #expect(self.testSubject.nextScreen() == .enableExtension)

        self.isFirstRun = false
        self.testSubject.completeScreen(.enableExtension)
        #expect(self.testSubject.nextScreen() == nil)
    }

    @Test
    func `A link that opens the app is accepted`() {
        #expect(self.testSubject.recordLaunch(.tipJar))
    }

    @Test
    func `A less urgent toast does not replace a waiting one`() {
        self.testSubject.requestToast(.cloudSyncOperationComplete)
        self.testSubject.requestToast(.filterListsUpdated(.aiFilteringLanguage))

        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `A more urgent toast replaces a waiting one`() {
        self.testSubject.requestToast(.filterListsUpdated(.aiFilteringLanguage))
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))

        #expect(self.testSubject.nextToast() == .filtersImported(added: 1, skipped: 0))
    }

    @Test
    func `Between equally urgent toasts, the newer one wins`() {
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))
        self.testSubject.requestToast(.filtersImported(added: 2, skipped: 0))

        #expect(self.testSubject.nextToast() == .filtersImported(added: 2, skipped: 0))
    }

    @Test
    func `A less urgent toast is dropped while another is showing`() {
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.tipPromotion)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `A failed save replaces the import result`() {
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.saveFailed)

        #expect(self.testSubject.nextToast() == .saveFailed)
    }

    @Test
    func `A finished toast makes room for the next`() {
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()
        self.testSubject.completeToast(.offline)
        self.testSubject.requestToast(.tipPromotion)

        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `Going back online ends the offline toast`() {
        self.testSubject.startAppEventToasts()
        self.postNetworkStatus(.offline)
        _ = self.testSubject.nextToast()

        self.postNetworkStatus(.online)

        #expect(!self.testSubject.isToastShowing)
        self.testSubject.requestToast(.tipPromotion)
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `Going back online drops a waiting offline toast`() {
        self.testSubject.startAppEventToasts()
        self.postNetworkStatus(.offline)

        self.postNetworkStatus(.online)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Going back online keeps any other toast`() {
        self.testSubject.startAppEventToasts()
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))
        _ = self.testSubject.nextToast()

        self.postNetworkStatus(.online)

        #expect(self.testSubject.isToastShowing)
    }

    @Test
    func `The offline toast stays away after it was just dismissed`() {
        self.defaultsManager.lastOfflineToastDismissClosure = { Date() }
        self.testSubject.startAppEventToasts()

        self.postNetworkStatus(.offline)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Starting offline shows the offline toast`() {
        self.networkStatus = .offline

        self.testSubject.startAppEventToasts()

        #expect(self.testSubject.nextToast() == .offline)
    }

    @Test
    func `A replaced toast that finishes late does not end the newer one`() {
        self.testSubject.requestToast(.cloudSyncOperationComplete)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.saveFailed)
        _ = self.testSubject.nextToast()

        self.testSubject.completeToast(.cloudSyncOperationComplete)
        self.testSubject.requestToast(.tipPromotion)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `The offline toast returns after a more urgent one if still offline`() {
        self.networkStatus = .offline
        self.testSubject.requestToast(.saveFailed)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.offline)

        self.testSubject.completeToast(.saveFailed)

        #expect(self.testSubject.nextToast() == .offline)
    }

    @Test
    func `Nothing follows a finished toast while online`() {
        self.testSubject.requestToast(.saveFailed)
        _ = self.testSubject.nextToast()

        self.testSubject.completeToast(.saveFailed)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `List updates, syncs and failed saves show a toast`() {
        self.testSubject.startAppEventToasts()

        NotificationCenter.default.post(name: .filterListsUpdated, object: FilterListCatalogEntryType.aiFilteringLanguage)
        #expect(self.testSubject.nextToast() == .filterListsUpdated(.aiFilteringLanguage))
        self.testSubject.completeToast(.filterListsUpdated(.aiFilteringLanguage))

        NotificationCenter.default.post(name: .cloudSyncOperationComplete, object: nil)
        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
        self.testSubject.completeToast(.cloudSyncOperationComplete)

        NotificationCenter.default.post(name: .filtersSaveFailed, object: nil)
        #expect(self.testSubject.nextToast() == .saveFailed)
    }

    @Test
    func `An update to lists that are off shows no toast`() {
        self.testSubject.startAppEventToasts()

        NotificationCenter.default.post(name: .filterListsUpdated, object: nil)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `A Community List update shows a Community Lists toast`() {
        self.testSubject.startAppEventToasts()

        NotificationCenter.default.post(name: .filterListsUpdated, object: FilterListCatalogEntryType.curatedCommunityList)

        #expect(self.testSubject.nextToast() == .filterListsUpdated(.curatedCommunityList))
        #expect(ToastView.Toast.filterListsUpdated(.curatedCommunityList).title == "communityLists_title"~)
    }

    @Test
    func `A nudge waits until Home is idle`() {
        var isHomeIdle = false
        self.testSubject.setHomeIdleCheck { isHomeIdle }

        self.testSubject.requestToast(.tipPromotion)
        #expect(self.testSubject.nextToast() == nil)

        isHomeIdle = true
        self.testSubject.showWaitingToast()
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `A result shows at once even when Home is busy`() {
        self.testSubject.setHomeIdleCheck { false }

        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))

        #expect(self.testSubject.nextToast() == .filtersImported(added: 1, skipped: 0))
    }

    @Test
    func `Tapping the tip nudge opens the Tip Jar`() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion
        var presentNextScreenCount = 0
        self.testSubject.setScreenPresenter { presentNextScreenCount += 1 }

        self.testSubject.didTapToast(.tipPromotion)

        #expect(presentNextScreenCount == 1)
        #expect(self.testSubject.nextScreen() == .tipJar)
    }

    @Test
    func `Tapping the reporting nudge dismisses it for good and opens its screen`() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion

        self.testSubject.didTapToast(.enableReportingExtension)

        #expect(self.defaultsManager.didDismissReportingExtensionNudgeSetCounter == 1)
        #expect(self.testSubject.nextScreen() == .enableReportingExtension)
    }

    @Test
    func `Stay Reachable is not offered during the first run`() {
        self.isFirstRun = true
        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Offering Stay Reachable shows its toast and records the session`() {
        self.defaultsManager.sessionCounterClosure = { 4 }

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == .stayReachable)
        #expect(self.defaultsManager.stayReachableToastSessions == [4])
    }

    @Test
    func `Stay Reachable is offered at once even when Home is busy`() {
        self.testSubject.setHomeIdleCheck { false }

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == .stayReachable)
    }

    @Test
    func `Stay Reachable is offered once per session`() {
        self.defaultsManager.sessionCounterClosure = { 4 }
        self.defaultsManager.stayReachableToastSessions = [4]

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Stay Reachable is offered again in a later session`() {
        self.defaultsManager.sessionCounterClosure = { 6 }
        self.defaultsManager.stayReachableToastSessions = [4]

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == .stayReachable)
        #expect(self.defaultsManager.stayReachableToastSessions == [4, 6])
    }

    @Test
    func `Stay Reachable is not offered after two sessions`() {
        self.defaultsManager.sessionCounterClosure = { 9 }
        self.defaultsManager.stayReachableToastSessions = [4, 6]

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Stay Reachable is not offered once it was opened`() {
        self.defaultsManager.didOpenStayReachable = true

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Tapping the Stay Reachable toast opens it and marks it opened`() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion

        self.testSubject.didTapToast(.stayReachable)

        #expect(self.defaultsManager.didOpenStayReachable)
        #expect(self.testSubject.nextScreen() == .stayReachable)
    }

    @Test
    func `Opening Stay Reachable from the menu marks it opened`() {
        self.testSubject.requestScreen(.stayReachable)

        #expect(self.defaultsManager.didOpenStayReachable)
    }

    @Test
    func `Dismissing the offline toast is remembered`() {
        self.testSubject.didDismissToast(.offline)

        #expect(self.defaultsManager.lastOfflineToastDismissSetCounter == 1)
    }

    @Test
    func `The tip nudge shows when it is due`() {
        self.defaultsManager.sessionCounterClosure = { 5 }
        self.defaultsManager.didTipClosure = { false }

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `A nudge does not replace the offline toast`() {
        self.defaultsManager.sessionCounterClosure = { 5 }
        self.defaultsManager.didTipClosure = { false }
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Showing a nudge records the session`() {
        self.defaultsManager.sessionCounterClosure = { 7 }
        self.defaultsManager.didTipClosure = { false }
        self.testSubject.showSessionNudges()

        _ = self.testSubject.nextToast()

        #expect(self.defaultsManager.sessionNudgeLastShownSessions["tipPromotion"] == 7)
    }

    @Test
    func `A nudge that was not shown records nothing`() {
        self.defaultsManager.sessionCounterClosure = { 7 }
        self.defaultsManager.didTipClosure = { false }

        self.testSubject.showSessionNudges()

        #expect(self.defaultsManager.sessionNudgeLastShownSessions["tipPromotion"] == nil)
    }

    @Test
    func `The tip nudge is due again five sessions after it last showed`() {
        self.defaultsManager.didTipClosure = { false }
        self.defaultsManager.sessionNudgeLastShownSessions["tipPromotion"] = 7
        self.defaultsManager.sessionCounterClosure = { 11 }

        self.testSubject.showSessionNudges()
        #expect(self.testSubject.nextToast() == nil)

        self.defaultsManager.sessionCounterClosure = { 12 }
        self.testSubject.resetSession()
        self.testSubject.showSessionNudges()
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `The tip nudge never shows after a tip`() {
        self.defaultsManager.didTipClosure = { true }
        self.defaultsManager.sessionCounterClosure = { 50 }

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `A skipped nudge shows in the next session`() {
        self.defaultsManager.didTipClosure = { false }
        self.defaultsManager.sessionCounterClosure = { 5 }
        self.testSubject.requestToast(.filterListsUpdated(.aiFilteringLanguage))
        _ = self.testSubject.nextToast()
        self.testSubject.showSessionNudges()
        self.testSubject.completeToast(.filterListsUpdated(.aiFilteringLanguage))
        #expect(self.testSubject.nextToast() == nil)

        self.defaultsManager.sessionCounterClosure = { 6 }
        self.testSubject.resetSession()
        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `When both nudges are due, the tip shows first and reporting waits a session`() {
        self.filterListManager.hasActiveFilterListsClosure = { true }
        self.defaultsManager.didTipClosure = { false }
        self.defaultsManager.sessionCounterClosure = { 6 }

        self.testSubject.showSessionNudges()
        #expect(self.testSubject.nextToast() == .tipPromotion)
        self.testSubject.completeToast(.tipPromotion)
        #expect(self.testSubject.nextToast() == nil)

        self.defaultsManager.sessionCounterClosure = { 7 }
        self.testSubject.resetSession()
        self.testSubject.showSessionNudges()
        #expect(self.testSubject.nextToast() == .enableReportingExtension)
    }

    @Test
    func `The reporting nudge never shows while AI Filtering is off`() {
        self.filterListManager.hasActiveFilterListsClosure = { false }
        self.defaultsManager.didTipClosure = { true }
        self.defaultsManager.sessionCounterClosure = { 9 }

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `A nudge waits for a running lists update`() {
        self.defaultsManager.didTipClosure = { false }
        self.defaultsManager.sessionCounterClosure = { 5 }
        var finishFilterListsUpdate: (() -> Void)?
        self.filterListManager.onFilterListsUpdateFinishedClosure = { finishFilterListsUpdate = $0 }
        self.testSubject.startAppEventToasts()

        self.testSubject.showSessionNudges()
        #expect(self.testSubject.nextToast() == nil)

        finishFilterListsUpdate?()
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `A nudge is skipped when the lists update showed a toast`() {
        self.filterListManager.hasActiveFilterListsClosure = { true }
        self.defaultsManager.didTipClosure = { false }
        self.defaultsManager.sessionCounterClosure = { 5 }
        var finishFilterListsUpdate: (() -> Void)?
        self.filterListManager.onFilterListsUpdateFinishedClosure = { finishFilterListsUpdate = $0 }
        self.testSubject.startAppEventToasts()
        self.testSubject.showSessionNudges()

        NotificationCenter.default.post(name: .filterListsUpdated, object: FilterListCatalogEntryType.aiFilteringLanguage)
        #expect(self.testSubject.nextToast() == .filterListsUpdated(.aiFilteringLanguage))
        finishFilterListsUpdate?()
        self.testSubject.completeToast(.filterListsUpdated(.aiFilteringLanguage))

        #expect(self.testSubject.nextToast() == nil)
        #expect(self.defaultsManager.sessionNudgeLastShownSessions["tipPromotion"] == nil)
    }

    @Test
    func `A waiting nudge is skipped when another toast showed meanwhile`() {
        var isHomeIdle = false
        self.testSubject.setHomeIdleCheck { isHomeIdle }
        self.testSubject.requestToast(.tipPromotion)
        self.testSubject.requestToast(.cloudSyncOperationComplete)
        _ = self.testSubject.nextToast()
        self.testSubject.completeToast(.cloudSyncOperationComplete)

        isHomeIdle = true
        self.testSubject.showWaitingToast()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `A toast waits until the first run finishes`() {
        self.isFirstRun = true

        self.testSubject.requestToast(.cloudSyncOperationComplete)
        #expect(self.testSubject.nextToast() == nil)

        self.testSubject.showWaitingToast()
        #expect(self.testSubject.nextToast() == nil)

        self.testSubject.finishFirstRun(openedSettings: false)
        self.isFirstRun = false
        self.testSubject.showWaitingToast()
        #expect(self.defaultsManager.isAppFirstRunSetCounter == 1)
        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
    }

    @Test
    func `After the first run opens Settings, a waiting toast shows on return`() {
        self.isFirstRun = true
        self.testSubject.requestToast(.cloudSyncOperationComplete)

        self.testSubject.finishFirstRun(openedSettings: true)
        self.isFirstRun = false
        self.testSubject.showWaitingToast()
        #expect(self.testSubject.nextToast() == nil)

        self.testSubject.appBecameActive()
        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
    }

    @Test
    func `A toast requested while in Settings shows on return`() {
        self.isFirstRun = true
        self.testSubject.finishFirstRun(openedSettings: true)
        self.isFirstRun = false

        self.testSubject.requestToast(.cloudSyncOperationComplete)
        #expect(self.testSubject.nextToast() == nil)

        self.testSubject.appBecameActive()
        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
    }

    @Test
    func `Returning to the app does not show a nudge while Home is busy`() {
        self.testSubject.setHomeIdleCheck { false }
        self.testSubject.requestToast(.tipPromotion)

        self.testSubject.appBecameActive()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `A toast held by the first run shows even after another toast`() {
        self.testSubject.requestToast(.onClipboardSet("Email"))
        _ = self.testSubject.nextToast()
        self.testSubject.completeToast(.onClipboardSet("Email"))
        self.isFirstRun = true
        self.testSubject.requestToast(.cloudSyncOperationComplete)

        self.isFirstRun = false
        self.testSubject.showWaitingToast()

        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
    }

    @Test
    func `An offline toast held by the first run is dropped once back online`() {
        self.isFirstRun = true
        self.testSubject.startAppEventToasts()
        self.postNetworkStatus(.offline)

        self.postNetworkStatus(.online)
        self.isFirstRun = false
        self.testSubject.showWaitingToast()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `The reporting nudge cannot replace the tip nudge`() {
        self.testSubject.requestToast(.tipPromotion)
        _ = self.testSubject.nextToast()

        self.testSubject.requestToast(.enableReportingExtension)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func `Dismissing any other toast does not silence the offline one`() {
        self.testSubject.didDismissToast(.saveFailed)

        #expect(self.defaultsManager.lastOfflineToastDismissSetCounter == 0)
    }

    @Test
    func `A new session clears shown and waiting toasts`() {
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.saveFailed)
        self.testSubject.resetSession()

        #expect(self.testSubject.nextToast() == nil)
        self.testSubject.requestToast(.tipPromotion)
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func `An accepted toast is presented`() {
        var showNextToastCount = 0
        self.testSubject.setToastPresenter { showNextToastCount += 1 }

        self.testSubject.requestToast(.offline)

        #expect(showNextToastCount == 1)
    }

    @Test
    func `A dropped toast is not presented`() {
        self.testSubject.requestToast(.saveFailed)
        var showNextToastCount = 0
        self.testSubject.setToastPresenter { showNextToastCount += 1 }

        self.testSubject.requestToast(.tipPromotion)

        #expect(showNextToastCount == 0)
    }

    @Test
    func `A toast that never showed does not count for the session`() {
        self.testSubject.requestToast(.saveFailed)

        self.testSubject.requestToast(.filterListsUpdated(.aiFilteringLanguage))

        #expect(!self.testSubject.didShowToastThisSession)
    }

    @Test
    func `A shown toast counts for the session`() {
        self.testSubject.requestToast(.onClipboardSet("Email"))

        _ = self.testSubject.nextToast()

        #expect(self.testSubject.didShowToastThisSession)
    }

    @Test
    func `A new session forgets that a toast showed`() {
        self.testSubject.requestToast(.onClipboardSet("Email"))
        _ = self.testSubject.nextToast()

        self.testSubject.resetSession()

        #expect(!self.testSubject.didShowToastThisSession)
    }
}
