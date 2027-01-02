// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation

/// How the Day page writes the date, the day's summary and each habit's value, unit and week.
///
/// Each text is in the language of `bundle`, and its numbers and dates follow `locale`. The app
/// passes its own bundle and the locale it runs in; a test passes another language.
struct DayText {
    var locale: Locale = .current
    var bundle: Bundle = .main

    /// The page's title: the weekday, the month and the day of `day`, such as
    /// "Thursday, December 24", with its first letter in upper case in every language.
    func title(of day: Day) -> String {
        let text = date(of: day).formatted(dateStyle.weekday(.wide).month(.wide).day())
        guard let first = text.first else { return text }
        return String(first).uppercased(with: locale) + text.dropFirst()
    }

    /// The full name of the weekday of `day`, such as "Saturday", as a sentence uses it.
    func weekday(of day: Day) -> String {
        date(of: day).formatted(dateStyle.weekday(.wide))
    }

    /// The done habits of the day against the scheduled ones, such as "Done today: 3 of 6".
    func summary(done: Int, of scheduled: Int) -> String {
        String(localized: "Done today: \(done) of \(scheduled)", bundle: bundle, locale: locale,
               comment: "The summary under the date on Day: the habits done today, of the habits scheduled today.")
    }

    /// The day's value against the daily goal, such as "750 / 2,000", with the number grouping
    /// of `locale`.
    func amount(_ value: Int, of goal: Int) -> String {
        "\(number(value)) / \(number(goal))"
    }

    /// The done days of the week against the weekly quota, such as "Week 3 of 6".
    func week(_ progress: HabitProgress) -> String {
        String(localized: "Week \(progress.done) of \(progress.target)", bundle: bundle, locale: locale,
               comment: "A habit's progress this week on Day: the done days of this week, of the weekly quota.")
    }

    /// The unit under the value on a habit's card, in the form the daily goal takes, such as
    /// "time" for a goal of 1 and "times" for 2. Minutes and hours are short ("min", "h"), and
    /// millilitres take one form. A custom unit is shown as typed.
    ///
    /// A plural form needs its number in a string of the app's strings, so the other preset
    /// units take the value with its unit that the Habits page writes, such as "2 times", and
    /// leave out everything in front of the unit's first letter. That is the number with every
    /// grouping mark of `locale`, such as the apostrophe in "8’000 steps", and the space after it.
    func unit(_ unit: String, goal: Int) -> String {
        switch unit {
        case "minutes":
            String(localized: "Day unit minutes", defaultValue: "min", bundle: bundle, locale: locale,
                   comment: "The unit minutes on a Day card, short and without the number, such as in \"10 / 30 min\".")
        case "hours":
            String(localized: "Day unit hours", defaultValue: "h", bundle: bundle, locale: locale,
                   comment: "The unit hours on a Day card, short and without the number, such as in \"1 / 2 h\".")
        case "ml":
            summary.unitName(unit)
        case _ where HabitSummary.presetUnits.contains(unit):
            String(summary.amount(goal, unit: unit).drop { !$0.isLetter })
        default:
            unit
        }
    }

    private var summary: HabitSummary {
        HabitSummary(locale: locale, bundle: bundle)
    }

    private func number(_ value: Int) -> String {
        value.formatted(.number.locale(locale))
    }

    /// Noon of `day` in the gregorian calendar of the current time zone, the moment its date is
    /// written for.
    private func date(of day: Day) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let noon = DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)
        return calendar.date(from: noon) ?? Date()
    }

    private var dateStyle: Date.FormatStyle {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .current)
    }
}
