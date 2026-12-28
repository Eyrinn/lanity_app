// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import UserNotifications

/// Where the pending reminders are kept until the system delivers them.
protocol ReminderCenter: Sendable {
    /// Makes `reminders` the only pending ones. Throws `RemindersNotAllowed` when the user has
    /// not allowed notifications.
    func replacePending(with reminders: [ReminderNotification]) async throws
}

/// The user has not allowed notifications, so the system keeps no reminder pending.
struct RemindersNotAllowed: Error {}

/// The system's notification center.
struct SystemReminderCenter: ReminderCenter {
    /// Removes the pending requests that are not in `reminders` first, so the app stays within
    /// the number the system keeps, then adds the rest. A request with the id of a pending one
    /// takes its place. Throws `RemindersNotAllowed` after the removal when the user has not
    /// allowed notifications, because the system refuses every request then.
    func replacePending(with reminders: [ReminderNotification]) async throws {
        let center = UNUserNotificationCenter.current()
        let planned = Set(reminders.map(\.id))
        let stale = await center.pendingNotificationRequests().map(\.identifier)
            .filter { !planned.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: stale)
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined, .denied: throw RemindersNotAllowed()
        default: break
        }
        for reminder in reminders {
            try await center.add(reminder.request)
        }
    }
}
