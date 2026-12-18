//
//  SchedulingManagerProtocol.swift
//  Simply Filter SMS
//

import Foundation
import BackgroundTasks

@MainActor
protocol SchedulingManagerProtocol: AnyObject {
    var isFinalInactivityNotificationAsk: Bool { get }

    func scheduleFilterListsProcessing()
    func handleFilterListsProcessing(task: BGProcessingTask)
    func refreshInactivityReminder()
    func shouldShowInactivityNotificationAlert() async -> Bool
    func requestInactivityNotificationPermission() async
    func recordInactivityNotificationDecline()

    #if DEBUG
    func reset()
    func scheduleInactivityReminderSoon()
    func scheduleFilterListsProcessingSoon()
    #endif // DEBUG
}
