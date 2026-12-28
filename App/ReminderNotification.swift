// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import UserNotifications

/// One reminder as the user sees it, with the moment the system delivers it.
struct ReminderNotification: Identifiable, Equatable, Sendable {
    /// The same reminder of the same habit on the same day keeps its id from one rebuild to
    /// the next, so a rebuild replaces it rather than adding it twice.
    let id: String
    /// The habit's emoji and name.
    let title: String
    /// The day's value against the goal, such as "Today: 3 / 8 glasses".
    let body: String
    /// Groups the reminders of one habit in Notification Center.
    let thread: String
    /// The date and the time of the delivery, to the minute, on the Gregorian calendar.
    let date: DateComponents

    /// - Parameters:
    ///   - reminder: The reminder from the plan.
    ///   - snapshot: The habit it is for. The value in the text is the habit's value on the
    ///     reminder's day as this snapshot holds it.
    ///   - timeZone: The time zone the plan was made in.
    init(_ reminder: PlannedReminder, of snapshot: HabitSnapshot, timeZone: TimeZone) {
        let habit = snapshot.habit
        let history = snapshot.history
        let day = reminder.day
        id = "reminder.\(habit.id.uuidString).\(day.year)-\(day.month)-\(day.day).\(reminder.time.minuteOfDay)"
        title = "\(habit.emoji) \(habit.name)"
        let value = history.value(on: day)
        let goal = history.rule(on: day)?.goals.dailyGoal ?? 0
        body = String(localized: "Today: \(value) / \(goal) \(habit.unit)")
        thread = habit.id.uuidString

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var date = calendar.dateComponents([.year, .month, .day, .hour, .minute],
                                           from: reminder.moment)
        date.calendar = calendar
        self.date = date
    }

    /// The request that asks the system to deliver this reminder once.
    var request: UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.threadIdentifier = thread
        content.sound = .default
        return UNNotificationRequest(
            identifier: id,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: false))
    }
}
