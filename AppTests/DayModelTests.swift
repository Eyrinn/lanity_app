// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import LocalStore
import Testing

/// Thursday 2026-12-24 and the Saturday after it.
private let thursday = Day(year: 2026, month: 12, day: 24)
private let saturday = thursday.adding(days: 2)
private let moment = Date(timeIntervalSince1970: 1_798_018_860)
private let settings = CalendarSettings(firstWeekday: .monday)
private let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]

private func draft(_ name: String, unit: String = "times", goal: Int, step: Int = 1,
                   weekdays: Set<Weekday> = Set(Weekday.allCases)) throws -> HabitDraft {
    try HabitDraft(name: name, emoji: "🙂", unit: unit,
                   goals: HabitGoals(dailyGoal: goal, step: step, weekdays: weekdays))
}

/// A model that shows what `store` holds now.
@MainActor
private func model(of store: any HabitStoring) async throws -> DayModel {
    let model = DayModel(store: store)
    model.show(try await store.habits())
    return model
}

// MARK: - What the page shows

@MainActor
@Test func onlyActiveHabitsScheduledTodayAreShown() async throws {
    let store = try LocalDatabase.inMemory()
    _ = try await store.createHabit(draft("Teeth", goal: 2), on: thursday, at: moment)
    _ = try await store.createHabit(draft("Wake up", goal: 1, weekdays: workdays), on: thursday,
                                    at: moment)
    let archived = try await store.createHabit(draft("Guitar", goal: 1), on: thursday, at: moment)
    try await store.archiveHabit(archived, at: moment)
    let model = try await model(of: store)

    let weekday = model.content(on: thursday, settings: settings)
    #expect(weekday.pending.map(\.name) == ["Teeth", "Wake up"])
    #expect(weekday.scheduledCount == 2)

    let weekend = model.content(on: saturday, settings: settings)
    #expect(weekend.pending.map(\.name) == ["Teeth"])
    #expect(weekend.scheduledCount == 1)
}

@MainActor
@Test func withActiveHabitsButNoneScheduledTheDayIsFree() async throws {
    let store = try LocalDatabase.inMemory()
    _ = try await store.createHabit(draft("Wake up", goal: 1, weekdays: workdays), on: thursday,
                                    at: moment)
    let content = try await model(of: store).content(on: saturday, settings: settings)
    #expect(content.hasActiveHabits)
    #expect(content.scheduledCount == 0)
    #expect(!content.isAllDone)

    let empty = DayModel(store: nil).content(on: saturday, settings: settings)
    #expect(!empty.hasActiveHabits)
}

@MainActor
@Test func doneHabitsFollowThePendingOnesInTheHabitsOrder() async throws {
    let store = try LocalDatabase.inMemory()
    var ids: [Habit.ID] = []
    for name in ["Teeth", "Water", "Reading", "Vitamins"] {
        ids.append(try await store.createHabit(draft(name, goal: 1), on: thursday, at: moment))
    }
    try await store.recordStep(for: ids[3], on: thursday, at: moment)
    try await store.recordStep(for: ids[0], on: thursday, at: moment)
    let content = try await model(of: store).content(on: thursday, settings: settings)

    #expect(content.pending.map(\.name) == ["Water", "Reading"])
    #expect(content.done.map(\.name) == ["Teeth", "Vitamins"])
    #expect(content.done.allSatisfy { $0.isDone })
    #expect(content.doneFraction == 0.5)
}

@MainActor
@Test func theWeekCountsTodayOnceItsGoalIsReached() async throws {
    let store = try LocalDatabase.inMemory()
    let id = try await store.createHabit(draft("Teeth", goal: 2), on: thursday.adding(days: -3),
                                         at: moment)
    try await store.correctDay(thursday.adding(days: -1), for: id, to: 2, at: moment)
    try await store.recordStep(for: id, on: thursday, at: moment)
    let model = try await model(of: store)
    #expect(model.content(on: thursday, settings: settings).pending.first?.week.done == 1)

    _ = await model.addStep(to: id, on: thursday, at: moment)
    model.show(try await store.habits())
    #expect(model.content(on: thursday, settings: settings).done.first?.week.done == 2)
}

// MARK: - Steps

@MainActor
@Test func theLastStepAddsOnlyWhatRemainsToTheGoal() async throws {
    let store = try LocalDatabase.inMemory()
    let id = try await store.createHabit(draft("Water", unit: "ml", goal: 2000, step: 250),
                                         on: thursday, at: moment)
    try await store.correctDay(thursday, for: id, to: 1900, at: moment)
    let model = try await model(of: store)

    #expect(await model.addStep(to: id, on: thursday, at: moment) == .reachedGoal)
    model.show(try await store.habits())
    let water = try #require(model.content(on: thursday, settings: settings).done.first)
    #expect(water.value == 2000)

    // A step at the goal is refused and writes nothing.
    #expect(await model.addStep(to: id, on: thursday, at: moment) == .refused)
    #expect(try await store.habits().first?.history.value(on: thursday) == 2000)
}

@MainActor
@Test func reachingTheGoalMovesTheHabitToDone() async throws {
    let store = try LocalDatabase.inMemory()
    let teeth = try await store.createHabit(draft("Teeth", goal: 2), on: thursday, at: moment)
    _ = try await store.createHabit(draft("Water", goal: 1), on: thursday, at: moment)
    let model = try await model(of: store)

    #expect(await model.addStep(to: teeth, on: thursday, at: moment) == .added)
    model.show(try await store.habits())
    #expect(model.content(on: thursday, settings: settings).done.isEmpty)

    #expect(await model.addStep(to: teeth, on: thursday, at: moment) == .reachedGoal)
    model.show(try await store.habits())
    let content = model.content(on: thursday, settings: settings)
    #expect(content.done.map(\.name) == ["Teeth"])
    #expect(content.pending.map(\.name) == ["Water"])
    #expect(!content.isAllDone)
}

/// Two taps handled before the store reports the first step: the model still shows the value
/// from before both, and the second tap still says that it reached the goal.
@MainActor
@Test func aTapBeforeTheStoreReportsTheLastStepStillSaysItReachedTheGoal() async throws {
    let store = try LocalDatabase.inMemory()
    let teeth = try await store.createHabit(draft("Teeth", goal: 2), on: thursday, at: moment)
    let model = try await model(of: store)

    #expect(await model.addStep(to: teeth, on: thursday, at: moment) == .added)
    #expect(await model.addStep(to: teeth, on: thursday, at: moment) == .reachedGoal)
    #expect(try await store.habits().first?.history.value(on: thursday) == 2)
    #expect(await model.addStep(to: teeth, on: thursday, at: moment) == .refused)
}

/// Two taps delivered back to back, while the first step is still being written: the steps
/// are recorded one after the other, and only the second says that it reached the goal.
@MainActor
@Test func backToBackTapsReachTheGoalOnce() async throws {
    let store = try LocalDatabase.inMemory()
    let teeth = try await store.createHabit(draft("Teeth", goal: 2), on: thursday, at: moment)
    let model = try await model(of: store)

    async let first = model.addStep(to: teeth, on: thursday, at: moment)
    async let second = model.addStep(to: teeth, on: thursday, at: moment)
    let results = await [first, second]
    #expect(results.filter { $0 == .added }.count == 1)
    #expect(results.filter { $0 == .reachedGoal }.count == 1)
    #expect(try await store.habits().first?.history.value(on: thursday) == 2)
}

@MainActor
@Test func theLastHabitOfTheDayMakesItAllDone() async throws {
    let store = try LocalDatabase.inMemory()
    let id = try await store.createHabit(draft("Teeth", goal: 1), on: thursday, at: moment)
    let model = try await model(of: store)
    _ = await model.addStep(to: id, on: thursday, at: moment)
    model.show(try await store.habits())
    #expect(model.content(on: thursday, settings: settings).isAllDone)
}

@MainActor
@Test func withNoStoreAStepIsRefused() async {
    #expect(await DayModel(store: nil).addStep(to: UUID(), on: thursday, at: moment) == .refused)
}

// MARK: - A new day

@MainActor
@Test func aNewDayStartsEveryHabitAtZero() async throws {
    let store = try LocalDatabase.inMemory()
    let id = try await store.createHabit(draft("Teeth", goal: 2), on: thursday, at: moment)
    try await store.correctDay(thursday, for: id, to: 2, at: moment)
    let model = try await model(of: store)
    #expect(model.content(on: thursday, settings: settings).done.count == 1)

    let friday = model.content(on: thursday.adding(days: 1), settings: settings)
    #expect(friday.done.isEmpty)
    #expect(friday.pending.map(\.value) == [0])
}

@Test func theNextDayStartsAtTheDayBoundary() throws {
    let zone = try #require(TimeZone(identifier: "Europe/Kyiv"))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: day,
                                                        hour: hour, minute: minute)))
    }

    let midnight = CalendarSettings(dayBoundaryHour: 0, firstWeekday: .monday)
    #expect(DayBoundary.nextDayStart(after: try at(24, 23, 59), settings: midnight, in: zone)
            == (try at(25, 0)))

    let four = CalendarSettings(dayBoundaryHour: 4, firstWeekday: .monday)
    // At 01:00 it is still the 24th, so the next day starts at 04:00 on the 25th.
    #expect(DayBoundary.nextDayStart(after: try at(25, 1), settings: four, in: zone) == (try at(25, 4)))
    #expect(DayBoundary.nextDayStart(after: try at(25, 4), settings: four, in: zone) == (try at(26, 4)))
}

// MARK: - Texts

private let english = DayText(locale: Locale(identifier: "en_US"), bundle: .main)

private func ukrainian() throws -> DayText {
    let path = try #require(Bundle.main.path(forResource: "uk", ofType: "lproj"))
    return DayText(locale: Locale(identifier: "uk_UA"), bundle: try #require(Bundle(path: path)))
}

@Test func theTitleIsTheWeekdayMonthAndDayWithACapitalLetter() throws {
    #expect(english.title(of: thursday) == "Thursday, December 24")
    // The Ukrainian date format writes the weekday in lower case; the title starts with a
    // capital letter.
    let locale = Locale(identifier: "uk_UA")
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 12)))
    let system = noon.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .current)
        .weekday(.wide).month(.wide).day())
    #expect(system.first?.isLowercase == true)
    #expect(try ukrainian().title(of: thursday) == system.prefix(1).uppercased(with: locale) + system.dropFirst())
}

@Test func theSummaryAndTheWeekReadInEachLanguage() throws {
    #expect(english.summary(done: 3, of: 6) == "Done today: 3 of 6")
    #expect(english.week(HabitProgress(done: 2, target: 5)) == "Week 2 of 5")
    let ukrainian = try ukrainian()
    let summary = ukrainian.summary(done: 3, of: 6)
    let week = ukrainian.week(HabitProgress(done: 2, target: 5))
    #expect(summary != english.summary(done: 3, of: 6))
    #expect(week != english.week(HabitProgress(done: 2, target: 5)))
    #expect(summary.hasSuffix(" 6") && summary.contains(" 3 "))
    #expect(week.hasSuffix(" 5") && week.contains(" 2 "))
}

@Test func theAmountUsesTheLocaleGrouping() {
    #expect(english.amount(1250, of: 2000) == "1,250 / 2,000")
    #expect(english.amount(1, of: 2) == "1 / 2")
}

@Test func theUnitFollowsTheDailyGoal() throws {
    #expect(english.unit("times", goal: 1) == "time")
    #expect(english.unit("times", goal: 2) == "times")
    #expect(english.unit("ml", goal: 2000) == "ml")
    #expect(english.unit("minutes", goal: 30) == "min")
    #expect(english.unit("steps", goal: 8000) == "steps")
    #expect(english.unit("laps", goal: 3) == "laps")
    // In Ukrainian the unit takes the form for one, a few or many, as the Habits page writes
    // it after the number.
    let ukrainian = try ukrainian()
    let summary = HabitSummary(locale: ukrainian.locale, bundle: ukrainian.bundle)
    for goal in [1, 2, 5] {
        #expect(ukrainian.unit("times", goal: goal) == String(summary.amount(goal, unit: "times").dropFirst(2)))
    }
    #expect(Set([1, 2, 5].map { ukrainian.unit("times", goal: $0) }).count == 3)
    #expect(summary.amount(8000, unit: "steps").hasSuffix(" " + ukrainian.unit("steps", goal: 8000)))
    #expect(!ukrainian.unit("steps", goal: 8000).contains { $0.isNumber || $0.isWhitespace })
    #expect(ukrainian.unit("minutes", goal: 30) != "min")
    #expect(ukrainian.unit("minutes", goal: 30) != summary.unitName("minutes"))
}

/// A locale can group thousands with a mark that is not a comma, a period or a space, such as
/// the apostrophe of English in Switzerland ("8’000 steps"). No part of the number stays in
/// the unit.
@Test func theUnitKeepsNoPartOfTheNumberInAnyGrouping() {
    let swiss = DayText(locale: Locale(identifier: "en_CH"), bundle: .main)
    let summary = HabitSummary(locale: swiss.locale, bundle: swiss.bundle)
    #expect(summary.amount(8000, unit: "steps") != "8000 steps")
    #expect(swiss.unit("steps", goal: 8000) == "steps")
    #expect(swiss.unit("pages", goal: 1000) == "pages")
}

// MARK: - The demo states

@MainActor
@Test func theDemoVariantsShowTheirStatesOfDay() async throws {
    let allDone = try LocalDatabase.inMemory()
    try await DemoHabits.add(to: allDone, today: thursday, at: moment, variant: .allDone)
    let done = try await model(of: allDone).content(on: thursday, settings: settings)
    #expect(done.isAllDone)
    #expect(done.scheduledCount == 6)

    let freeDay = try LocalDatabase.inMemory()
    try await DemoHabits.add(to: freeDay, today: saturday, at: moment, variant: .freeDay)
    let free = try await model(of: freeDay).content(on: saturday, settings: settings)
    #expect(free.hasActiveHabits)
    #expect(free.scheduledCount == 0)

    let longText = try LocalDatabase.inMemory()
    try await DemoHabits.add(to: longText, today: thursday, at: moment, variant: .longText)
    let long = try await model(of: longText).content(on: thursday, settings: settings)
    #expect(long.pending.first?.name.count == 40)
    #expect(long.pending.first { $0.unit == "ml" }?.value == 1250)
}
