// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import Testing

private let midnight = CalendarSettings(firstWeekday: .monday)

private func at(_ hour: Int, _ minute: Int = 0) -> ReminderTime {
    ReminderTime(hour: hour, minute: minute)!
}

/// A habit created on `monday - 7` with one rule, so every day of the tests has goals.
private func habit(_ goals: HabitGoals, reminders: [ReminderTime], entries: [Entry] = [],
                   position: Int = 0, archived: Bool = false,
                   remindersEnabled: Bool = true) -> HabitSnapshot {
    let habit = Habit(id: UUID(), name: "Water", emoji: "💧", unit: "glasses", position: position,
                      createdAt: moment(2026, 12, 14, 8),
                      archivedAt: archived ? moment(2026, 12, 20, 8) : nil,
                      remindersEnabled: remindersEnabled)
    return HabitSnapshot(habit: habit,
                         history: HabitHistory(rules: [rule(monday.adding(days: -7), goals)],
                                               entries: entries),
                         reminders: reminders)
}

private func plan(_ habits: [HabitSnapshot], now: Date, settings: CalendarSettings = midnight,
                  limit: Int = ReminderPlan.systemLimit) -> [PlannedReminder] {
    ReminderPlan.reminders(for: habits, now: now, settings: settings, timeZone: testTimeZone,
                           limit: limit)
}

@Suite struct ReminderPlanTests {
    @Test func aReachedGoalDropsTodaysLaterRemindersButNotTomorrows() throws {
        let tuesday = monday.adding(days: 1)
        let water = habit(try HabitGoals(dailyGoal: 2), reminders: [at(8), at(21, 30)],
                          entries: [entry(monday, 2)])
        let reminders = plan([water], now: moment(2026, 12, 21, 10))
        #expect(!reminders.contains { $0.day == monday })
        #expect(reminders.prefix(2).map(\.moment) == [moment(2026, 12, 22, 8),
                                                      moment(2026, 12, 22, 21, 30)])
        #expect(reminders.prefix(2).allSatisfy { $0.day == tuesday })
    }

    @Test func aGoalNotYetReachedKeepsTodaysLaterReminders() throws {
        let water = habit(try HabitGoals(dailyGoal: 2), reminders: [at(8), at(21, 30)],
                          entries: [entry(monday, 1)])
        let first = plan([water], now: moment(2026, 12, 21, 10)).first
        #expect(first?.moment == moment(2026, 12, 21, 21, 30))
        #expect(first?.day == monday)
    }

    @Test func aWeekdayHabitGetsNoWeekendReminders() throws {
        let workout = habit(try HabitGoals(dailyGoal: 1, weekdays: weekdaysOnly), reminders: [at(9)])
        let reminders = plan([workout], now: moment(2026, 12, 21, 7))
        #expect(reminders.count == 10)
        #expect(reminders.allSatisfy { weekdaysOnly.contains($0.day.weekday) })
        let saturday = monday.adding(days: 5)
        #expect(!reminders.contains { $0.day == saturday || $0.day == saturday.adding(days: 1) })
    }

    @Test func theScheduleIsTheRuleInForceOnEachDay() throws {
        var water = habit(try HabitGoals(dailyGoal: 1), reminders: [at(9)])
        let thursday = monday.adding(days: 3)
        water = HabitSnapshot(habit: water.habit,
                              history: HabitHistory(rules: water.history.rules
                                                        + [rule(thursday, try HabitGoals(dailyGoal: 1, weekdays: [.monday]))],
                                                    entries: []),
                              reminders: water.reminders)
        let days = plan([water], now: moment(2026, 12, 21, 7)).map(\.day)
        #expect(days == [monday, monday.adding(days: 1), monday.adding(days: 2),
                         monday.adding(days: 7)])
    }

    @Test func archivedAndMutedHabitsGetNoReminders() throws {
        let goals = try HabitGoals(dailyGoal: 1)
        let archived = habit(goals, reminders: [at(9)], archived: true)
        let muted = habit(goals, reminders: [at(9)], remindersEnabled: false)
        #expect(plan([archived, muted], now: moment(2026, 12, 21, 7)).isEmpty)
    }

    @Test func onlyMomentsAfterNowArePlanned() throws {
        let water = habit(try HabitGoals(dailyGoal: 3), reminders: [at(8), at(12)])
        let reminders = plan([water], now: moment(2026, 12, 21, 12))
        #expect(reminders.first?.moment == moment(2026, 12, 22, 8))
    }

    @Test func theWindowIsFourteenDays() throws {
        let water = habit(try HabitGoals(dailyGoal: 1), reminders: [at(9)])
        let reminders = plan([water], now: moment(2026, 12, 21, 7))
        #expect(reminders.count == ReminderPlan.windowDays)
        #expect(reminders.last?.day == monday.adding(days: ReminderPlan.windowDays - 1))
    }

    @Test func sevenHabitsOfTenTimesKeepTheSixtyFourNearest() throws {
        let goals = try HabitGoals(dailyGoal: 1)
        let times = (0..<10).map { at(8 + $0) }
        let habits = (0..<7).map { habit(goals, reminders: times, position: $0) }
        let reminders = plan(habits, now: moment(2026, 12, 21, 7))
        #expect(reminders.count == 64)
        #expect(reminders.map(\.moment) == reminders.map(\.moment).sorted())
        // 70 reminders fall on Monday. The 64 nearest are all seven at 08:00 to 16:00 and
        // the first habit's at 17:00: at the same moment, the habits' order decides.
        #expect(reminders.allSatisfy { $0.day == monday })
        #expect(reminders.last?.moment == moment(2026, 12, 21, 17))
        #expect(reminders.last?.habitID == habits[0].id)
        #expect(plan(habits, now: moment(2026, 12, 21, 7), limit: 65).count == 65)
    }

    @Test func aTimeBeforeTheDayBoundaryBelongsToThePreviousDay() throws {
        let settings = CalendarSettings(dayBoundaryHour: 3, firstWeekday: .monday)
        // Scheduled on Monday only. Its 01:30 reminder for Monday falls on Tuesday's date.
        let late = habit(try HabitGoals(dailyGoal: 1, weekdays: [.monday]), reminders: [at(1, 30)])
        let reminders = plan([late], now: moment(2026, 12, 21, 23), settings: settings)
        #expect(reminders.first?.day == monday)
        #expect(reminders.first?.moment == moment(2026, 12, 22, 1, 30))
        #expect(reminders.count == 2)
        #expect(reminders.last?.moment == moment(2026, 12, 29, 1, 30))
    }

    @Test func todayStartsAtTheDayBoundary() throws {
        let settings = CalendarSettings(dayBoundaryHour: 3, firstWeekday: .monday)
        // At 02:00 on Tuesday's date it is still Monday, and Monday's goal is reached.
        let water = habit(try HabitGoals(dailyGoal: 1), reminders: [at(2, 30), at(9)],
                          entries: [entry(monday, 1)])
        let reminders = plan([water], now: moment(2026, 12, 22, 2), settings: settings)
        #expect(reminders.first?.moment == moment(2026, 12, 22, 9))
        #expect(reminders.first?.day == monday.adding(days: 1))
    }
}
