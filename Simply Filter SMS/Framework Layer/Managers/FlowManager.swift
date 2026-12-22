//
//  FlowManager.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 16/08/2026.
//

import Foundation

@MainActor
class FlowManager: FlowManagerProtocol {

    //MARK: - Initialization -
    init(defaultsManager: DefaultsManagerProtocol,
         networkSyncManager: NetworkSyncManagerProtocol,
         filterListManager: FilterListManagerProtocol) {
        self.defaultsManager = defaultsManager
        self.networkSyncManager = networkSyncManager
        self.filterListManager = filterListManager
        self.startedAsFirstRun = defaultsManager.isAppFirstRun
    }


    //MARK: - Public API (FlowManagerProtocol) -
    func recordLaunch(_ screen: Screen) -> Bool {
        if screen == .enableExtension && self.defaultsManager.isAppFirstRun {
            Log.debug("launch screen, screen: \(screen), firstRun: \(true) → skipped")
            return false
        }

        Log.debug("launch screen recorded, screen: \(screen)")
        self.pendingLaunchScreen = screen
        self.launchActionClaimedSession = true
        return true
    }

    func setScreenPresenter(_ presentNextScreen: @escaping () -> Void) {
        self.presentNextScreen = presentNextScreen
    }

    func requestScreen(_ screen: Screen) {
        Log.debug("screen requested, screen: \(screen)")
        if screen == .stayReachable {
            self.defaultsManager.didOpenStayReachable = true
        }
        self.pendingUserRequest = screen
        self.presentNextScreen()
    }

    func enableWhatsNew() {
        self.whatsNewEnabled = true
    }

    func nextScreen() -> Screen? {
        if self.activeScreen != nil {
            return nil
        }

        if self.defaultsManager.isAppFirstRun {
            Log.debug("next screen, screen: \(Screen.enableExtension), reason: 'firstRun'")
            self.activeScreen = .enableExtension
            return .enableExtension
        }

        if let screen = self.pendingLaunchScreen {
            Log.debug("next screen, screen: \(screen), reason: 'launch'")
            self.activeScreen = screen
            return screen
        }

        if self.whatsNewEnabled && self.shouldShowWhatsNew {
            Log.debug("next screen, screen: \(Screen.whatsNew), reason: 'whatsNew', lastSeenVersion: \(self.defaultsManager.lastSeenWhatsNewVersion), currentVersion: \(currentWhatsNewVersion)")
            self.activeScreen = .whatsNew
            return .whatsNew
        }

        if let screen = self.pendingUserRequest {
            Log.debug("next screen, screen: \(screen), reason: 'userRequest'")
            self.activeScreen = screen
            return screen
        }

        let lastSeenVersion = self.defaultsManager.lastSeenWhatsNewVersion
        guard lastSeenVersion < currentWhatsNewVersion else {
            Log.debug("no screen due")
            return nil
        }
        Log.debug("What's New held back, enabled: \(self.whatsNewEnabled), startedAsFirstRun: \(self.startedAsFirstRun), launchClaimedSession: \(self.launchActionClaimedSession), lastSeenVersion: \(lastSeenVersion), currentVersion: \(currentWhatsNewVersion)")
        return nil
    }

    func finishFirstRun(openedSettings: Bool) {
        Log.debug("first run finished, openedSettings: \(openedSettings)")
        self.defaultsManager.isAppFirstRun = false
        self.isAwaitingReturnFromSettings = openedSettings
    }

    func appBecameActive() {
        guard self.isAwaitingReturnFromSettings else { return }
        Log.debug("back from Settings → showing waiting toast")
        self.isAwaitingReturnFromSettings = false
        self.showWaitingToast()
    }

    func completeScreen(_ screen: Screen) {
        Log.debug("screen completed, screen: \(screen)")
        if self.activeScreen == screen {
            self.activeScreen = nil
        }

        if self.pendingLaunchScreen == screen {
            self.pendingLaunchScreen = nil
        }

        if self.pendingUserRequest == screen {
            self.pendingUserRequest = nil
        }
    }

    func resetSession() {
        Log.debug("session reset")
        self.pendingLaunchScreen = nil
        self.pendingUserRequest = nil
        self.activeScreen = nil
        self.launchActionClaimedSession = false
        self.whatsNewEnabled = false
        self.startedAsFirstRun = self.defaultsManager.isAppFirstRun
        self.shownToast = nil
        self.pendingToast = nil
        self.waitingToast = nil
        self.didShowToastThisSession = false
    }


    //MARK: - Toasts -
    private(set) var didShowToastThisSession = false

    var isToastShowing: Bool {
        return self.shownToast != nil
    }

    func startAppEventToasts() {
        self.showOfflineIfStillOffline()

        guard !self.didAddObservers else { return }
        self.didAddObservers = true

        NotificationCenter.default.addObserver(forName: .cloudSyncOperationComplete, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.requestToast(.cloudSyncOperationComplete)
            }
        }

        NotificationCenter.default.addObserver(forName: .filtersSaveFailed, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.requestToast(.saveFailed)
            }
        }

        NotificationCenter.default.addObserver(forName: .networkStatusChange, object: nil, queue: .main) { [weak self] notification in
            guard let networkStatus = notification.object as? NetworkStatus else { return }
            MainActor.assumeIsolated {
                self?.networkStatusChanged(to: networkStatus)
            }
        }

        NotificationCenter.default.addObserver(forName: .filterListsUpdated, object: nil, queue: .main) { [weak self] notification in
            let entryType = notification.object as? FilterListCatalogEntryType
            MainActor.assumeIsolated {
                guard let self else { return }
                guard let entryType else {
                    Log.debug("filter lists updated, active lists updated: \(false) → no toast")
                    return
                }
                self.requestToast(.filterListsUpdated(entryType))
            }
        }
    }

    func setToastPresenter(_ showNextToast: @escaping () -> Void) {
        self.showNextToast = showNextToast
    }

    func setHomeIdleCheck(_ isHomeIdle: @escaping () -> Bool) {
        self.isHomeIdle = isHomeIdle
    }

    func requestToast(_ toast: ToastView.Toast) {
        #if DEBUG
        RegressionProbe.shared.record(.toastRequested, subject: toast.logName, change: 1)
        guard !ProcessInfo.processInfo.isUsingScreenshotData else {
            Log.debug("screenshot mode, toast: \(toast.logName) → dropped")
            return
        }
        #endif // DEBUG
        guard self.mustWait(toast) else {
            self.enqueue(toast)
            return
        }

        guard !toast.isOutranked(by: self.waitingToast) else {
            Log.debug("must wait, toast: \(toast.logName), waiting: \(self.waitingToast?.logName) → dropped")
            #if DEBUG
            RegressionProbe.shared.record(.toastDropped, subject: toast.logName, change: 1)
            #endif // DEBUG
            return
        }
        Log.debug("must wait, toast: \(toast.logName), firstRun: \(self.defaultsManager.isAppFirstRun), awaitingSettingsReturn: \(self.isAwaitingReturnFromSettings) → waiting")
        self.waitingToast = toast
    }

    func nextToast() -> ToastView.Toast? {
        guard let toast = self.pendingToast else { return nil }
        self.pendingToast = nil
        self.shownToast = toast
        self.didShowToastThisSession = true
        self.recordShownNudge(toast)
        self.recordShownStayReachable(toast)
        return toast
    }

    func completeToast(_ toast: ToastView.Toast) {
        guard self.shownToast == toast else { return }
        self.shownToast = nil
        self.showOfflineIfStillOffline()
    }

    func didTapToast(_ toast: ToastView.Toast) {
        Log.debug("toast tapped, toast: \(toast.logName)")
        switch toast {
        case .enableReportingExtension:
            self.defaultsManager.didDismissReportingExtensionNudge = true
            self.requestScreen(.enableReportingExtension)

        case .tipPromotion:
            self.requestScreen(.tipJar)

        case .stayReachable:
            self.requestScreen(.stayReachable)

        default:
            break
        }
    }

    func didDismissToast(_ toast: ToastView.Toast) {
        Log.debug("toast dismissed, toast: \(toast.logName)")
        switch toast {
        case .offline:
            self.defaultsManager.lastOfflineToastDismiss = Date()

        default:
            break
        }
    }

    func showSessionNudges() {
        self.filterListManager.onFilterListsUpdateFinished { [weak self] in
            self?.tryShowSessionNudge()
        }
    }

    func offerStayReachable() {
        let isFirstRun = self.defaultsManager.isAppFirstRun
        let didOpen = self.defaultsManager.didOpenStayReachable
        let shownSessions = self.defaultsManager.stayReachableToastSessions
        let session = self.defaultsManager.sessionCounter
        let wasShownThisSession = shownSessions.contains(session)
        let hasShowsLeft = shownSessions.count < kStayReachableToastMaxShows
        let isDue = !isFirstRun && !didOpen && !wasShownThisSession && hasShowsLeft
        Log.debug("stay reachable offered, firstRun: \(isFirstRun), opened: \(didOpen), shows: \(shownSessions.count), maxShows: \(kStayReachableToastMaxShows), shownThisSession: \(wasShownThisSession), due: \(isDue)")
        guard isDue else { return }
        self.requestToast(.stayReachable)
    }

    func showWaitingToast() {
        guard let waitingToast = self.waitingToast else { return }
        guard !self.mustWait(waitingToast) else {
            Log.debug("must wait, toast: \(waitingToast.logName), firstRun: \(self.defaultsManager.isAppFirstRun), awaitingSettingsReturn: \(self.isAwaitingReturnFromSettings) → still waiting")
            return
        }
        self.waitingToast = nil

        let isSkippedNudge = waitingToast.isNudge && self.didShowToastThisSession
        guard !isSkippedNudge else {
            Log.debug("another toast showed this session, nudge: \(waitingToast.logName) → skipped")
            return
        }
        self.enqueue(waitingToast)
    }


    //MARK: - Private -
    private let defaultsManager: DefaultsManagerProtocol
    private let networkSyncManager: NetworkSyncManagerProtocol
    private let filterListManager: FilterListManagerProtocol
    private var startedAsFirstRun: Bool
    private var launchActionClaimedSession = false
    private var isAwaitingReturnFromSettings = false
    private var whatsNewEnabled = false
    private var activeScreen: Screen?
    private var pendingLaunchScreen: Screen?
    private var pendingUserRequest: Screen?
    private var shownToast: ToastView.Toast?
    private var pendingToast: ToastView.Toast?
    private var waitingToast: ToastView.Toast?
    private var presentNextScreen: () -> Void = {}
    private var showNextToast: () -> Void = {}
    private var isHomeIdle: () -> Bool = { true }
    private var didAddObservers = false

    private var shouldShowWhatsNew: Bool {
        return self.startedAsFirstRun == false
            && self.defaultsManager.isAppFirstRun == false
            && self.launchActionClaimedSession == false
            && WhatsNewEntry.allCases.isEmpty == false
            && currentWhatsNewVersion > self.defaultsManager.lastSeenWhatsNewVersion
    }

    private var isOfflineToastSnoozed: Bool {
        guard let lastDismissDate = self.defaultsManager.lastOfflineToastDismiss,
              let snoozeDuration = ToastView.Toast.offline.snoozeAfterHide else { return false }
        return lastDismissDate.addingTimeInterval(snoozeDuration) > Date()
    }

    private func mustWait(_ toast: ToastView.Toast) -> Bool {
        let isFirstRun = self.defaultsManager.isAppFirstRun
        let isNudgeWithHomeBusy = toast.isNudge && !self.isHomeIdle()
        return isFirstRun || self.isAwaitingReturnFromSettings || isNudgeWithHomeBusy
    }

    private func enqueue(_ toast: ToastView.Toast) {
        guard !toast.isOutranked(by: self.shownToast, self.pendingToast) else {
            Log.debug("outranked, toast: \(toast.logName), shown: \(self.shownToast?.logName), pending: \(self.pendingToast?.logName) → dropped")
            #if DEBUG
            RegressionProbe.shared.record(.toastDropped, subject: toast.logName, change: 1)
            #endif // DEBUG
            return
        }
        self.pendingToast = toast
        self.showNextToast()
    }

    private func cancel(_ toast: ToastView.Toast) {
        if self.pendingToast == toast {
            self.pendingToast = nil
        }

        if self.waitingToast == toast {
            self.waitingToast = nil
        }

        guard self.shownToast == toast else { return }
        self.shownToast = nil
        Log.debug("toast cancelled, toast: \(toast.logName)")
        self.showNextToast()
    }

    private func networkStatusChanged(to networkStatus: NetworkStatus) {
        guard networkStatus == .online else {
            guard !self.isOfflineToastSnoozed else {
                Log.debug("offline toast snoozed, lastDismiss: \(self.defaultsManager.lastOfflineToastDismiss) → skipped")
                return
            }
            self.requestToast(.offline)
            return
        }
        self.cancel(.offline)
    }

    private func showOfflineIfStillOffline() {
        guard self.networkSyncManager.networkStatus == .offline else { return }
        guard !self.isOfflineToastSnoozed else {
            Log.debug("still offline, offline toast snoozed, lastDismiss: \(self.defaultsManager.lastOfflineToastDismiss) → skipped")
            return
        }
        self.requestToast(.offline)
    }

    private func isDue(_ nudge: ToastView.Toast) -> Bool {
        guard let key = nudge.nudgeKey,
              let interval = nudge.nudgeSessionInterval else { return false }
        let lastShownSession = self.defaultsManager.sessionNudgeLastShownSessions[key] ?? 0
        let sessionsSinceShown = self.defaultsManager.sessionCounter - lastShownSession
        guard sessionsSinceShown >= interval else {
            Log.debug("nudge checked, nudge: \(nudge.logName), sessionsSinceShown: \(sessionsSinceShown), interval: \(interval) → not due")
            return false
        }

        switch nudge {
        case .tipPromotion:
            let didTip = self.defaultsManager.didTip
            Log.debug("nudge checked, nudge: \(nudge.logName), sessionsSinceShown: \(sessionsSinceShown), didTip: \(didTip), due: \(!didTip)")
            return !didTip

        case .enableReportingExtension:
            let isFirstRun = self.defaultsManager.isAppFirstRun
            let didDismiss = self.defaultsManager.didDismissReportingExtensionNudge
            let hasActiveFilterLists = self.filterListManager.hasActiveFilterLists
            let isDue = !isFirstRun && !didDismiss && hasActiveFilterLists
            Log.debug("nudge checked, nudge: \(nudge.logName), sessionsSinceShown: \(sessionsSinceShown), firstRun: \(isFirstRun), dismissed: \(didDismiss), aiFiltering: \(hasActiveFilterLists), due: \(isDue)")
            return isDue

        default:
            return false
        }
    }

    private func tryShowSessionNudge() {
        guard !self.didShowToastThisSession else {
            Log.debug("another toast showed this session → skipped")
            return
        }

        let dueNudges = ToastView.Toast.allNudges.filter { self.isDue($0) }
        let mostUrgentNudge = dueNudges.min { $0.priority < $1.priority }
        guard let mostUrgentNudge else { return }
        Log.debug("nudges due, due: \(dueNudges.map(\.logName)), mostUrgent: \(mostUrgentNudge.logName)")
        self.requestToast(mostUrgentNudge)
    }

    private func recordShownNudge(_ toast: ToastView.Toast) {
        guard let key = toast.nudgeKey else { return }
        self.defaultsManager.sessionNudgeLastShownSessions[key] = self.defaultsManager.sessionCounter
    }

    private func recordShownStayReachable(_ toast: ToastView.Toast) {
        guard toast == .stayReachable else { return }
        self.defaultsManager.stayReachableToastSessions.append(self.defaultsManager.sessionCounter)
    }
}
