// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation

/// The days a habit's history page lists, newest first, and what each of them shows.
///
/// The list runs from the last day back to the habit's first day: every day the habit was
/// scheduled on, by the goals in force that day, and every other day that has entries. The
/// last day is today for an active habit, and the day it was archived for an archived one.
///
/// Only the days are worked out here. What a day shows is worked out when `detail(of:)` asks for
/// it, so a page that builds its rows lazily reads only the days it shows.
struct HistoryDays: Sendable {
    /// One day of the list: its value against the daily goal in force that day, whether it is
    /// done, and its entries in the order they were written.
    struct Detail: Identifiable, Hashable, Sendable {
        let day: Day
        /// The day's value, kept within 0 and the daily goal, as Day counts it.
        let value: Int
        /// The daily goal in force that day.
        let dailyGoal: Int
        /// Whether the habit was scheduled on the day and its value reached the daily goal.
        let isDone: Bool
        /// The entries that count for the day, the one written first first.
        let entries: [Entry]

        var id: Day { day }
    }

    /// The days the page lists, the newest first.
    let days: [Day]

    private let history: HabitHistory
    private let entriesByDay: [Day: [Entry]]

    /// - Parameters:
    ///   - history: The habit's goals and entries.
    ///   - lastDay: The newest day the list shows: today for an active habit, the day it was
    ///     archived for an archived one.
    init(history: HabitHistory, through lastDay: Day) {
        self.history = history
        guard let firstDay = history.firstDay, firstDay <= lastDay else {
            days = []
            entriesByDay = [:]
            return
        }
        let listed = history.entries.filter { (firstDay...lastDay).contains($0.day) }
        // A stable sort, so entries written at the same moment keep the order they came in.
        let grouped = Dictionary(grouping: listed, by: \.day)
            .mapValues { entries in
                entries.enumerated()
                    .sorted { ($0.element.recordedAt, $0.offset) < ($1.element.recordedAt, $1.offset) }
                    .map(\.element)
            }
        entriesByDay = grouped
        days = stride(from: lastDay.ordinal, through: firstDay.ordinal, by: -1)
            .map(Day.init(ordinal:))
            .filter { history.isScheduled(on: $0) || grouped[$0] != nil }
    }

    /// What `day` shows on the page.
    func detail(of day: Day) -> Detail {
        Detail(day: day,
               value: history.value(on: day),
               dailyGoal: history.rule(on: day)?.goals.dailyGoal ?? 0,
               isDone: history.isDone(day),
               entries: entriesByDay[day] ?? [])
    }

    /// The newest day an archived habit's history lists: the day it was archived, or today when
    /// that day is later. For an active habit it is today.
    ///
    /// - Parameters:
    ///   - habit: The habit.
    ///   - today: The current day.
    ///   - settings: When a new day starts, which decides the day the archive moment counts for.
    ///   - timeZone: The time zone the archive moment is read in.
    static func lastDay(of habit: Habit, today: Day, settings: CalendarSettings,
                        in timeZone: TimeZone) -> Day {
        guard let archivedAt = habit.archivedAt else { return today }
        return min(settings.day(of: archivedAt, in: timeZone), today)
    }
}
