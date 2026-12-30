// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import Testing

/// Thursday, December 24, 2026.
private let today = Day(year: 2026, month: 12, day: 24)

private let english = HistoryText(locale: Locale(identifier: "en_US"), bundle: .main, timeZone: .gmt)
private let english24 = HistoryText(locale: Locale(identifier: "en_US@hours=h23"), bundle: .main, timeZone: .gmt)

/// The Ukrainian strings of the app, read from the app's own Ukrainian localization.
private func ukrainian() throws -> HistoryText {
    let path = try #require(Bundle.main.path(forResource: "uk", ofType: "lproj"))
    return HistoryText(locale: Locale(identifier: "uk_UA"), bundle: try #require(Bundle(path: path)),
                       timeZone: .gmt)
}

private func moment(_ day: Int, _ hour: Int, _ minute: Int, year: Int = 2026) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar.date(from: DateComponents(year: year, month: 12, day: day, hour: hour, minute: minute))!
}

@Test func todayIsTitledTodayAndOtherDaysByTheirDate() {
    #expect(english.dayTitle(today, today: today) == "Today, Thu, Dec 24")
    #expect(english.dayTitle(today.adding(days: -1), today: today) == "Wed, Dec 23")
}

@Test func aDayOfAnotherYearShowsItsYear() {
    #expect(english.dayTitle(Day(year: 2025, month: 12, day: 31), today: Day(year: 2026, month: 1, day: 2))
        == "Wed, Dec 31, 2025")
}

@Test func aDaysTotalReadsItsValueOfTheGoalWithTheUnit() {
    #expect(english.total(1, of: 2, unit: "times") == "1 / 2 times")
    #expect(english.total(20, of: 20, unit: "minutes") == "20 / 20 minutes")
    #expect(english.spokenTotal(1, of: 2, unit: "times", isDone: false) == "1 of 2 times")
    #expect(english.spokenTotal(2, of: 2, unit: "times", isDone: true) == "2 of 2 times, done")
}

@Test func anEntrysAmountIsSigned() {
    #expect(english.amount(1, unit: "times") == "+1 time")
    #expect(english.amount(-1, unit: "times") == "\u{2212}1 time")
    #expect(english.amount(20, unit: "minutes") == "+20 minutes")
}

@Test func aTimeFollowsTheClockOfTheLocale() {
    #expect(english24.time(of: moment(24, 7, 45)) == "07:45")
    #expect(english24.time(of: moment(23, 22, 10)) == "22:10")
    #expect(english.time(of: moment(23, 22, 10)).hasPrefix("10:10"))
}

@Test func aBackfilledEntrySaysWhenItWasEntered() {
    #expect(english24.entered(at: moment(23, 8, 15), now: moment(24, 9, 0)) == "Entered Wed, Dec 23 at 08:15")
    #expect(english24.entered(at: moment(31, 8, 15, year: 2025), now: moment(2, 9, 0))
        == "Entered Wed, Dec 31, 2025 at 08:15")
}

@Test func theCardsNameTheMonthAndCountItsDoneDays() {
    #expect(english.monthName(Month(year: 2026, month: 12)) == "December")
    #expect(english.progress(HabitProgress(done: 19, target: 26)) == "19 of 26")
}

@Test func theHistoryReadsInUkrainian() throws {
    let text = try ukrainian()
    let path = try #require(Bundle.main.path(forResource: "uk", ofType: "lproj"))
    let summary = HabitSummary(locale: Locale(identifier: "uk_UA"), bundle: try #require(Bundle(path: path)))
    let entered = moment(23, 8, 15)
    let now = moment(24, 9, 0)

    #expect(text.dayTitle(today, today: today) != english.dayTitle(today, today: today))
    #expect(text.dayTitle(today.adding(days: -1), today: today).contains("23"))
    // The value and the amounts take the Ukrainian unit with the form the number needs.
    #expect(text.total(1, of: 2, unit: "times") == "1 / " + summary.amount(2, unit: "times"))
    #expect(text.amount(-1, unit: "times") == "\u{2212}" + summary.amount(1, unit: "times"))
    #expect(text.monthName(Month(year: 2026, month: 12)) != "December")
    let progress = text.progress(HabitProgress(done: 3, target: 6))
    #expect(progress != "3 of 6" && progress.hasPrefix("3 ") && progress.hasSuffix(" 6"))
    #expect(text.entered(at: entered, now: now) != english24.entered(at: entered, now: now))
    #expect(text.entered(at: entered, now: now).hasSuffix(" 08:15"))
    #expect(text.spokenTotal(2, of: 2, unit: "times", isDone: true)
        != english.spokenTotal(2, of: 2, unit: "times", isDone: true))
}

/// The texts of the history page that are not built from numbers have a Ukrainian translation.
@Test(arguments: ["This week", "days done", "Mark a past day", "Nothing recorded", "Backfilled", "Corrected",
                  "Hidden from Day. Its history is kept.", "Edit"])
func theHistoryLabelsAreTranslatedIntoUkrainian(_ label: String) throws {
    let path = try #require(Bundle.main.path(forResource: "uk", ofType: "lproj"))
    let ukrainian = try #require(Bundle(path: path))
    let missing = "no translation"
    let translation = ukrainian.localizedString(forKey: label, value: missing, table: nil)
    #expect(translation != missing)
    #expect(translation != label)
}
