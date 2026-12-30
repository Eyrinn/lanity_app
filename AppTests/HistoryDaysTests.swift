// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import Testing

/// Thursday, December 24, 2026.
private let today = Day(year: 2026, month: 12, day: 24)
private let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]

private func rule(_ day: Day, dailyGoal: Int, weekdays: Set<Weekday> = Set(Weekday.allCases)) throws -> HabitRule {
    HabitRule(effectiveDay: day, goals: try HabitGoals(dailyGoal: dailyGoal, weekdays: weekdays))
}

private func entry(_ day: Day, _ delta: Int, at minutes: Int = 0, kind: Entry.Kind = .tap) -> Entry {
    Entry(id: UUID(), day: day, delta: delta,
          recordedAt: Date(timeIntervalSince1970: TimeInterval(day.ordinal * 86_400 + minutes * 60)),
          kind: kind)
}

@Test func aDayShowsTheGoalThatWasInForceOnIt() throws {
    // The goal was 1 until yesterday and is 2 from today.
    let yesterday = today.adding(days: -1)
    let history = HabitHistory(
        rules: [try rule(today.adding(days: -7), dailyGoal: 1), try rule(today, dailyGoal: 2)],
        entries: [entry(yesterday, 1)]
    )
    let days = HistoryDays(history: history, through: today)

    let before = days.detail(of: yesterday)
    #expect((before.value, before.dailyGoal, before.isDone) == (1, 1, true))
    let now = days.detail(of: today)
    #expect((now.value, now.dailyGoal, now.isDone) == (0, 2, false))
}

@Test func theDaysRunFromTheLastDayBackToTheFirstDay() throws {
    let history = HabitHistory(rules: [try rule(today.adding(days: -3), dailyGoal: 1)], entries: [])
    let days = HistoryDays(history: history, through: today)

    #expect(days.days == [today, today.adding(days: -1), today.adding(days: -2), today.adding(days: -3)])
}

@Test func aDayTheHabitWasNotScheduledOnIsListedOnlyWithEntries() throws {
    // A habit on weekdays only, from Monday, December 14. Saturday the 19th has an entry; Sunday
    // the 20th has none.
    let saturday = Day(year: 2026, month: 12, day: 19)
    let sunday = Day(year: 2026, month: 12, day: 20)
    let history = HabitHistory(
        rules: [try rule(Day(year: 2026, month: 12, day: 14), dailyGoal: 1, weekdays: workdays)],
        entries: [entry(saturday, 1)]
    )
    let days = HistoryDays(history: history, through: today)

    #expect(days.days.contains(saturday))
    #expect(!days.days.contains(sunday))
    #expect(days.days.count == 10)
    // Saturday was not scheduled, so its entry does not make it done.
    #expect(days.detail(of: saturday).value == 1)
    #expect(!days.detail(of: saturday).isDone)
}

@Test func aDayWithoutEntriesHasNothingRecorded() throws {
    let history = HabitHistory(rules: [try rule(today.adding(days: -1), dailyGoal: 2)],
                               entries: [entry(today, 1)])
    let days = HistoryDays(history: history, through: today)

    let empty = days.detail(of: today.adding(days: -1))
    #expect(empty.entries.isEmpty)
    #expect((empty.value, empty.dailyGoal) == (0, 2))
}

@Test func aDaysEntriesComeInTheOrderTheyWereWritten() throws {
    let tuesday = today.adding(days: -2)
    let late = entry(tuesday, 1, at: 22 * 60)
    let backfill = entry(tuesday, 1, at: 24 * 60 + 8 * 60, kind: .backfill)
    let early = entry(tuesday, 1, at: 8 * 60)
    let history = HabitHistory(rules: [try rule(today.adding(days: -7), dailyGoal: 3)],
                               entries: [late, backfill, early])
    let days = HistoryDays(history: history, through: today)

    #expect(days.detail(of: tuesday).entries == [early, late, backfill])
    #expect(days.detail(of: tuesday).value == 3)
}

@Test func anArchivedHabitsDaysEndOnTheDayItWasArchived() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let archivedAt = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 21)))
    let habit = Habit(id: UUID(), name: "Guitar practice", emoji: "🎸", unit: "minutes", position: 0,
                      createdAt: archivedAt, archivedAt: archivedAt, remindersEnabled: false)
    let settings = CalendarSettings(firstWeekday: .monday)
    let lastDay = HistoryDays.lastDay(of: habit, today: today, settings: settings, in: .gmt)
    #expect(lastDay == Day(year: 2026, month: 11, day: 30))

    let history = HabitHistory(rules: [try rule(Day(year: 2026, month: 11, day: 1), dailyGoal: 20)], entries: [])
    let days = HistoryDays(history: history, through: lastDay)
    #expect(days.days.first == Day(year: 2026, month: 11, day: 30))
    #expect(!days.days.contains(today))
}

@Test func anActiveHabitsDaysEndToday() {
    let habit = Habit(id: UUID(), name: "Teeth", emoji: "🦷", unit: "times", position: 0,
                      createdAt: .now, remindersEnabled: false)
    #expect(HistoryDays.lastDay(of: habit, today: today, settings: CalendarSettings(firstWeekday: .monday),
                                in: .gmt) == today)
}
