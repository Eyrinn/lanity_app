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

private func december(_ day: Int) -> Day { Day(year: 2026, month: 12, day: day) }

private func rule(_ day: Day, dailyGoal: Int, step: Int = 1,
                  weekdays: Set<Weekday> = Set(Weekday.allCases)) throws -> HabitRule {
    HabitRule(effectiveDay: day, goals: try HabitGoals(dailyGoal: dailyGoal, step: step, weekdays: weekdays))
}

private func entry(_ day: Day, _ delta: Int) -> Entry {
    Entry(id: UUID(), day: day, delta: delta, recordedAt: Date(timeIntervalSince1970: 0), kind: .tap)
}

// MARK: - The day

@Test func theSheetOpensOnTheLatestPastDayThatIsNotDone() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 2)],
                               entries: [entry(december(23), 2), entry(december(22), 2), entry(today, 1)])
    let form = try #require(PastDayForm(history: history, today: today))

    #expect(form.day == december(21))
    #expect(form.month == Month(year: 2026, month: 12))
    #expect(form.amount == 2)
    #expect(!form.isAlreadyDone)
}

@Test func theSheetSkipsADayTheHabitWasNotScheduledOn() throws {
    // Monday, December 21: the days before it are a weekend.
    let monday = december(21)
    let history = HabitHistory(rules: [try rule(december(14), dailyGoal: 1, weekdays: workdays)], entries: [])
    let form = try #require(PastDayForm(history: history, today: monday))

    #expect(form.day == december(18))
}

@Test func theSheetOpensOnTheLatestPastDayWhenEveryPastDayIsDone() throws {
    let history = HabitHistory(rules: [try rule(december(22), dailyGoal: 1)],
                               entries: [entry(december(22), 1), entry(december(23), 1)])
    let form = try #require(PastDayForm(history: history, today: today))

    #expect(form.day == december(23))
    #expect(form.isAlreadyDone)
}

@Test func aHabitWithNoPastScheduledDayHasNoDayToMark() throws {
    let created = HabitHistory(rules: [try rule(today, dailyGoal: 1)], entries: [])
    #expect(PastDayForm(history: created, today: today) == nil)
    #expect(!PastDayForm.hasDay(in: created, today: today))
    // The next day, the day it was created is a past day.
    #expect(PastDayForm.hasDay(in: created, today: today.adding(days: 1)))
    // From Saturday, December 19, on weekdays only: on Monday no day has passed that it was
    // scheduled on.
    let weekend = HabitHistory(rules: [try rule(december(19), dailyGoal: 1, weekdays: workdays)], entries: [])
    #expect(PastDayForm(history: weekend, today: december(21)) == nil)
    #expect(!PastDayForm.hasDay(in: weekend, today: december(21)))
    #expect(PastDayForm(history: HabitHistory(rules: [], entries: []), today: today) == nil)
}

@Test func thePickerOffersDaysFromTheFirstDayToYesterday() throws {
    let history = HabitHistory(rules: [try rule(december(9), dailyGoal: 1)], entries: [])
    let form = try #require(PastDayForm(history: history, today: today))

    #expect(!form.canChoose(december(8)))
    #expect(form.canChoose(december(9)))
    #expect(form.canChoose(december(23)))
    #expect(!form.canChoose(today))
    #expect(!form.canChoose(december(25)))
}

@Test func thePickerOffersNoSaturdayOrSundayToAWeekdayHabit() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 1, weekdays: workdays)], entries: [])
    let form = try #require(PastDayForm(history: history, today: today))

    let offered = Month(year: 2026, month: 12).days.filter(form.canChoose)
    #expect(!offered.contains { $0.weekday == .saturday || $0.weekday == .sunday })
    #expect(offered.count == 17)
}

@Test func thePickerFollowsTheWeekdaysInForceOnEachDay() throws {
    // Weekdays only until Sunday, December 13, and every day from Monday, December 14.
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 1, weekdays: workdays),
                                       try rule(december(14), dailyGoal: 1)], entries: [])
    let form = try #require(PastDayForm(history: history, today: today))

    #expect(!form.canChoose(december(12)))
    #expect(form.canChoose(december(19)))
}

@Test func aDayThatCannotBeChosenChangesNothing() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 1, weekdays: workdays)], entries: [])
    var form = try #require(PastDayForm(history: history, today: today))
    let before = form

    form.choose(today)
    form.choose(december(19))
    #expect(form == before)
}

// MARK: - The amount

@Test func theAmountRunsFromOneStepToWhatRemains() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 2000, step: 250)],
                               entries: [entry(december(23), 500)])
    var form = try #require(PastDayForm(history: history, today: today))

    #expect(form.amountRange == 250...1500)
    #expect(form.step == 250)
    #expect(form.amount == 1500)
    form.setAmount(0)
    #expect(form.amount == 250)
    form.setAmount(9999)
    #expect(form.amount == 1500)
}

@Test func lessThanAStepLeftIsTheOnlyAmount() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 30, step: 20)],
                               entries: [entry(december(23), 20)])
    let form = try #require(PastDayForm(history: history, today: today))

    #expect(form.amountRange == 10...10)
    #expect(form.amount == 10)
}

@Test func choosingADayTakesTheGoalAndTheStepInForceOnIt() throws {
    // A goal of 1 until December 20, and of 4 by steps of 2 from December 21.
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 1),
                                       try rule(december(21), dailyGoal: 4, step: 2)], entries: [])
    var form = try #require(PastDayForm(history: history, today: today))
    #expect((form.dailyGoal, form.amount, form.step) == (4, 4, 2))

    form.choose(december(20))
    #expect((form.dailyGoal, form.amount, form.step) == (1, 1, 1))
}

@Test func aDayAlreadyDoneTakesNoAmount() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 2)], entries: [entry(december(22), 2)])
    var form = try #require(PastDayForm(history: history, today: today))
    #expect(!form.isAlreadyDone)

    form.choose(december(22))
    #expect(form.isAlreadyDone)
    // The stepper shows what the day has, and neither button can change it.
    #expect(form.amount == 2)
    #expect(form.amountRange == 2...2)
}

// MARK: - The calendar

@Test func theMonthsRunFromTheFirstDaysToYesterdays() throws {
    let history = HabitHistory(rules: [try rule(Day(year: 2026, month: 11, day: 24), dailyGoal: 1)], entries: [])
    var form = try #require(PastDayForm(history: history, today: today))
    #expect(!form.canShowNextMonth)
    #expect(form.canShowPreviousMonth)

    form.showPreviousMonth()
    #expect(form.month == Month(year: 2026, month: 11))
    #expect(!form.canShowPreviousMonth)
    form.showPreviousMonth()
    #expect(form.month == Month(year: 2026, month: 11))
    // Another month on the calendar does not change the chosen day.
    #expect(form.day == december(23))

    form.showNextMonth()
    form.showNextMonth()
    #expect(form.month == Month(year: 2026, month: 12))
}

@Test func onTheFirstOfAMonthTheLastMonthShownIsTheOneBefore() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 1)], entries: [])
    let form = try #require(PastDayForm(history: history, today: Day(year: 2027, month: 1, day: 1)))

    #expect(form.month == Month(year: 2026, month: 12))
    #expect(!form.canShowNextMonth)
}

@Test func theCalendarLaysTheMonthOutFromTheFirstWeekday() throws {
    let history = HabitHistory(rules: [try rule(december(1), dailyGoal: 1)], entries: [])
    let form = try #require(PastDayForm(history: history, today: today))

    // December 1, 2026, is a Tuesday.
    let fromMonday = form.weeks(startingOn: .monday)
    #expect(fromMonday.count == 5)
    #expect(fromMonday.allSatisfy { $0.count == 7 })
    #expect(fromMonday[0][0] == nil)
    #expect(fromMonday[0][1] == december(1))
    #expect(fromMonday[4][3] == december(31))
    #expect(fromMonday[4][4...].allSatisfy { $0 == nil })

    let fromSunday = form.weeks(startingOn: .sunday)
    #expect(fromSunday[0][1] == nil)
    #expect(fromSunday[0][2] == december(1))
}

@Test func theCalendarTellsWhenAPastDayOfTheMonthIsClosed() throws {
    let daily = HabitHistory(rules: [try rule(december(1), dailyGoal: 1)], entries: [])
    #expect(try #require(PastDayForm(history: daily, today: today)).hasClosedPastDay == false)
    let later = HabitHistory(rules: [try rule(december(9), dailyGoal: 1)], entries: [])
    #expect(try #require(PastDayForm(history: later, today: today)).hasClosedPastDay)
    let weekdays = HabitHistory(rules: [try rule(december(1), dailyGoal: 1, weekdays: workdays)], entries: [])
    #expect(try #require(PastDayForm(history: weekdays, today: today)).hasClosedPastDay)
}
