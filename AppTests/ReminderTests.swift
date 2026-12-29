// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import LocalStore
import Testing
import UserNotifications

/// Keeps the pending reminders in memory, with every replacement in order.
private actor FakeReminderCenter: ReminderCenter {
    private(set) var replacements: [[ReminderNotification]] = []

    var pending: [ReminderNotification] { replacements.last ?? [] }

    func replacePending(with reminders: [ReminderNotification]) {
        replacements.append(reminders)
    }
}

/// Wednesday.
private let today = Day(year: 2026, month: 12, day: 23)

/// A moment on the device's calendar, `days` days after `today`.
private func moment(_ hour: Int, _ minute: Int = 0, daysLater days: Int = 0) -> Date {
    let day = today.adding(days: days)
    return Calendar(identifier: .gregorian).date(
        from: DateComponents(year: day.year, month: day.month, day: day.day,
                             hour: hour, minute: minute))!
}

private func at(_ hour: Int, _ minute: Int = 0) -> ReminderTime {
    ReminderTime(hour: hour, minute: minute)!
}

private func water(goal: Int = 2, reminders: [ReminderTime]) throws -> HabitDraft {
    try HabitDraft(name: "Water", emoji: "💧", unit: "glasses", goals: HabitGoals(dailyGoal: goal),
                   remindersEnabled: true, reminders: reminders)
}

@MainActor
private func scheduler(_ store: any HabitStoring, _ center: FakeReminderCenter, now: Date,
                       debounce: Duration = .seconds(1)) -> ReminderScheduler {
    ReminderScheduler(store: store, settings: appSettings(store), clock: .fixed(now),
                      center: center, debounce: debounce)
}

@MainActor
private func appSettings(_ store: any HabitStoring) -> AppSettings {
    AppSettings(defaults: UserDefaults(suiteName: "ReminderTests")!, store: store)
}

/// Waits until `condition` holds, for at most five seconds.
@MainActor
private func eventually(_ condition: @MainActor () async -> Bool) async throws -> Bool {
    for _ in 0..<500 {
        if await condition() { return true }
        try await Task.sleep(for: .milliseconds(10))
    }
    return await condition()
}

// MARK: Content

@Test func aReminderShowsTheHabitAndTheDaysValueAgainstTheGoal() async throws {
    let store = try LocalDatabase.inMemory()
    let id = try await store.createHabit(water(goal: 8, reminders: [at(21, 30)]), on: today,
                                         at: moment(8))
    for _ in 0..<3 { try await store.recordStep(for: id, on: today, at: moment(9)) }
    let snapshot = try #require(try await store.habits().first)
    let planned = PlannedReminder(habitID: id, day: today, time: at(21, 30), moment: moment(21, 30))
    let request = ReminderNotification(planned, of: snapshot, timeZone: .current).request

    #expect(request.content.title == "💧 Water")
    #expect(request.content.body == "Today: 3 / 8 glasses")
    #expect(request.content.threadIdentifier == id.uuidString)
    #expect(request.content.sound == .default)

    let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
    #expect(!trigger.repeats)
    #expect(trigger.dateComponents.hour == 21)
    #expect(trigger.dateComponents.minute == 30)
    #expect(trigger.dateComponents.day == 23)
}

@Test func aReminderOfALaterDayStartsFromZero() async throws {
    let store = try LocalDatabase.inMemory()
    let id = try await store.createHabit(water(goal: 8, reminders: [at(9)]), on: today, at: moment(8))
    try await store.recordStep(for: id, on: today, at: moment(9))
    let snapshot = try #require(try await store.habits().first)
    let planned = PlannedReminder(habitID: id, day: today.adding(days: 1), time: at(9),
                                  moment: moment(9, daysLater: 1))
    #expect(ReminderNotification(planned, of: snapshot, timeZone: .current).body
            == "Today: 0 / 8 glasses")
}

@Test func theSystemDeliversAReminderAtItsMoment() async throws {
    let store = try LocalDatabase.inMemory()
    let id = try await store.createHabit(water(reminders: [at(9)]), on: today, at: moment(8))
    let snapshot = try #require(try await store.habits().first)
    // The system gives a next date only to a trigger in the future of the device's clock.
    let calendar = Calendar(identifier: .gregorian)
    let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: Date()))
    let delivery = try #require(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow))
    let planned = PlannedReminder(habitID: id, day: today, time: at(9), moment: delivery)
    let trigger = ReminderNotification(planned, of: snapshot, timeZone: .current).request.trigger
    #expect((trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() == delivery)
}

// MARK: Rebuilds

@MainActor
@Test func aRebuildReplacesThePendingRemindersWithThePlan() async throws {
    let store = try LocalDatabase.inMemory()
    let center = FakeReminderCenter()
    let id = try await store.createHabit(water(reminders: [at(8), at(21, 30)]), on: today,
                                         at: moment(7))
    let scheduler = scheduler(store, center, now: moment(10))
    await scheduler.rebuild()
    #expect(await center.pending.first?.date.day == 23)

    // The goal is reached at 10:00: nothing is left for today, and both come tomorrow.
    try await store.correctDay(today, for: id, to: 2, at: moment(10))
    await scheduler.rebuild()
    let next = await center.pending.prefix(2).map { [$0.date.day, $0.date.hour, $0.date.minute] }
    #expect(next == [[24, 8, 0], [24, 21, 30]])

    try await store.archiveHabit(id, at: moment(10))
    await scheduler.rebuild()
    #expect(await center.pending.isEmpty)
}

@MainActor
@Test func aReminderKeepsItsIdFromOneRebuildToTheNext() async throws {
    let store = try LocalDatabase.inMemory()
    let center = FakeReminderCenter()
    let id = try await store.createHabit(water(reminders: [at(21, 30)]), on: today, at: moment(7))
    let scheduler = scheduler(store, center, now: moment(10))
    await scheduler.rebuild()
    try await store.recordStep(for: id, on: today, at: moment(10))
    await scheduler.rebuild()
    let replacements = await center.replacements
    #expect(replacements[0].map(\.id) == replacements[1].map(\.id))
    #expect(Set(replacements[0].map(\.id)).count == replacements[0].count)
    #expect(replacements[0].first?.body == "Today: 0 / 2 glasses")
    #expect(replacements[1].first?.body == "Today: 1 / 2 glasses")
}

@MainActor
@Test func aRebuildReadsTheSavedDayBoundaryEvenWhenNothingReadItBefore() async throws {
    let store = try LocalDatabase.inMemory()
    try await store.saveDayBoundaryHour(3)
    let center = FakeReminderCenter()
    // At 02:00 it is still Tuesday, and Tuesday's goal is reached.
    let tuesday = today.adding(days: -1)
    let id = try await store.createHabit(water(reminders: [at(2, 30), at(9)]), on: tuesday,
                                         at: moment(9, daysLater: -1))
    try await store.correctDay(tuesday, for: id, to: 2, at: moment(1))
    await scheduler(store, center, now: moment(2)).rebuild()
    let first = await center.pending.first?.date
    #expect(first?.day == 23)
    #expect(first?.hour == 9)
}

@MainActor
@Test func writesCloseTogetherStartOneRebuild() async throws {
    let store = try LocalDatabase.inMemory()
    let center = FakeReminderCenter()
    let scheduler = scheduler(store, center, now: moment(7), debounce: .milliseconds(300))
    let following = Task { await scheduler.followStore() }
    defer { following.cancel() }
    #expect(try await eventually { await center.replacements.count == 1 })

    let id = try await store.createHabit(water(goal: 5, reminders: [at(21)]), on: today, at: moment(7))
    for _ in 0..<4 { try await store.recordStep(for: id, on: today, at: moment(7)) }
    #expect(try await eventually { await center.pending.first?.body == "Today: 4 / 5 glasses" })
    #expect(await center.replacements.count == 2)
}

@MainActor
@Test func aRebuildTakesThePlaceOfTheOneThatWaits() async throws {
    let store = try LocalDatabase.inMemory()
    let center = FakeReminderCenter()
    let scheduler = scheduler(store, center, now: moment(7), debounce: .milliseconds(500))
    let following = Task { await scheduler.followStore() }
    defer { following.cancel() }
    #expect(try await eventually { await center.replacements.count == 1 })

    _ = try await store.createHabit(water(reminders: [at(21)]), on: today, at: moment(7))
    try await Task.sleep(for: .milliseconds(100))
    await scheduler.rebuild()
    #expect(await center.pending.first?.date.hour == 21)
    try await Task.sleep(for: .milliseconds(700))
    #expect(await center.replacements.count == 2)
}

@MainActor
@Test func withNoStoreThePendingRemindersStay() async {
    let center = FakeReminderCenter()
    let settings = AppSettings(defaults: UserDefaults(suiteName: "ReminderTests")!)
    let scheduler = ReminderScheduler(store: nil, settings: settings, center: center)
    await scheduler.followStore()
    await scheduler.rebuild()
    #expect(await center.replacements.isEmpty)
}

@MainActor
@Test func theDemoHabitsKeepTheNearestSixtyFourPending() async throws {
    let store = try LocalDatabase.inMemory()
    let now = moment(9, 41)
    try await DemoHabits.add(to: store, today: today, at: now)
    let center = FakeReminderCenter()
    await scheduler(store, center, now: now).rebuild()
    let pending = await center.pending
    #expect(pending.count == ReminderPlan.systemLimit)

    let all = ReminderPlan.reminders(for: try await store.habits(), now: now,
                                     settings: try await store.calendarSettings(),
                                     timeZone: .current, limit: .max)
    #expect(all.count > pending.count)
    let calendar = Calendar(identifier: .gregorian)
    #expect(pending.map { calendar.date(from: $0.date) } == all.prefix(64).map(\.moment))
    // Today's goal of Vitamins is reached, so its first reminder is tomorrow's.
    #expect(pending.first { $0.title == "💊 Vitamins" }?.date.day == 24)
}

// MARK: Taps

@MainActor
@Test func aTappedReminderAsksForDay() {
    let request = PageRequest()
    ReminderTaps(pageRequest: request).openDay()
    #expect(request.page == .day)
}

// MARK: Refresh

@MainActor
@Test func theAppIsAllowedToRunTheBackgroundRefresh() {
    let info = Bundle.main.infoDictionary
    #expect(info?["BGTaskSchedulerPermittedIdentifiers"] as? [String]
            == [ReminderRefresh.taskIdentifier])
    #expect(info?["UIBackgroundModes"] as? [String] == ["fetch"])
}

@Test func theNextRefreshIsADayLaterAtTheEarliest() {
    let request = ReminderRefresh.request(after: moment(10))
    #expect(request.identifier == ReminderRefresh.taskIdentifier)
    #expect(request.earliestBeginDate == moment(10).addingTimeInterval(24 * 60 * 60))
}
