// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import Testing

private let english = HabitSummary(locale: Locale(identifier: "en_US"), bundle: .main)

/// The Ukrainian strings of the app, read from the app's own Ukrainian localization.
private func ukrainian() throws -> HabitSummary {
    let path = try #require(Bundle.main.path(forResource: "uk", ofType: "lproj"))
    return HabitSummary(locale: Locale(identifier: "uk_UA"), bundle: try #require(Bundle(path: path)))
}

@Test func aHabitOnEveryDayReadsEveryDay() throws {
    let goals = try HabitGoals(dailyGoal: 2, weeklyQuota: 6)
    #expect(english.line(for: goals, unit: "times", firstWeekday: .monday)
        == "Every day · 2 times · 6 of 7 a week")
}

@Test func aHabitFromMondayToFridayReadsWeekdays() throws {
    let goals = try HabitGoals(dailyGoal: 1, weekdays: [.monday, .tuesday, .wednesday, .thursday, .friday])
    #expect(english.line(for: goals, unit: "times", firstWeekday: .monday)
        == "Weekdays · 1 time · 5 of 5 a week")
}

@Test func aHabitOnChosenDaysListsTheirShortNames() throws {
    let goals = try HabitGoals(dailyGoal: 1, weekdays: [.saturday, .tuesday])
    #expect(english.line(for: goals, unit: "times", firstWeekday: .monday)
        == "Tue, Sat · 1 time · 2 of 2 a week")
}

@Test func chosenDaysFollowTheFirstDayOfTheWeek() {
    let days: Set<Weekday> = [.sunday, .tuesday, .saturday]
    #expect(english.days(days, firstWeekday: .monday) == "Tue, Sat, Sun")
    #expect(english.days(days, firstWeekday: .sunday) == "Sun, Tue, Sat")
}

@Test func sixWeekdaysAreListedRatherThanSummarized() {
    let days: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
    #expect(english.days(days, firstWeekday: .monday) == "Mon, Tue, Wed, Thu, Fri, Sat")
}

@Test func aPresetUnitTakesItsPluralFormAndTheLocaleGrouping() {
    #expect(english.amount(1, unit: "times") == "1 time")
    #expect(english.amount(2000, unit: "ml") == "2,000 ml")
    #expect(english.amount(30, unit: "minutes") == "30 minutes")
    #expect(english.amount(1, unit: "hours") == "1 hour")
    #expect(english.amount(8, unit: "glasses") == "8 glasses")
    #expect(english.amount(1, unit: "bottles") == "1 bottle")
    #expect(english.amount(20, unit: "pages") == "20 pages")
    #expect(english.amount(8000, unit: "steps") == "8,000 steps")
}

@Test func aCustomUnitIsShownAsTyped() {
    #expect(english.amount(3, unit: "laps") == "3 laps")
    #expect(english.amount(1, unit: "Laps") == "1 Laps")
}

@Test func everyPresetUnitHasItsOwnText() {
    for unit in HabitSummary.presetUnits {
        #expect(english.amount(2, unit: unit) == "2 \(unit)")
    }
}

@Test func anArchivedHabitShowsItsDailyGoal() throws {
    let goals = try HabitGoals(dailyGoal: 20)
    #expect(english.dailyGoal(goals, unit: "minutes") == "20 minutes a day")
}

@Test func theArchiveDateShowsTheYearOnlyWhenItIsNotThisYear() throws {
    let utc = try #require(TimeZone(identifier: "UTC"))
    let now = Date(timeIntervalSince1970: 1_798_018_860)  // 2026-12-23
    let thisYear = Date(timeIntervalSince1970: 1_796_040_000)  // 2026-11-30
    let lastYear = Date(timeIntervalSince1970: 1_764_504_000)  // 2025-11-30
    #expect(english.archived(on: thisYear, now: now, timeZone: utc) == "Archived Nov 30")
    #expect(english.archived(on: lastYear, now: now, timeZone: utc) == "Archived Nov 30, 2025")
}

// The source code holds no Ukrainian text, so these tests compare the Ukrainian results with
// one another, with the Ukrainian localization and with the Ukrainian locale's own formats.

@Test func inUkrainianAUnitTakesThePluralFormTheNumberNeeds() throws {
    let summary = try ukrainian()
    let one = summary.amount(1, unit: "times")
    let few = summary.amount(2, unit: "times")
    let many = summary.amount(5, unit: "times")
    // Ukrainian has a form for one, a form for a few and a form for many.
    #expect(Set([one, few, many].map { $0.dropFirst(2) }).count == 3)
    #expect(one.hasPrefix("1 ") && few.hasPrefix("2 ") && many.hasPrefix("5 "))
    // 21 takes the form of 1, and 22 the form of 2.
    #expect(summary.amount(21, unit: "minutes").dropFirst(3) == summary.amount(1, unit: "minutes").dropFirst(2))
    #expect(summary.amount(22, unit: "times").dropFirst(3) == few.dropFirst(2))
    // No preset unit falls back to the English text.
    for unit in HabitSummary.presetUnits {
        #expect(summary.amount(2, unit: unit) != english.amount(2, unit: unit))
    }
}

@Test func inUkrainianTheSummaryUsesUkrainianDayNamesAndGrouping() throws {
    let summary = try ukrainian()
    let locale = Locale(identifier: "uk_UA")
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = locale
    let names = calendar.shortStandaloneWeekdaySymbols.map { $0.prefix(1).uppercased(with: locale) + $0.dropFirst() }

    let chosen = try HabitGoals(dailyGoal: 1, weekdays: [.tuesday, .saturday])
    let line = summary.line(for: chosen, unit: "times", firstWeekday: .monday)
    #expect(line.hasPrefix("\(names[2]), \(names[6]) · \(summary.amount(1, unit: "times")) · "))
    #expect(line.hasSuffix(summary.quota(2, of: 2)))
    #expect(summary.quota(2, of: 2) != english.quota(2, of: 2))

    let water = try HabitGoals(dailyGoal: 2000, weeklyQuota: 5)
    let waterLine = summary.line(for: water, unit: "ml", firstWeekday: .monday)
    #expect(waterLine.contains(2000.formatted(.number.locale(locale))))
    #expect(!waterLine.contains("2000") && !waterLine.contains("2,000"))
    #expect(summary.days(Set(Weekday.allCases), firstWeekday: .monday) != "Every day")
}

// MARK: - The habit editor

@Test func theEditorWritesTheStepWithItsUnit() {
    #expect(english.step(1, unit: "times") == "+1 time")
    #expect(english.step(250, unit: "ml") == "+250 ml")
    #expect(english.step(3, unit: "laps") == "+3 laps")
}

@Test func theEditorNamesAPresetUnitForAnyAmountAndACustomUnitAsTyped() {
    for unit in HabitSummary.presetUnits {
        #expect(english.unitName(unit) == unit)
    }
    #expect(english.unitName("laps of pool") == "laps of pool")
}

@Test func theEditorSumsUpTheSelectedDays() {
    #expect(english.selectedDays(Set(Weekday.allCases)) == "Every day")
    #expect(english.selectedDays([.monday, .tuesday, .wednesday, .thursday, .friday]) == "Weekdays")
    #expect(english.selectedDays([.tuesday, .saturday, .sunday]) == "3 days")
    #expect(english.selectedDays([.monday]) == "1 day")
}

@Test func theEditorWritesTheQuotaAndTheNotes() {
    #expect(english.quotaValue(6, of: 7) == "6 of 7")
    #expect(english.suggestedNote(26, monthDays: 31) == "Suggested from the weekly quota: 26 of 31 days.")
    #expect(english.stepNote(dailyGoal: 2000, unit: "ml")
        == "Each + on Day adds this amount: from 1 to the daily goal (2,000 ml).")
}

@Test func theDayChipsShowTheFirstLetterAndVoiceOverReadsTheName() {
    #expect(english.weekdayLetter(.monday) == "M")
    #expect(english.weekdayLetter(.sunday) == "S")
    #expect(english.weekdayName(.monday) == "Monday")
}

@Test func inUkrainianTheEditorTextsAreTranslated() throws {
    let summary = try ukrainian()
    for unit in HabitSummary.presetUnits where unit != "ml" {
        #expect(summary.unitName(unit) != english.unitName(unit))
    }
    #expect(summary.selectedDays(Set(Weekday.allCases)) != "Every day")
    #expect(summary.quotaValue(6, of: 7) != english.quotaValue(6, of: 7))
    #expect(summary.quotaValue(6, of: 7).hasPrefix("6 ") && summary.quotaValue(6, of: 7).hasSuffix(" 7"))
    #expect(summary.stepNote(dailyGoal: 2, unit: "times").contains(summary.amount(2, unit: "times")))
    let locale = Locale(identifier: "uk_UA")
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = locale
    #expect(summary.weekdayName(.monday).lowercased(with: locale) == calendar.standaloneWeekdaySymbols[1].lowercased(with: locale))
}

@Test func inUkrainianTheDaysOfTheMonthTakeTheFormTheNumberNeeds() throws {
    let summary = try ukrainian()
    let thirtyOne = summary.suggestedNote(26, monthDays: 31)
    let thirty = summary.suggestedNote(26, monthDays: 30)
    let twentyEight = summary.suggestedNote(20, monthDays: 28)
    #expect(thirtyOne != english.suggestedNote(26, monthDays: 31))
    #expect(thirtyOne.contains("26") && thirtyOne.contains("31"))
    // 31 ends in 1 and takes another form of the word for days than 30 and 28, which share one.
    let wordAfter = { (note: String, number: String) in
        note.components(separatedBy: number + " ").last ?? ""
    }
    #expect(wordAfter(thirtyOne, "31") != wordAfter(thirty, "30"))
    #expect(wordAfter(thirty, "30") == wordAfter(twentyEight, "28"))
    // A count of days takes the form for one, a few or many.
    let counts = [1, 2, 5].map { summary.selectedDays(Set(Weekday.allCases.prefix($0))) }
    #expect(Set(counts.map { $0.dropFirst(2) }).count == 3)
}
