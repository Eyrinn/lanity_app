// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import LocalStore
import SwiftUI
import Testing

/// A preferences store of its own for each test, so no test reads another's values.
private func freshDefaults() -> UserDefaults {
    let name = "AppSettingsTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@MainActor
@Test func theThemeFollowsTheSystemUntilTheUserChoosesOne() {
    let settings = AppSettings(defaults: freshDefaults())
    #expect(settings.theme == .system)
    #expect(settings.theme.interfaceStyle == .unspecified)
}

@MainActor
@Test func theChosenThemeSurvivesARestart() {
    let defaults = freshDefaults()
    AppSettings(defaults: defaults).theme = .dark
    #expect(AppSettings(defaults: defaults).theme == .dark)
}

@Test func eachThemeForcesItsInterfaceStyle() {
    #expect(AppSettings.Theme.light.interfaceStyle == .light)
    #expect(AppSettings.Theme.dark.interfaceStyle == .dark)
}

/// A Gregorian calendar whose week starts on `firstWeekday`, 1 for Sunday.
private func calendar(firstWeekday: Int) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = firstWeekday
    return calendar
}

@MainActor
@Test func aNewDayStartsAtMidnightAndTheWeekOnTheDevicesFirstWeekdayByDefault() {
    let monday = AppSettings(defaults: freshDefaults(), calendar: calendar(firstWeekday: 2))
    #expect(monday.calendarSettings == CalendarSettings(dayBoundaryHour: 0, firstWeekday: .monday))
    let sunday = AppSettings(defaults: freshDefaults(), calendar: calendar(firstWeekday: 1))
    #expect(sunday.calendarSettings.firstWeekday == .sunday)
}

@MainActor
@Test func theCalendarSettingsAreReadFromTheStore() async throws {
    let store = try LocalDatabase.inMemory()
    try await store.saveCalendarSettings(CalendarSettings(dayBoundaryHour: 5, firstWeekday: .saturday))
    let settings = AppSettings(defaults: freshDefaults(), store: store)
    await settings.loadCalendarSettings()
    #expect(settings.calendarSettings == CalendarSettings(dayBoundaryHour: 5, firstWeekday: .saturday))
}

@MainActor
@Test func theNewDayHourIsSavedToTheStoreAndSurvivesARestart() async throws {
    let store = try LocalDatabase.inMemory()
    let settings = AppSettings(defaults: freshDefaults(), store: store)
    await settings.loadCalendarSettings()
    await settings.setDayBoundaryHour(4)
    #expect(settings.calendarSettings.dayBoundaryHour == 4)
    #expect(try await store.calendarSettings().dayBoundaryHour == 4)

    let restarted = AppSettings(defaults: freshDefaults(), store: store)
    await restarted.loadCalendarSettings()
    #expect(restarted.calendarSettings.dayBoundaryHour == 4)
}

@MainActor
@Test func theFirstWeekdayIsSavedToTheStoreAndKeepsTheNewDayHour() async throws {
    let store = try LocalDatabase.inMemory()
    let settings = AppSettings(defaults: freshDefaults(), store: store)
    await settings.setDayBoundaryHour(2)
    await settings.setFirstWeekday(.sunday)
    #expect(try await store.calendarSettings() == CalendarSettings(dayBoundaryHour: 2, firstWeekday: .sunday))
}

@MainActor
@Test func choosingOnlyTheNewDayHourLeavesTheWeekStartFollowingTheDevice() async throws {
    let store = try LocalDatabase.inMemory()
    let mondayDevice = AppSettings(defaults: freshDefaults(), store: store,
                                   calendar: calendar(firstWeekday: 2))
    await mondayDevice.setDayBoundaryHour(3)

    // Later the device calendar starts the week on Sunday. No first weekday was ever chosen,
    // so the week follows the device.
    let sundayDevice = AppSettings(defaults: freshDefaults(), store: store,
                                   calendar: calendar(firstWeekday: 1))
    await sundayDevice.loadCalendarSettings()
    #expect(sundayDevice.calendarSettings == CalendarSettings(dayBoundaryHour: 3, firstWeekday: .sunday))
}

@MainActor
@Test func choosingTheWeekdayTheDeviceAlreadyStartsOnSavesItAsTheUsersChoice() async throws {
    let store = try LocalDatabase.inMemory()
    let mondayDevice = AppSettings(defaults: freshDefaults(), store: store,
                                   calendar: calendar(firstWeekday: 2))
    await mondayDevice.loadCalendarSettings()
    #expect(mondayDevice.calendarSettings.firstWeekday == .monday)
    await mondayDevice.setFirstWeekday(.monday)

    // Later the device calendar starts the week on Sunday. The user chose Monday, so the week
    // still starts on Monday.
    let sundayDevice = AppSettings(defaults: freshDefaults(), store: store,
                                   calendar: calendar(firstWeekday: 1))
    await sundayDevice.loadCalendarSettings()
    #expect(sundayDevice.calendarSettings.firstWeekday == .monday)
}

@MainActor
@Test func aThreeOClockBoundaryPutsAStepAtOneOnThePreviousDay() async throws {
    let settings = AppSettings(defaults: freshDefaults(), store: try LocalDatabase.inMemory())
    await settings.setDayBoundaryHour(3)
    let zone = try #require(TimeZone(identifier: "Europe/Kyiv"))
    var local = Calendar(identifier: .gregorian)
    local.timeZone = zone
    let oneAM = try #require(local.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 1)))
    #expect(settings.calendarSettings.day(of: oneAM, in: zone) == Day(year: 2026, month: 12, day: 22))
}

@MainActor
@Test func aSundayFirstWeekdayStartsTheWeekOnSunday() async throws {
    let settings = AppSettings(defaults: freshDefaults(), store: try LocalDatabase.inMemory(),
                               calendar: calendar(firstWeekday: 2))
    await settings.setFirstWeekday(.sunday)
    let wednesday = Day(year: 2026, month: 12, day: 23)
    #expect(settings.calendarSettings.weekStart(of: wednesday) == Day(year: 2026, month: 12, day: 20))
}
