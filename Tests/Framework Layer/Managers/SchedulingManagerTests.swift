//
//  SchedulingManagerTests.swift
//  Tests
//

import Foundation
import Testing
import UserNotifications
@testable import Simply_Filter_SMS

@MainActor
final class SchedulingManagerTests {

    private var filterListManager: mock_FilterListManager!
    private var defaultsManager: mock_DefaultsManager!
    private var userNotificationCenterService: mock_UserNotificationCenterService!
    private var testSubject: SchedulingManager!

    private var hasActiveFilterLists = true
    private var authorizationStatus: UNAuthorizationStatus = .notDetermined
    private var sessionCounter = 0

    init() {
        self.hasActiveFilterLists = true
        self.authorizationStatus = .notDetermined
        self.sessionCounter = 2

        self.filterListManager = mock_FilterListManager()
        self.filterListManager.hasActiveFilterListsClosure = { [weak self] in
            return self?.hasActiveFilterLists ?? true
        }

        self.defaultsManager = mock_DefaultsManager()
        self.defaultsManager.sessionCounterClosure = { [weak self] in
            return self?.sessionCounter ?? 0
        }

        self.userNotificationCenterService = mock_UserNotificationCenterService()
        self.userNotificationCenterService.authorizationStatusClosure = { [weak self] in
            return self?.authorizationStatus ?? .notDetermined
        }

        self.testSubject = SchedulingManager(filterListManager: self.filterListManager,
                                             defaultsManager: self.defaultsManager,
                                             userNotificationCenterService: self.userNotificationCenterService)
    }


    //MARK: - Asking -
    @Test
    func `The reminder is never offered in the first session`() async {
        self.sessionCounter = 1

        let shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()

        #expect(!shouldShow)
    }

    @Test
    func `The reminder is offered when AI Filtering is on and alerts are not allowed`() async {
        let shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()

        #expect(shouldShow)
    }

    @Test
    func `The reminder is not offered while AI Filtering is off`() async {
        self.hasActiveFilterLists = false

        let shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()

        #expect(!shouldShow)
    }

    @Test
    func `The reminder is not offered when alerts are already allowed`() async {
        self.authorizationStatus = .authorized

        let shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()

        #expect(!shouldShow)
    }

    @Test
    func `Checking whether to offer the reminder changes nothing`() async {
        _ = await self.testSubject.shouldShowInactivityNotificationAlert()

        #expect(self.defaultsManager.inactivityNotificationDeclineCount == 0)
        #expect(self.defaultsManager.inactivityNotificationLastDeclineSession == 0)
        #expect(!self.defaultsManager.inactivityNotificationWasGranted)
        #expect(self.userNotificationCenterService.scheduleCounter == 0)
    }

    @Test
    func `After a decline, the reminder is offered again only some sessions later`() async {
        self.testSubject.recordInactivityNotificationDecline()

        var shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()
        #expect(!shouldShow)

        self.sessionCounter += kInactivityNotificationMinSessionsBetweenAsks - 1
        shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()
        #expect(!shouldShow)

        self.sessionCounter += 1
        shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()
        #expect(shouldShow)
    }

    @Test
    func `The reminder is not offered again after the last decline`() async {
        for ask in 1...kInactivityNotificationMaxAsks {
            let shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()
            #expect(shouldShow, "expected ask #\(ask) to be offered")

            self.testSubject.recordInactivityNotificationDecline()
            self.sessionCounter += kInactivityNotificationMinSessionsBetweenAsks
        }

        let shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()
        #expect(!shouldShow)
    }

    @Test
    func `Only the last offer is marked as final`() {
        #expect(!self.testSubject.isFinalInactivityNotificationAsk)

        self.defaultsManager.inactivityNotificationDeclineCount = kInactivityNotificationMaxAsks - 1
        #expect(self.testSubject.isFinalInactivityNotificationAsk)
    }


    //MARK: - Permission -
    @Test
    func `Allowing alerts schedules the reminder`() async {
        self.userNotificationCenterService.requestAlertAuthorizationClosure = { [weak self] in
            self?.authorizationStatus = .authorized
            return true
        }
        let scheduled = self.expectReminderScheduled()

        await self.testSubject.requestInactivityNotificationPermission()

        #expect(await scheduled.wait(timeout: 1))
        #expect(self.defaultsManager.inactivityNotificationWasGranted)
        #expect(self.defaultsManager.inactivityNotificationDeclineCount == 0)
    }

    @Test
    func `Denying alerts counts as a decline`() async {
        self.userNotificationCenterService.requestAlertAuthorizationClosure = { return false }
        self.sessionCounter = 7

        await self.testSubject.requestInactivityNotificationPermission()

        #expect(!self.defaultsManager.inactivityNotificationWasGranted)
        #expect(self.defaultsManager.inactivityNotificationDeclineCount == 1)
        #expect(self.defaultsManager.inactivityNotificationLastDeclineSession == 7)
    }

    @Test
    func `Turning alerts off in Settings starts the offers over`() async {
        self.defaultsManager.inactivityNotificationWasGranted = true
        self.defaultsManager.inactivityNotificationDeclineCount = kInactivityNotificationMaxAsks
        self.defaultsManager.inactivityNotificationLastDeclineSession = 4
        self.authorizationStatus = .denied
        let settled = self.expectReminderScheduled()

        self.testSubject.refreshInactivityReminder()

        #expect(await !settled.wait(timeout: 0.5))
        #expect(!self.defaultsManager.inactivityNotificationWasGranted)
        #expect(self.defaultsManager.inactivityNotificationDeclineCount == 0)
        #expect(self.defaultsManager.inactivityNotificationLastDeclineSession == 0)

        let shouldShow = await self.testSubject.shouldShowInactivityNotificationAlert()
        #expect(shouldShow)
    }

    @Test
    func `Declines are kept for someone who never allowed alerts`() async {
        self.testSubject.recordInactivityNotificationDecline()
        self.authorizationStatus = .denied
        let settled = self.expectReminderScheduled()

        self.testSubject.refreshInactivityReminder()

        #expect(await !settled.wait(timeout: 0.5))
        #expect(self.defaultsManager.inactivityNotificationDeclineCount == 1)
    }


    //MARK: - Reminder -
    @Test
    func `The reminder is scheduled about a month ahead`() async {
        self.authorizationStatus = .authorized
        let scheduled = self.expectReminderScheduled()

        self.testSubject.refreshInactivityReminder()

        #expect(await scheduled.wait(timeout: 1))
        let request = self.userNotificationCenterService.scheduledRequest
        #expect(request?.identifier == kInactivityReminderNotificationIdentifier)
        #expect(self.defaultsManager.inactivityNotificationWasGranted)

        let trigger = request?.trigger as? UNCalendarNotificationTrigger
        #expect(trigger?.repeats == true)
        #expect(trigger?.dateComponents.hour == kInactivityReminderHour)
        #expect(trigger?.dateComponents.minute == 0)
        #expect(trigger?.dateComponents.day ?? 0 <= kInactivityReminderLatestDay)

        let secondsUntilFirstFire = trigger?.nextTriggerDate()?.timeIntervalSinceNow ?? 0
        #expect(secondsUntilFirstFire > 26 * 24 * 60 * 60)
        #expect(secondsUntilFirstFire < 31 * 24 * 60 * 60)
    }

    @Test
    func `Refreshing only cancels the reminder when alerts are not allowed`() async {
        let settled = self.expectReminderScheduled()

        self.testSubject.refreshInactivityReminder()

        #expect(await !settled.wait(timeout: 0.5))
        #expect(self.userNotificationCenterService.cancelPendingNotificationCounter == 1)
    }

    @Test
    func `Refreshing only cancels the reminder when AI Filtering is off`() async {
        self.authorizationStatus = .authorized
        self.hasActiveFilterLists = false
        let settled = self.expectReminderScheduled()

        self.testSubject.refreshInactivityReminder()

        #expect(await !settled.wait(timeout: 0.5))
        #expect(self.userNotificationCenterService.cancelPendingNotificationCounter == 1)
    }

    @Test
    func `Turning AI Filtering off cancels the reminder`() async {
        self.hasActiveFilterLists = false
        let cancelled = TestExpectation("reminder cancelled")
        self.userNotificationCenterService.cancelPendingNotificationClosure = { _ in cancelled.fulfill() }

        NotificationCenter.default.post(name: .filtersStateChanged, object: nil)

        #expect(await cancelled.wait(timeout: 1))
    }

    @Test
    func `Editing filters leaves the reminder alone while AI Filtering is on`() async {
        let cancelled = TestExpectation("reminder cancelled")
        self.userNotificationCenterService.cancelPendingNotificationClosure = { _ in cancelled.fulfill() }

        NotificationCenter.default.post(name: .filtersStateChanged, object: nil)

        #expect(await !cancelled.wait(timeout: 0.5))
    }


    //MARK: - Private -
    private func expectReminderScheduled() -> TestExpectation {
        let expectation = TestExpectation("inactivity reminder scheduled")
        self.userNotificationCenterService.scheduleClosure = { _ in expectation.fulfill() }
        return expectation
    }
}
