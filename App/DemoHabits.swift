// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

#if DEBUG
import Core
import Foundation

/// Invented habits for `-seed demo` in a Debug build: the active and archived habits of
/// `samples`, each active one with a history of `historyDays` days and the reminders its sample
/// gives. None of it is anybody's real data.
///
/// The names are in the app's language, so the demo shows the page as a person who speaks it
/// would see it.
enum DemoHabits {
    private struct Sample {
        let name: String
        let emoji: String
        let unit: String
        let dailyGoal: Int
        var step = 1
        var weekdays = Set(Weekday.allCases)
        var weeklyQuota: Int?
        /// The value of each past scheduled day, from the oldest; the pattern repeats.
        var pastValues: [Int] = []
        /// The number of taps already recorded today.
        var tapsToday = 0
        /// The hours of its reminders.
        var reminderHours: [Int] = []
        /// The number of days before today the habit was archived, or nil for an active habit.
        /// It is less than `archivedHistoryDays`, so the habit is archived after it was created.
        var archivedDaysAgo: Int?
    }

    private static let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]

    private static var samples: [Sample] {
        [
            Sample(name: String(localized: "Teeth 2×", comment: "A demo habit's name."),
                   emoji: "🦷", unit: "times", dailyGoal: 2, weeklyQuota: 6,
                   pastValues: [2, 2, 1, 2, 2, 0, 2], tapsToday: 1,
                   reminderHours: [8, 21]),
            Sample(name: String(localized: "Water", comment: "A demo habit's name."),
                   emoji: "💧", unit: "ml", dailyGoal: 2000, step: 250, weeklyQuota: 5,
                   pastValues: [2000, 1500, 2000, 1750, 2000, 1000, 2000], tapsToday: 3,
                   reminderHours: [9, 11, 13, 15, 17, 19]),
            Sample(name: String(localized: "Wake up on time", comment: "A demo habit's name."),
                   emoji: "⏰", unit: "times", dailyGoal: 1, weekdays: workdays,
                   pastValues: [1, 1, 0, 1, 1], tapsToday: 1,
                   reminderHours: [7]),
            Sample(name: String(localized: "Reading", comment: "A demo habit's name."),
                   emoji: "📖", unit: "minutes", dailyGoal: 30, step: 10, weeklyQuota: 4,
                   pastValues: [30, 20, 30, 0, 30], tapsToday: 1,
                   reminderHours: [21]),
            Sample(name: String(localized: "Stretching", comment: "A demo habit's name."),
                   emoji: "🧘", unit: "minutes", dailyGoal: 10, step: 5, weeklyQuota: 5,
                   pastValues: [10, 10, 5, 10, 0],
                   reminderHours: [8]),
            Sample(name: String(localized: "Vitamins", comment: "A demo habit's name."),
                   emoji: "💊", unit: "times", dailyGoal: 1, pastValues: [1], tapsToday: 1,
                   reminderHours: [21]),
            Sample(name: String(localized: "Run", comment: "A demo habit's name."),
                   emoji: "🏃", unit: "times", dailyGoal: 1, weekdays: [.tuesday, .saturday],
                   pastValues: [1, 0, 1],
                   reminderHours: [12, 18]),
            Sample(name: String(localized: "Guitar practice", comment: "A demo habit's name."),
                   emoji: "🎸", unit: "minutes", dailyGoal: 20, step: 5, archivedDaysAgo: 23),
            Sample(name: String(localized: "No sweets", comment: "A demo habit's name."),
                   emoji: "🍬", unit: "times", dailyGoal: 1, archivedDaysAgo: 72),
        ]
    }

    /// The number of past days each active habit has a history for.
    static let historyDays = 14

    /// The number of days before today an archived habit was created.
    private static let archivedHistoryDays = 120

    private static let secondsPerDay: TimeInterval = 86_400

    /// Adds the habits to `store` in the order Habits lists them. An active habit is created
    /// at `moment`, its goals take effect `historyDays` days before `today`, and it gets a
    /// value on each past scheduled day and today's taps. An archived habit is created
    /// `archivedHistoryDays` days before `moment`, is archived the number of days before
    /// `moment` its sample gives, and has no values.
    static func add(to store: any HabitStoring, today: Day, at moment: Date) async throws {
        for sample in samples {
            let goals = try HabitGoals(dailyGoal: sample.dailyGoal, step: sample.step,
                                       weekdays: sample.weekdays, weeklyQuota: sample.weeklyQuota)
            let draft = try HabitDraft(name: sample.name, emoji: sample.emoji, unit: sample.unit,
                                       goals: goals, remindersEnabled: !sample.reminderHours.isEmpty,
                                       reminders: sample.reminderHours.compactMap {
                                           ReminderTime(hour: $0, minute: 0)
                                       })
            if let daysAgo = sample.archivedDaysAgo {
                let created = moment.addingTimeInterval(-secondsPerDay * Double(archivedHistoryDays))
                let id = try await store.createHabit(draft, on: today.adding(days: -archivedHistoryDays),
                                                     at: created)
                let archived = moment.addingTimeInterval(-secondsPerDay * Double(daysAgo))
                try await store.archiveHabit(id, at: archived)
                continue
            }
            let firstDay = today.adding(days: -historyDays)
            let id = try await store.createHabit(draft, on: firstDay, at: moment)
            var scheduledDay = 0
            for offset in 0..<historyDays {
                let day = firstDay.adding(days: offset)
                guard goals.isScheduled(on: day), !sample.pastValues.isEmpty else { continue }
                let value = sample.pastValues[scheduledDay % sample.pastValues.count]
                scheduledDay += 1
                try await store.correctDay(day, for: id, to: value, at: moment)
            }
            for _ in 0..<sample.tapsToday {
                try await store.recordStep(for: id, on: today, at: moment)
            }
        }
    }
}
#endif
