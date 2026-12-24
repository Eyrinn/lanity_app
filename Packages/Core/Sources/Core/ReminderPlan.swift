// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// One reminder the app keeps scheduled with the system: a habit's reminder time on one day.
public struct PlannedReminder: Hashable, Sendable {
    /// The habit the reminder is for.
    public let habitID: Habit.ID
    /// The day the reminder counts for, after the day boundary.
    public let day: Day
    /// The reminder time it was made from.
    public let time: ReminderTime
    /// The moment the reminder is delivered.
    public let moment: Date

    public init(habitID: Habit.ID, day: Day, time: ReminderTime, moment: Date) {
        self.habitID = habitID
        self.day = day
        self.time = time
        self.moment = moment
    }
}

/// The reminders to keep scheduled at one moment. Nothing here reads a clock, a calendar
/// setting or storage: the caller passes them in, and rebuilds the plan when any of them
/// changes.
public enum ReminderPlan {
    /// The most local notifications iOS keeps pending for one app.
    public static let systemLimit = 64

    /// The number of days, today included, whose reminders the plan looks at.
    public static let windowDays = 14

    /// The nearest reminders after `now`, at most `limit`, earliest first.
    ///
    /// A habit's reminder time is planned on each day of the window when all of these
    /// hold: the habit is active, its reminders are on, the rule in force on that day
    /// schedules it, and the moment is after `now`. On today, a habit whose value already
    /// reached its daily goal gets no more reminders. The window starts on the day `now`
    /// counts for and covers `windowDays` days.
    ///
    /// A reminder time before the day boundary counts for the day before its calendar date,
    /// the way `CalendarSettings.day(of:in:)` counts a step at that time. With a 03:00
    /// boundary, a 01:30 reminder for Monday is delivered at 01:30 on Tuesday's date.
    ///
    /// Reminders at the same moment keep the habits' `position` order.
    public static func reminders(for habits: [HabitSnapshot], now: Date,
                                 settings: CalendarSettings, timeZone: TimeZone,
                                 limit: Int = systemLimit) -> [PlannedReminder] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = settings.day(of: now, in: timeZone)

        var candidates: [(position: Int, reminder: PlannedReminder)] = []
        for snapshot in habits where !snapshot.habit.isArchived && snapshot.habit.remindersEnabled {
            let history = snapshot.history
            for offset in 0..<windowDays {
                let day = today.adding(days: offset)
                guard history.isScheduled(on: day) else { continue }
                if day == today, history.isDone(today) { continue }
                for time in snapshot.reminders {
                    let date = time.hour < settings.dayBoundaryHour ? day.adding(days: 1) : day
                    let components = DateComponents(year: date.year, month: date.month, day: date.day,
                                                    hour: time.hour, minute: time.minute)
                    guard let moment = calendar.date(from: components), moment > now else { continue }
                    candidates.append((snapshot.habit.position,
                                       PlannedReminder(habitID: snapshot.habit.id, day: day,
                                                       time: time, moment: moment)))
                }
            }
        }

        candidates.sort { lhs, rhs in
            if lhs.reminder.moment != rhs.reminder.moment {
                return lhs.reminder.moment < rhs.reminder.moment
            }
            if lhs.position != rhs.position { return lhs.position < rhs.position }
            return lhs.reminder.habitID.uuidString < rhs.reminder.habitID.uuidString
        }
        return candidates.prefix(max(limit, 0)).map(\.reminder)
    }
}
