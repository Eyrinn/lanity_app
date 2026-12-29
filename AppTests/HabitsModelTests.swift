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
