// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import LocalStore
import Testing

private let today = Day(year: 2026, month: 12, day: 23)
private let moment = Date(timeIntervalSince1970: 1_798_018_860)

/// Adds an every-day habit for each name, in order, and returns their ids.
private func addHabits(_ names: [String], to store: any HabitStoring) async throws -> [Habit.ID] {
    var ids: [Habit.ID] = []
    for name in names {
        let draft = try HabitDraft(name: name, emoji: "🙂", unit: "times", goals: HabitGoals(dailyGoal: 1))
        ids.append(try await store.createHabit(draft, on: today, at: moment))
    }
    return ids
}

private func activeNames(in store: any HabitStoring) async throws -> [String] {
    try await store.habits().filter { !$0.habit.isArchived }.map(\.habit.name)
}

@MainActor
@Test func aHabitDraggedToTheTopStaysThereAfterARestart() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appending(path: "Lanity.sqlite")

    do {
        let store = try LocalDatabase(url: url)
        _ = try await addHabits(["Teeth", "Water", "Run"], to: store)
        let model = HabitsModel(store: store)
        model.show(try await store.habits())
        await model.move(fromOffsets: IndexSet(integer: 2), toOffset: 0)?.value
        #expect(model.active.map(\.habit.name) == ["Run", "Teeth", "Water"])
    }

    let reopened = try LocalDatabase(url: url)
    #expect(try await activeNames(in: reopened) == ["Run", "Teeth", "Water"])
}

@MainActor
@Test func aHabitMovesOnePlaceUpOrDownAndStopsAtTheEnds() async throws {
    let store = try LocalDatabase.inMemory()
    let ids = try await addHabits(["Teeth", "Water", "Run"], to: store)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())

    await model.move(ids[2], by: -1)?.value
    #expect(try await activeNames(in: store) == ["Teeth", "Run", "Water"])
    await model.move(ids[0], by: 1)?.value
    #expect(try await activeNames(in: store) == ["Run", "Teeth", "Water"])
    // The first habit cannot move up, and the last cannot move down.
    await model.move(ids[2], by: -1)?.value
    await model.move(ids[1], by: 1)?.value
    #expect(model.active.map(\.habit.name) == ["Run", "Teeth", "Water"])
    #expect(try await activeNames(in: store) == ["Run", "Teeth", "Water"])
}

@MainActor
@Test func restoreMovesAHabitFromArchivedToTheEndOfActive() async throws {
    let store = try LocalDatabase.inMemory()
    let ids = try await addHabits(["Teeth", "Water", "Run"], to: store)
    try await store.archiveHabit(ids[0], at: moment)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())
    #expect(model.active.map(\.habit.name) == ["Water", "Run"])
    #expect(model.archived.map(\.habit.name) == ["Teeth"])

    await model.restore(ids[0])?.value

    #expect(model.active.map(\.habit.name) == ["Water", "Run", "Teeth"])
    #expect(model.archived.isEmpty)
    #expect(try await activeNames(in: store) == ["Water", "Run", "Teeth"])
}

@MainActor
@Test func theHabitArchivedLastIsListedFirst() async throws {
    let store = try LocalDatabase.inMemory()
    let ids = try await addHabits(["Guitar", "Sweets", "Run"], to: store)
    try await store.archiveHabit(ids[1], at: moment.addingTimeInterval(-86_400 * 72))
    try await store.archiveHabit(ids[0], at: moment.addingTimeInterval(-86_400 * 23))
    let model = HabitsModel(store: store)
    model.show(try await store.habits())
    #expect(model.archived.map(\.habit.name) == ["Guitar", "Sweets"])
    #expect(model.active.map(\.habit.name) == ["Run"])
}

@MainActor
@Test func theModelFollowsTheStore() async throws {
    let store = try LocalDatabase.inMemory()
    _ = try await addHabits(["Teeth"], to: store)
    let model = HabitsModel(store: store)
    #expect(!model.isLoaded)
    let following = Task { await model.follow() }
    defer { following.cancel() }
    for _ in 0..<100 where !model.isLoaded {
        try await Task.sleep(for: .milliseconds(10))
    }
    #expect(model.isLoaded)
    #expect(model.active.map(\.habit.name) == ["Teeth"])
}

@MainActor
@Test func withNoStoreThePageListsNoHabits() async {
    let model = HabitsModel(store: nil)
    await model.follow()
    #expect(model.isLoaded)
    #expect(model.active.isEmpty && model.archived.isEmpty)
}

// MARK: - The habit editor

@MainActor
@Test func aHabitSavedWithTheDefaultsIsTheLastActiveHabit() async throws {
    let store = try LocalDatabase.inMemory()
    _ = try await addHabits(["Teeth", "Water"], to: store)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())
    var form = HabitForm(month: today.calendarMonth)
    form.name = "Vitamins"

    await model.create(try form.draft(), on: today, at: moment)?.value

    let habits = try await store.habits().filter { !$0.habit.isArchived }
    #expect(habits.map(\.habit.name) == ["Teeth", "Water", "Vitamins"])
    let vitamins = try #require(habits.last)
    #expect(vitamins.habit.emoji == "🙂")
    #expect(vitamins.habit.unit == "times")
    #expect(vitamins.history.rules.map(\.effectiveDay) == [today])
    #expect(vitamins.history.rules.first?.goals == (try HabitGoals(dailyGoal: 1)))
}

@MainActor
@Test func savingAnEditedHabitWritesItsGoalsFromTodayAndKeepsPastDays() async throws {
    let store = try LocalDatabase.inMemory()
    let created = today.adding(days: -10)
    let draft = try HabitDraft(name: "Teeth", emoji: "🦷", unit: "times", goals: HabitGoals(dailyGoal: 2))
    let id = try await store.createHabit(draft, on: created, at: moment)
    try await store.correctDay(today.adding(days: -1), for: id, to: 2, at: moment)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())
    let snapshot = try #require(model.active.first)

    var form = HabitForm(editing: snapshot, today: today)
    form.name = "Teeth 3×"
    form.setDailyGoal(3)
    form.toggle(.sunday)
    await model.update(id, to: try form.draft(keeping: snapshot), on: today)?.value

    let saved = try #require(try await store.habits().first)
    #expect(saved.habit.name == "Teeth 3×")
    #expect(saved.history.rules.map(\.effectiveDay) == [created, today])
    #expect(saved.history.rule(on: today.adding(days: -1))?.goals.dailyGoal == 2)
    #expect(saved.history.rule(on: today)?.goals.dailyGoal == 3)
    #expect(saved.history.rule(on: today)?.goals.weekdays.contains(.sunday) == false)
    // Yesterday was done against its own goal of 2, and stays done.
    #expect(saved.history.isDone(today.adding(days: -1)))
}

/// 00:30 UTC on the day after `today`: past midnight, on the next day.
private let pastMidnight: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 0, minute: 30))!
}()

@MainActor
@Test func anEditorOpenedBeforeMidnightAndSavedAfterItWritesTheGoalFromTheDayOfTheSave() async throws {
    let store = try LocalDatabase.inMemory()
    let created = today.adding(days: -10)
    let draft = try HabitDraft(name: "Teeth", emoji: "🦷", unit: "times", goals: HabitGoals(dailyGoal: 2))
    let id = try await store.createHabit(draft, on: created, at: moment)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())
    let snapshot = try #require(model.active.first)

    // The editor opens on `today`, and Save is tapped after midnight.
    var form = HabitForm(editing: snapshot, today: today)
    form.setDailyGoal(3)
    let settings = CalendarSettings(dayBoundaryHour: 0, firstWeekday: .monday)
    let saved = await model.saveFromEditor(try form.draft(keeping: snapshot), for: .edit(snapshot),
                                           at: pastMidnight, settings: settings, in: .gmt)
    #expect(saved)

    let stored = try #require(try await store.habits().first { $0.id == id })
    let nextDay = today.adding(days: 1)
    #expect(stored.history.rules.map(\.effectiveDay) == [created, nextDay])
    #expect(stored.history.rule(on: today)?.goals.dailyGoal == 2)
    #expect(stored.history.rule(on: nextDay)?.goals.dailyGoal == 3)
}

@MainActor
@Test func aNewHabitSavedAfterMidnightStartsOnTheDayOfTheSave() async throws {
    let store = try LocalDatabase.inMemory()
    let model = HabitsModel(store: store)
    model.show(try await store.habits())

    var form = HabitForm(month: today.calendarMonth)
    form.name = "Water"
    let settings = CalendarSettings(dayBoundaryHour: 0, firstWeekday: .monday)
    let isSaved = await model.saveFromEditor(try form.draft(keeping: nil), for: .new,
                                             at: pastMidnight, settings: settings, in: .gmt)
    #expect(isSaved)

    let saved = try #require(try await store.habits().first)
    #expect(saved.history.rules.map(\.effectiveDay) == [today.adding(days: 1)])
}

@MainActor
@Test func aSaveWithNoStoreReportsThatTheHabitWasNotSaved() async throws {
    let model = HabitsModel(store: nil)
    var form = HabitForm(month: today.calendarMonth)
    form.name = "Water"
    let settings = CalendarSettings(dayBoundaryHour: 0, firstWeekday: .monday)

    let saved = await model.saveFromEditor(try form.draft(keeping: nil), for: .new,
                                           at: moment, settings: settings, in: .gmt)

    #expect(!saved)
}

@MainActor
@Test func aSaveTheStoreRefusesReportsThatTheHabitWasNotSaved() async throws {
    let store = try LocalDatabase.inMemory()
    let ids = try await addHabits(["Teeth"], to: store)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())
    let snapshot = try #require(model.active.first)
    // The habit is gone from the store while its editor is open, so the store refuses the save.
    try await store.deleteHabit(ids[0])
    var form = HabitForm(editing: snapshot, today: today)
    form.setDailyGoal(3)
    let settings = CalendarSettings(dayBoundaryHour: 0, firstWeekday: .monday)

    let saved = await model.saveFromEditor(try form.draft(keeping: snapshot), for: .edit(snapshot),
                                           at: moment, settings: settings, in: .gmt)

    #expect(!saved)
    #expect(model.active.isEmpty)
}

@MainActor
@Test func archiveMovesAHabitToArchivedAndKeepsItsHistory() async throws {
    let store = try LocalDatabase.inMemory()
    let ids = try await addHabits(["Teeth", "Water"], to: store)
    try await store.correctDay(today, for: ids[0], to: 1, at: moment)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())

    let saving = model.archive(ids[0], at: moment)

    // The habit moves at once, so a history that shows it keeps showing it, now archived.
    #expect(model.active.map(\.habit.name) == ["Water"])
    #expect(model.archived.map(\.habit.name) == ["Teeth"])
    #expect(model.snapshot(for: ids[0])?.habit.archivedAt == moment)
    #expect(model.snapshot(for: ids[0])?.history.storedValue(on: today) == 1)
    await saving?.value
    let teeth = try #require(try await store.habits().first { $0.id == ids[0] })
    #expect(teeth.habit.isArchived)
    #expect(teeth.history.storedValue(on: today) == 1)
}

@MainActor
@Test func deleteRemovesAHabitWithItsHistory() async throws {
    let store = try LocalDatabase.inMemory()
    let ids = try await addHabits(["Teeth", "Water"], to: store)
    try await store.correctDay(today, for: ids[0], to: 1, at: moment)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())

    await model.delete(ids[0])?.value

    #expect(model.active.map(\.habit.name) == ["Water"])
    #expect(try await store.habits().map(\.habit.name) == ["Water"])
}

/// A habit with a goal of `goal` from Monday, December 14, and the model that shows it.
@MainActor
private func modelWithHabit(goal: Int, in store: any HabitStoring) async throws -> (HabitsModel, Habit.ID) {
    let draft = try HabitDraft(name: "Teeth", emoji: "🦷", unit: "times", goals: HabitGoals(dailyGoal: goal))
    let id = try await store.createHabit(draft, on: Day(year: 2026, month: 12, day: 14), at: moment)
    let model = HabitsModel(store: store)
    model.show(try await store.habits())
    return (model, id)
}

@MainActor
@Test func markingMondayOnWednesdayMakesMondayDoneWithABackfillEntry() async throws {
    let store = try LocalDatabase.inMemory()
    let (model, id) = try await modelWithHabit(goal: 2, in: store)
    let monday = Day(year: 2026, month: 12, day: 21)

    // `moment` is on Wednesday, December 23.
    let saved = await model.markPastDay(monday, of: id, adding: 2, at: moment,
                                        settings: CalendarSettings(firstWeekday: .monday), in: .gmt)

    #expect(saved)
    let history = try #require(try await store.habits().first).history
    #expect(history.value(on: monday) == 2)
    #expect(history.isDone(monday))
    #expect(history.value(on: today) == 0)
    let entry = try #require(history.entries.first)
    #expect(history.entries.count == 1)
    #expect((entry.day, entry.delta, entry.kind) == (monday, 2, .backfill))
    // The entry keeps the moment it was entered, not a moment of the day it counts for.
    #expect(entry.recordedAt == moment)
    let text = HistoryText(locale: Locale(identifier: "en_US@hours=h23"), timeZone: .gmt)
    #expect(text.entered(at: entry.recordedAt, now: moment).hasPrefix("Entered Wed, Dec 23 at "))
}

@MainActor
@Test func aMarkedAmountIsAddedToWhatTheDayAlreadyHas() async throws {
    let store = try LocalDatabase.inMemory()
    let (model, id) = try await modelWithHabit(goal: 3, in: store)
    let monday = Day(year: 2026, month: 12, day: 21)
    try await store.recordStep(for: id, on: monday, at: moment)
    model.show(try await store.habits())

    let saved = await model.markPastDay(monday, of: id, adding: 1, at: moment,
                                        settings: CalendarSettings(firstWeekday: .monday), in: .gmt)

    #expect(saved)
    let history = try #require(try await store.habits().first).history
    #expect(history.value(on: monday) == 2)
    #expect(history.entries.filter { $0.kind == .backfill }.map(\.delta) == [1])
}

@MainActor
@Test func anAmountTheStoreRefusesIsReportedAndWritesNothing() async throws {
    let store = try LocalDatabase.inMemory()
    let (model, id) = try await modelWithHabit(goal: 2, in: store)
    let settings = CalendarSettings(firstWeekday: .monday)
    let monday = Day(year: 2026, month: 12, day: 21)

    // Past the goal, and today, which is not a past day.
    #expect(await model.markPastDay(monday, of: id, adding: 3, at: moment, settings: settings, in: .gmt) == false)
    #expect(await model.markPastDay(today, of: id, adding: 1, at: moment, settings: settings, in: .gmt) == false)
    #expect(await HabitsModel(store: nil).markPastDay(monday, of: id, adding: 1, at: moment,
                                                      settings: settings, in: .gmt) == false)

    #expect(try await store.habits().first?.history.entries.isEmpty == true)
}
