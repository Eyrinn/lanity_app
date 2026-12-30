// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation

/// How the Habits page and the habit editor write a habit's goals, its unit, its days and the
/// day it was archived.
///
/// Each text is in the language of `bundle`, and its numbers, day names and dates follow
/// `locale`. The app passes its own bundle and the locale it runs in; a test passes another
/// language.
struct HabitSummary {
    var locale: Locale = .current
    var bundle: Bundle = .main

    /// The preset units: the stored unit names that `amount(_:unit:)` translates and gives
    /// their plural forms. A habit keeps the English plural name of the unit, such as "times";
    /// any other unit is a custom unit, shown as typed.
    static let presetUnits = ["times", "minutes", "hours", "ml", "glasses", "bottles", "pages", "steps"]

    /// The summary of an active habit: its days, its daily goal with its unit and its weekly
    /// quota, such as "Tue, Sat · 1 time · 2 of 2 a week".
    func line(for goals: HabitGoals, unit: String, firstWeekday: Weekday) -> String {
        [
            days(goals.weekdays, firstWeekday: firstWeekday),
            amount(goals.dailyGoal, unit: unit),
            quota(goals.weeklyQuota, of: goals.weekdays.count),
        ].joined(separator: " · ")
    }

    /// The days of a schedule: "Every day" for all seven, "Weekdays" for Monday to Friday,
    /// and otherwise the short names of the days in the order of the week, such as
    /// "Tue, Sat".
    func days(_ weekdays: Set<Weekday>, firstWeekday: Weekday) -> String {
        if weekdays.count == Weekday.allCases.count {
            return String(localized: "Every day", bundle: bundle, locale: locale,
                          comment: "The days of a habit scheduled on all seven days of the week.")
        }
        if weekdays == Self.workdays {
            return String(localized: "Weekdays", bundle: bundle, locale: locale,
                          comment: "The days of a habit scheduled from Monday to Friday.")
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let names = calendar.shortStandaloneWeekdaySymbols
        return Self.week(startingOn: firstWeekday)
            .filter(weekdays.contains)
            .map { capitalized(names[$0.rawValue - 1]) }
            .joined(separator: ", ")
    }

    /// A value with its unit, such as "1 time", "2,000 ml" or "30 minutes". A preset unit
    /// takes the plural form the number needs; a custom unit is shown as typed.
    func amount(_ value: Int, unit: String) -> String {
        switch unit {
        case "times":
            String(localized: "\(value) times", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit times, such as \"2 times\".")
        case "minutes":
            String(localized: "\(value) minutes", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit minutes, such as \"30 minutes\".")
        case "hours":
            String(localized: "\(value) hours", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit hours, such as \"2 hours\".")
        case "ml":
            String(localized: "\(value) ml", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit millilitres, such as \"2,000 ml\".")
        case "glasses":
            String(localized: "\(value) glasses", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit glasses, such as \"8 glasses\".")
        case "bottles":
            String(localized: "\(value) bottles", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit bottles, such as \"2 bottles\".")
        case "pages":
            String(localized: "\(value) pages", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit pages, such as \"20 pages\".")
        case "steps":
            String(localized: "\(value) steps", bundle: bundle, locale: locale,
                   comment: "A value in the preset unit steps, such as \"8,000 steps\".")
        default:
            "\(value.formatted(.number.locale(locale))) \(unit)"
        }
    }

    /// The weekly quota out of the scheduled days, such as "6 of 7 a week".
    func quota(_ quota: Int, of days: Int) -> String {
        String(localized: "\(quota) of \(days) a week", bundle: bundle, locale: locale,
               comment: "A habit's weekly quota: the done days the week asks for, of the days it is scheduled on.")
    }

    /// The daily goal of an archived habit, such as "20 minutes a day".
    func dailyGoal(_ goals: HabitGoals, unit: String) -> String {
        let amount = amount(goals.dailyGoal, unit: unit)
        return String(localized: "\(amount) a day", bundle: bundle, locale: locale,
                      comment: "The daily goal of an archived habit with its unit, such as \"20 minutes a day\".")
    }

    /// The day a habit was archived: its month and day, such as "Archived Nov 30", with the
    /// year when it is not the year of `now`, such as "Archived Nov 30, 2025".
    func archived(on moment: Date, now: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: timeZone)
            .month(.abbreviated).day()
        if calendar.component(.year, from: moment) != calendar.component(.year, from: now) {
            style = style.year()
        }
        let date = moment.formatted(style)
        return String(localized: "Archived \(date)", bundle: bundle, locale: locale,
                      comment: "The day a habit was archived, such as \"Archived Nov 30\".")
    }

    // MARK: - The habit editor

    /// The name of a unit for any amount, such as "times" or "minutes", as the editor's Unit
    /// row and Unit page show it. A custom unit is shown as typed.
    func unitName(_ unit: String) -> String {
        switch unit {
        case "times":
            String(localized: "times", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit times, for any amount, as the habit editor lists it.")
        case "minutes":
            String(localized: "minutes", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit minutes, for any amount, as the habit editor lists it.")
        case "hours":
            String(localized: "hours", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit hours, for any amount, as the habit editor lists it.")
        case "ml":
            String(localized: "ml", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit millilitres, for any amount, as the habit editor lists it.")
        case "glasses":
            String(localized: "glasses", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit glasses, for any amount, as the habit editor lists it.")
        case "bottles":
            String(localized: "bottles", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit bottles, for any amount, as the habit editor lists it.")
        case "pages":
            String(localized: "pages", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit pages, for any amount, as the habit editor lists it.")
        case "steps":
            String(localized: "steps", bundle: bundle, locale: locale,
                   comment: "The name of the preset unit steps, for any amount, as the habit editor lists it.")
        default:
            unit
        }
    }

    /// The amount one tap adds, such as "+1 time" or "+250 ml".
    func step(_ step: Int, unit: String) -> String {
        "+" + amount(step, unit: unit)
    }

    /// The selected days, as the editor's Days row sums them up: "Every day" for all seven,
    /// "Weekdays" for Monday to Friday, and otherwise their count, such as "3 days".
    func selectedDays(_ weekdays: Set<Weekday>) -> String {
        if weekdays.count == Weekday.allCases.count || weekdays == Self.workdays {
            return days(weekdays, firstWeekday: .monday)
        }
        return String(localized: "\(weekdays.count) days", bundle: bundle, locale: locale,
                      comment: "The number of weekdays a habit is scheduled on, such as \"3 days\".")
    }

    /// The weekly quota out of the selected days, as the editor's stepper shows it, such as
    /// "6 of 7".
    func quotaValue(_ quota: Int, of days: Int) -> String {
        String(localized: "\(quota) of \(days)", bundle: bundle, locale: locale,
               comment: "The weekly quota in the habit editor's stepper: the done days the week asks for, of the selected days.")
    }

    /// The note under the monthly goal, such as "Suggested from the weekly quota: 26 of 31 days."
    ///
    /// - Parameters:
    ///   - suggested: The monthly goal the weekly quota suggests.
    ///   - monthDays: The number of days in the month.
    func suggestedNote(_ suggested: Int, monthDays: Int) -> String {
        String(localized: "Suggested from the weekly quota: \(suggested) of \(monthDays) days.",
               bundle: bundle, locale: locale,
               comment: "The note under the monthly goal: the goal the weekly quota suggests, of the days in the month.")
    }

    /// The note under the goal while the step wheel is open, such as "Each + on Day adds this
    /// amount: from 1 to the daily goal (2,000 ml)."
    func stepNote(dailyGoal: Int, unit: String) -> String {
        let goal = amount(dailyGoal, unit: unit)
        return String(localized: "Each + on Day adds this amount: from 1 to the daily goal (\(goal)).",
                      bundle: bundle, locale: locale,
                      comment: "The note under the goal while the step per tap wheel is open. The value is the daily goal with its unit.")
    }

    /// The one-letter label of a weekday's chip, such as "M" for Monday.
    func weekdayLetter(_ weekday: Weekday) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.veryShortStandaloneWeekdaySymbols[weekday.rawValue - 1].uppercased(with: locale)
    }

    /// The full name of a weekday, such as "Monday", which VoiceOver reads for its chip.
    func weekdayName(_ weekday: Weekday) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return capitalized(calendar.standaloneWeekdaySymbols[weekday.rawValue - 1])
    }

    /// Monday to Friday.
    private static let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]

    /// The seven days of the week, from `first`.
    static func week(startingOn first: Weekday) -> [Weekday] {
        (0..<7).map { Weekday(rawValue: (first.rawValue - 1 + $0) % 7 + 1)! }
    }

    private func capitalized(_ text: String) -> String {
        guard let first = text.first else { return text }
        return String(first).uppercased(with: locale) + text.dropFirst()
    }
}
