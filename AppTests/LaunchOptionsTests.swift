// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import LocalStore
import Testing

private let app = "/Applications/Lanity.app/Lanity"

@Test func withNoArgumentsTheAppStartsTheStandardWay() {
    #expect(LaunchOptions(arguments: [app], configuration: .debug) == .standard)
}

@Test func aDebugBuildReadsEveryLaunchArgument() {
    let options = LaunchOptions(
        arguments: [app, "-startPage", "habits", "-now", "2026-12-23T09:41:00Z",
                    "-seed", "demo", "-sheet", "about", "-habitsTab", "archived"],
        configuration: .debug
    )
    #expect(options.startPage == .habits)
    #expect(options.habitsTab == .archived)
    #expect(options.now == Date(timeIntervalSince1970: 1_798_018_860))
    #expect(options.seed == .demo)
    #expect(options.sheet == .about)
}

@Test func aDebugBuildReadsEachPageAndSheet() {
    for page in Page.allCases {
        let options = LaunchOptions(arguments: [app, "-startPage", page.rawValue], configuration: .debug)
        #expect(options.startPage == page)
    }
    let sheets: [String: LaunchOptions.Sheet] = [
        "settings": .settings, "howToUse": .howToUse, "about": .about, "newHabit": .newHabit,
        "editHabit:2": .editHabit(2), "deleteHabit:0": .deleteHabit(0),
    ]
    for (argument, sheet) in sheets {
        let options = LaunchOptions(arguments: [app, "-sheet", argument], configuration: .debug)
        #expect(options.sheet == sheet, "-sheet \(argument)")
    }
    #expect(LaunchOptions(arguments: [app, "-seed", "empty"], configuration: .debug).seed == .empty)
    for tab in HabitsTab.allCases {
        let options = LaunchOptions(arguments: [app, "-habitsTab", tab.rawValue], configuration: .debug)
        #expect(options.habitsTab == tab)
    }
}

@Test func theEditorSheetsOpenTheHabitEditorAndNotTheSettingsSheet() {
    let edit = LaunchOptions(arguments: [app, "-sheet", "editHabit:1", "-editorScroll", "manage"],
                             configuration: .debug)
    #expect(edit.sheet?.isSettings == false)
    #expect(edit.editorLaunch == HabitEditorLaunch.Request(editor: .edit(index: 1, confirmsDelete: false),
                                                           scrollTo: .manage))
    let delete = LaunchOptions(arguments: [app, "-sheet", "deleteHabit:0"], configuration: .debug)
    #expect(delete.editorLaunch?.editor == .edit(index: 0, confirmsDelete: true))
    let new = LaunchOptions(arguments: [app, "-sheet", "newHabit"], configuration: .debug)
    #expect(new.editorLaunch?.editor == .new)
    #expect(LaunchOptions(arguments: [app, "-sheet", "about"], configuration: .debug).sheet?.isSettings == true)
    #expect(LaunchOptions(arguments: [app, "-sheet", "about"], configuration: .debug).editorLaunch == nil)
}

@Test func theSheetThatMarksAPastDayOpensOverAHistory() {
    let sheet = LaunchOptions(arguments: [app, "-sheet", "markPastDay"], configuration: .debug)
    #expect(sheet.pastDayLaunch == PastDayLaunch(day: nil, isCalendarOpen: false))
    #expect(sheet.historyLaunch == 0)
    #expect(sheet.sheet?.isSettings == false)
    #expect(sheet.editorLaunch == nil)
    let picker = LaunchOptions(arguments: [app, "-sheet", "markPastDayPicker", "-history", "2",
                                           "-pastDay", "2026-12-22"], configuration: .debug)
    #expect(picker.pastDayLaunch == PastDayLaunch(day: Day(year: 2026, month: 12, day: 22), isCalendarOpen: true))
    #expect(picker.historyLaunch == 2)
    // A day without the sheet, a day it cannot read, and a Release build open nothing.
    let alone = LaunchOptions(arguments: [app, "-pastDay", "2026-12-22"], configuration: .debug)
    #expect(alone.pastDayLaunch == nil && alone.historyLaunch == nil)
    #expect(LaunchOptions(arguments: [app, "-pastDay", "Tuesday"], configuration: .debug).pastDay == nil)
    #expect(LaunchOptions(arguments: [app, "-sheet", "markPastDay"], configuration: .release) == .standard)
}

@Test func anEditorSheetWithABadIndexIsIgnored() {
    for argument in ["editHabit", "editHabit:", "editHabit:-1", "editHabit:x", "renameHabit:1", "editHabit:1:2"] {
        #expect(LaunchOptions(arguments: [app, "-sheet", argument], configuration: .debug).sheet == nil,
                "-sheet \(argument)")
    }
}

@Test func aDateAloneFixesThatDateInTheDeviceTimeZoneForEveryDayBoundary() throws {
    let options = LaunchOptions(arguments: [app, "-now", "2026-12-23"], configuration: .debug)
    let now = try #require(options.now)
    for hour in 0...CalendarSettings.latestDayBoundaryHour {
        let settings = CalendarSettings(dayBoundaryHour: hour, firstWeekday: .monday)
        #expect(settings.day(of: now, in: .current) == Day(year: 2026, month: 12, day: 23),
                "a new day that starts at \(hour):00")
    }
}

@Test func anArgumentWithAnUnknownValueIsIgnored() {
    let options = LaunchOptions(
        arguments: [app, "-startPage", "settings", "-now", "yesterday", "-seed", "full", "-sheet", "help",
                    "-habitsTab", "deleted", "-editorScroll", "notes"],
        configuration: .debug
    )
    #expect(options == .standard)
}

@Test func anArgumentWithNoValueIsIgnored() {
    #expect(LaunchOptions(arguments: [app, "-startPage"], configuration: .debug) == .standard)
}

@Test func aReleaseBuildIgnoresTheLaunchArguments() {
    let options = LaunchOptions(
        arguments: [app, "-startPage", "habits", "-now", "2026-12-23T09:41:00Z",
                    "-seed", "demo", "-sheet", "editHabit:0", "-editorScroll", "manage", "-habitsTab", "archived"],
        configuration: .release
    )
    #expect(options == .standard)
}

@Test func theTestsRunInADebugBuild() {
    #expect(BuildConfiguration.current == .debug)
}

@Test func theDemoSeedAddsSevenActiveAndTwoArchivedSyntheticHabits() async throws {
    let store = try LocalDatabase.inMemory()
    let today = Day(year: 2026, month: 12, day: 23)
    let moment = Date(timeIntervalSince1970: 1_798_018_860)
    try await DemoHabits.add(to: store, today: today, at: moment)
    let habits = try await store.habits()
    let active = habits.filter { !$0.habit.isArchived }
    let archived = habits.filter(\.habit.isArchived)
    #expect(active.count == 7)
    #expect(archived.count == 2)
    #expect(active.allSatisfy { $0.history.storedValue(on: today.adding(days: -1)) >= 0 })
    #expect(active.contains { $0.history.storedValue(on: today) > 0 })
    #expect(archived.allSatisfy { ($0.habit.archivedAt ?? .distantFuture) < moment })
}

@Test func aDebugBuildReadsTheHistoryToOpenAndTheDemoVariants() {
    let options = LaunchOptions(arguments: [app, "-startPage", "habits", "-history", "2", "-seed", "demoCorrection"],
                                configuration: .debug)
    #expect(options.history == 2)
    #expect(options.seed == .demoCorrection)
    #expect(LaunchOptions(arguments: [app, "-seed", "demoLongName"], configuration: .debug).seed == .demoLongName)
    #expect(LaunchOptions(arguments: [app, "-history", "-1"], configuration: .debug).history == nil)
    #expect(LaunchOptions(arguments: [app, "-history", "first"], configuration: .debug).history == nil)
    #expect(LaunchOptions(arguments: [app, "-history", "0"], configuration: .release).history == nil)
}

@Test func theFirstDemoHabitsHistoryEndsAsTheHistoryPageIsDrawn() async throws {
    let store = try LocalDatabase.inMemory()
    // Thursday, December 24, 2026, at 09:41 in the device's time zone.
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    let moment = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 9, minute: 41)))
    let today = Day(year: 2026, month: 12, day: 24)
    try await DemoHabits.add(to: store, today: today, at: moment)
    let teeth = try #require(try await store.habits().first)
    let history = teeth.history

    #expect(history.value(on: today) == 1)
    #expect(history.isDone(today.adding(days: -1)))
    #expect(history.isDone(today.adding(days: -2)))
    #expect(history.entries.contains { $0.day == today.adding(days: -2) && $0.kind == .backfill })
    #expect(history.storedValue(on: today.adding(days: -3)) == 0)
    #expect(!history.entries.contains { $0.kind == .correction })
    #expect(history.entries.allSatisfy { $0.recordedAt <= moment })
    let settings = CalendarSettings(firstWeekday: .sunday)
    #expect(history.weekProgress(containing: today, today: today, settings: settings)
        == HabitProgress(done: 3, target: 6))
    #expect(history.monthProgress(today.calendarMonth, today: today) == HabitProgress(done: 19, target: 26))
}

@Test func theCorrectionDemoTakesOneOfTodaysTwoTapsBack() async throws {
    let store = try LocalDatabase.inMemory()
    let today = Day(year: 2026, month: 12, day: 24)
    try await DemoHabits.add(to: store, today: today, at: .distantFuture, variant: .demoCorrection)
    let teeth = try #require(try await store.habits().first)
    let todays = teeth.history.entries.filter { $0.day == today }.sorted { $0.recordedAt < $1.recordedAt }

    #expect(todays.map(\.delta) == [1, 1, -1])
    #expect(todays.last?.kind == .correction)
    #expect(teeth.history.value(on: today) == 1)
}
