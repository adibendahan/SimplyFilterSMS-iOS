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
    func test_firstRun_winsOverFileAndWhatsNew() {
        self.isFirstRun = true
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.enableWhatsNew()

        #expect(self.testSubject.nextScreen() == .enableExtension)
        #expect(self.testSubject.nextScreen() == nil)
    }

    @Test
    func test_importWaitsUntilFirstRunCompletes() {
        self.isFirstRun = true
        #expect(self.testSubject.recordLaunch(.filterImport))

        #expect(self.testSubject.nextScreen() == .enableExtension)

        self.isFirstRun = false
        #expect(self.testSubject.nextScreen() == nil)

        self.testSubject.completeScreen(.enableExtension)
        #expect(self.testSubject.nextScreen() == .filterImport)
    }

    @Test
    func test_afterFirstRun_fileBeatsWhatsNew() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.enableWhatsNew()

        #expect(self.testSubject.nextScreen() == .filterImport)
    }

    @Test
    func test_whatsNew_waitsUntilEnabled() {
        #expect(self.testSubject.nextScreen() == nil)
        self.testSubject.enableWhatsNew()
        #expect(self.testSubject.nextScreen() == .whatsNew)
    }

    @Test
    func test_whatsNew_skippedWhenLaunchClaimedSession() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.completeScreen(.filterImport)
        self.testSubject.enableWhatsNew()

        #expect(self.testSubject.nextScreen() == nil)
    }

    @Test
    func test_lastLaunchURLWins() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        #expect(self.testSubject.recordLaunch(.tipJar))

        #expect(self.testSubject.nextScreen() == .tipJar)
    }

    @Test
    func test_userRequest_doesNotBeatFirstRun() {
        self.isFirstRun = true
        self.testSubject.requestScreen(.about)

        #expect(self.testSubject.nextScreen() == .enableExtension)
    }

    @Test
    func test_userRequest_afterFirstRun() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion
        self.testSubject.requestScreen(.about)

        #expect(self.testSubject.nextScreen() == .about)
    }

    @Test
    func test_userRequest_whatsNew_afterLaunchClaimedSession() {
        #expect(self.testSubject.recordLaunch(.filterImport))
        self.testSubject.completeScreen(.filterImport)
        self.testSubject.requestScreen(.whatsNew)

        #expect(self.testSubject.nextScreen() == .whatsNew)
    }

    @Test
    func test_enableExtensionDeepLink_ignoredDuringFirstRun() {
        self.isFirstRun = true
        #expect(!self.testSubject.recordLaunch(.enableExtension))
        #expect(self.testSubject.nextScreen() == .enableExtension)

        self.isFirstRun = false
        self.testSubject.completeScreen(.enableExtension)
        #expect(self.testSubject.nextScreen() == nil)
    }

    @Test
    func test_recordLaunch_returnsTrueWhenQueued() {
        #expect(self.testSubject.recordLaunch(.tipJar))
    }

    @Test
    func test_toast_lowerPriorityWhilePending_keepsHigher() {
        self.testSubject.requestToast(.cloudSyncOperationComplete)
        self.testSubject.requestToast(.filterListsUpdated(.aiFilteringLanguage))

        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_toast_higherPriorityWhilePending_replaces() {
        self.testSubject.requestToast(.filterListsUpdated(.aiFilteringLanguage))
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))

        #expect(self.testSubject.nextToast() == .filtersImported(added: 1, skipped: 0))
    }

    @Test
    func test_toast_samePriority_newerReplaces() {
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))
        self.testSubject.requestToast(.filtersImported(added: 2, skipped: 0))

        #expect(self.testSubject.nextToast() == .filtersImported(added: 2, skipped: 0))
    }

    @Test
    func test_toast_lowerPriorityWhileShown_dropped() {
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.tipPromotion)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_toast_failureWhileImportResultShown_replaces() {
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.saveFailed)

        #expect(self.testSubject.nextToast() == .saveFailed)
    }

    @Test
    func test_toast_completed_freesSlot() {
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()
        self.testSubject.completeToast(.offline)
        self.testSubject.requestToast(.tipPromotion)

        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func test_backOnline_offlineShown_freesSlot() {
        self.testSubject.startAppEventToasts()
        self.postNetworkStatus(.offline)
        _ = self.testSubject.nextToast()

        self.postNetworkStatus(.online)

        #expect(!self.testSubject.isToastShowing)
        self.testSubject.requestToast(.tipPromotion)
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func test_backOnline_offlinePending_dropsIt() {
        self.testSubject.startAppEventToasts()
        self.postNetworkStatus(.offline)

        self.postNetworkStatus(.online)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_backOnline_otherShown_keepsIt() {
        self.testSubject.startAppEventToasts()
        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))
        _ = self.testSubject.nextToast()

        self.postNetworkStatus(.online)

        #expect(self.testSubject.isToastShowing)
    }

    @Test
    func test_offline_snoozed_notShown() {
        self.defaultsManager.lastOfflineToastDismissClosure = { Date() }
        self.testSubject.startAppEventToasts()

        self.postNetworkStatus(.offline)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_startAppEventToasts_alreadyOffline_showsOffline() {
        self.networkStatus = .offline

        self.testSubject.startAppEventToasts()

        #expect(self.testSubject.nextToast() == .offline)
    }

    @Test
    func test_toast_staleCompletion_keepsNewerToast() {
        self.testSubject.requestToast(.cloudSyncOperationComplete)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.saveFailed)
        _ = self.testSubject.nextToast()

        self.testSubject.completeToast(.cloudSyncOperationComplete)
        self.testSubject.requestToast(.tipPromotion)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_higherPriorityToastCompletes_stillOffline_showsOfflineAgain() {
        self.networkStatus = .offline
        self.testSubject.requestToast(.saveFailed)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.offline)

        self.testSubject.completeToast(.saveFailed)

        #expect(self.testSubject.nextToast() == .offline)
    }

    @Test
    func test_toastCompletes_online_showsNothing() {
        self.testSubject.requestToast(.saveFailed)
        _ = self.testSubject.nextToast()

        self.testSubject.completeToast(.saveFailed)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_appEvents_becomeToasts() {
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
    func test_filterListsUpdated_noActiveListUpdated_noToast() {
        self.testSubject.startAppEventToasts()

        NotificationCenter.default.post(name: .filterListsUpdated, object: nil)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_filterListsUpdated_communityList_namesCommunityLists() {
        self.testSubject.startAppEventToasts()

        NotificationCenter.default.post(name: .filterListsUpdated, object: FilterListCatalogEntryType.curatedCommunityList)

        #expect(self.testSubject.nextToast() == .filterListsUpdated(.curatedCommunityList))
        #expect(ToastView.Toast.filterListsUpdated(.curatedCommunityList).title == "communityLists_title"~)
    }

    @Test
    func test_nudge_homeBusy_waitsUntilIdle() {
        var isHomeIdle = false
        self.testSubject.setHomeIdleCheck { isHomeIdle }

        self.testSubject.requestToast(.tipPromotion)
        #expect(self.testSubject.nextToast() == nil)

        isHomeIdle = true
        self.testSubject.showWaitingToast()
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func test_result_homeBusy_showsImmediately() {
        self.testSubject.setHomeIdleCheck { false }

        self.testSubject.requestToast(.filtersImported(added: 1, skipped: 0))

        #expect(self.testSubject.nextToast() == .filtersImported(added: 1, skipped: 0))
    }

    @Test
    func test_tapTipPromotion_requestsTipJar() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion
        var presentNextScreenCount = 0
        self.testSubject.setScreenPresenter { presentNextScreenCount += 1 }

        self.testSubject.didTapToast(.tipPromotion)

        #expect(presentNextScreenCount == 1)
        #expect(self.testSubject.nextScreen() == .tipJar)
    }

    @Test
    func test_tapReportingNudge_dismissesItAndRequestsSheet() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion

        self.testSubject.didTapToast(.enableReportingExtension)

        #expect(self.defaultsManager.didDismissReportingExtensionNudgeSetCounter == 1)
        #expect(self.testSubject.nextScreen() == .enableReportingExtension)
    }

    @Test
    func test_offerStayReachable_firstRun_showsNothing() {
        self.isFirstRun = true
        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_offerStayReachable_due_showsToastAndRecordsSession() {
        self.defaultsManager.sessionCounterClosure = { 4 }

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == .stayReachable)
        #expect(self.defaultsManager.stayReachableToastSessions == [4])
    }

    @Test
    func test_offerStayReachable_homeBusy_showsImmediately() {
        self.testSubject.setHomeIdleCheck { false }

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == .stayReachable)
    }

    @Test
    func test_offerStayReachable_shownThisSession_showsNothing() {
        self.defaultsManager.sessionCounterClosure = { 4 }
        self.defaultsManager.stayReachableToastSessions = [4]

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_offerStayReachable_shownInEarlierSession_showsAgain() {
        self.defaultsManager.sessionCounterClosure = { 6 }
        self.defaultsManager.stayReachableToastSessions = [4]

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == .stayReachable)
        #expect(self.defaultsManager.stayReachableToastSessions == [4, 6])
    }

    @Test
    func test_offerStayReachable_shownMaxTimes_showsNothing() {
        self.defaultsManager.sessionCounterClosure = { 9 }
        self.defaultsManager.stayReachableToastSessions = [4, 6]

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_offerStayReachable_sheetOpened_showsNothing() {
        self.defaultsManager.didOpenStayReachable = true

        self.testSubject.offerStayReachable()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_tapStayReachable_marksOpenedAndRequestsSheet() {
        self.lastSeenWhatsNewVersion = currentWhatsNewVersion

        self.testSubject.didTapToast(.stayReachable)

        #expect(self.defaultsManager.didOpenStayReachable)
        #expect(self.testSubject.nextScreen() == .stayReachable)
    }

    @Test
    func test_requestStayReachableFromMenu_marksOpened() {
        self.testSubject.requestScreen(.stayReachable)

        #expect(self.defaultsManager.didOpenStayReachable)
    }

    @Test
    func test_dismissOffline_recordsSnooze() {
        self.testSubject.didDismissToast(.offline)

        #expect(self.defaultsManager.lastOfflineToastDismissSetCounter == 1)
    }

    @Test
    func test_showSessionNudges_tipDue_showsTip() {
        self.defaultsManager.sessionCounterClosure = { 5 }
        self.defaultsManager.didTipClosure = { false }

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func test_showSessionNudges_offlineShowing_keepsOffline() {
        self.defaultsManager.sessionCounterClosure = { 5 }
        self.defaultsManager.didTipClosure = { false }
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_sessionNudge_shown_recordsSession() {
        self.defaultsManager.sessionCounterClosure = { 7 }
        self.defaultsManager.didTipClosure = { false }
        self.testSubject.showSessionNudges()

        _ = self.testSubject.nextToast()

        #expect(self.defaultsManager.sessionNudgeLastShownSessions["tipPromotion"] == 7)
    }

    @Test
    func test_sessionNudge_requestedButNotShown_recordsNothing() {
        self.defaultsManager.sessionCounterClosure = { 7 }
        self.defaultsManager.didTipClosure = { false }

        self.testSubject.showSessionNudges()

        #expect(self.defaultsManager.sessionNudgeLastShownSessions["tipPromotion"] == nil)
    }

    @Test
    func test_tipPromotion_dueCountsFromLastShown() {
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
    func test_tipPromotion_tipped_neverDue() {
        self.defaultsManager.didTipClosure = { true }
        self.defaultsManager.sessionCounterClosure = { 50 }

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_skippedNudge_dueNextSession() {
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
    func test_bothNudgesDue_tipFirstReportingNextSession() {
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
    func test_reportingNudge_noActiveFilterLists_neverDue() {
        self.filterListManager.hasActiveFilterListsClosure = { false }
        self.defaultsManager.didTipClosure = { true }
        self.defaultsManager.sessionCounterClosure = { 9 }

        self.testSubject.showSessionNudges()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_sessionNudge_filterListsUpdateInProgress_waitsForIt() {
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
    func test_sessionNudge_filterListsUpdateShowedToast_skipsNudge() {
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
    func test_waitingNudge_otherToastShowedMeanwhile_skipped() {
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
    func test_firstRun_toastWaitsUntilFirstRunFinishes() {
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
    func test_firstRun_openedSettings_waitsUntilAppIsActive() {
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
    func test_firstRun_openedSettings_toastWhileAway_waitsUntilAppIsActive() {
        self.isFirstRun = true
        self.testSubject.finishFirstRun(openedSettings: true)
        self.isFirstRun = false

        self.testSubject.requestToast(.cloudSyncOperationComplete)
        #expect(self.testSubject.nextToast() == nil)

        self.testSubject.appBecameActive()
        #expect(self.testSubject.nextToast() == .cloudSyncOperationComplete)
    }

    @Test
    func test_appBecameActive_notBackFromSettings_nudgeKeepsWaiting() {
        self.testSubject.setHomeIdleCheck { false }
        self.testSubject.requestToast(.tipPromotion)

        self.testSubject.appBecameActive()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_firstRun_waitingToast_shownEvenAfterAnotherToast() {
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
    func test_firstRun_offlineWaiting_backOnline_dropsIt() {
        self.isFirstRun = true
        self.testSubject.startAppEventToasts()
        self.postNetworkStatus(.offline)

        self.postNetworkStatus(.online)
        self.isFirstRun = false
        self.testSubject.showWaitingToast()

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_tipShown_reportingNudgeCannotReplaceIt() {
        self.testSubject.requestToast(.tipPromotion)
        _ = self.testSubject.nextToast()

        self.testSubject.requestToast(.enableReportingExtension)

        #expect(self.testSubject.nextToast() == nil)
    }

    @Test
    func test_dismissOtherToast_recordsNothing() {
        self.testSubject.didDismissToast(.saveFailed)

        #expect(self.defaultsManager.lastOfflineToastDismissSetCounter == 0)
    }

    @Test
    func test_resetSession_clearsToasts() {
        self.testSubject.requestToast(.offline)
        _ = self.testSubject.nextToast()
        self.testSubject.requestToast(.saveFailed)
        self.testSubject.resetSession()

        #expect(self.testSubject.nextToast() == nil)
        self.testSubject.requestToast(.tipPromotion)
        #expect(self.testSubject.nextToast() == .tipPromotion)
    }

    @Test
    func test_requestToast_accepted_showsNextToast() {
        var showNextToastCount = 0
        self.testSubject.setToastPresenter { showNextToastCount += 1 }

        self.testSubject.requestToast(.offline)

        #expect(showNextToastCount == 1)
    }

    @Test
    func test_requestToast_dropped_doesNotShowNextToast() {
        self.testSubject.requestToast(.saveFailed)
        var showNextToastCount = 0
        self.testSubject.setToastPresenter { showNextToastCount += 1 }

        self.testSubject.requestToast(.tipPromotion)

        #expect(showNextToastCount == 0)
    }

    @Test
    func test_didShowToastThisSession_requestedAndDropped_false() {
        self.testSubject.requestToast(.saveFailed)

        self.testSubject.requestToast(.filterListsUpdated(.aiFilteringLanguage))

        #expect(!self.testSubject.didShowToastThisSession)
    }

    @Test
    func test_didShowToastThisSession_shown_true() {
        self.testSubject.requestToast(.onClipboardSet("Email"))

        _ = self.testSubject.nextToast()

        #expect(self.testSubject.didShowToastThisSession)
    }

    @Test
    func test_resetSession_clearsDidShowToast() {
        self.testSubject.requestToast(.onClipboardSet("Email"))
        _ = self.testSubject.nextToast()

        self.testSubject.resetSession()

        #expect(!self.testSubject.didShowToastThisSession)
    }
}
