// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation

/// How a habit's history page writes its days, its entries and its progress, and how the sheet
/// that marks a past day writes its title, its calendar and its notes.
///
/// Each text is in the language of `bundle`. Numbers, day and month names, dates and times
/// follow `locale`, and times are read in `timeZone`. A time takes the locale's clock, 12-hour
/// or 24-hour. The app passes its own bundle, the locale it runs in and the device's time zone;
/// a test passes others.
struct HistoryText {
    var locale: Locale = .current
    var bundle: Bundle = .main
    var timeZone: TimeZone = .current

    private var summary: HabitSummary { HabitSummary(locale: locale, bundle: bundle) }

    // MARK: - Progress

    /// The name of the month a progress card counts, such as "December".
    func monthName(_ month: Month) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return capitalized(calendar.standaloneMonthSymbols[month.month - 1])
    }

    /// Done days against a target, such as "19 of 26".
    func progress(_ progress: HabitProgress) -> String {
        String(localized: "\(progress.done) of \(progress.target)", bundle: bundle, locale: locale,
               comment: "One number of another, such as \"6 of 7\": a weekly quota of the selected days, or the done days of a week or a month against its goal.")
    }

    // MARK: - Days

    /// The title of a day: "Today, Thu, Dec 24" for today, and otherwise the day alone, such
    /// as "Wed, Dec 23". A day in another year than today also shows its year.
    func dayTitle(_ day: Day, today: Day) -> String {
        var style = dayStyle.weekday(.abbreviated).month(.abbreviated).day()
        if day.year != today.year {
            style = style.year()
        }
        let date = Self.noon(of: day).formatted(style)
        guard day == today else { return date }
        return String(localized: "Today, \(date)", bundle: bundle, locale: locale,
                      comment: "The title of today in a habit's history, such as \"Today, Thu, Dec 24\".")
    }

    /// A day's value against the daily goal in force that day, with the goal's unit, such as
    /// "1 / 2 times".
    func total(_ value: Int, of dailyGoal: Int, unit: String) -> String {
        let goal = summary.amount(dailyGoal, unit: unit)
        return String(localized: "\(value) / \(goal)", bundle: bundle, locale: locale,
                      comment: "A day's value against its daily goal with the goal's unit, such as \"1 / 2 times\".")
    }

    /// What VoiceOver reads for a day's value: "1 of 2 times", and "2 of 2 times, done" for a
    /// done day.
    func spokenTotal(_ value: Int, of dailyGoal: Int, unit: String, isDone: Bool) -> String {
        let goal = summary.amount(dailyGoal, unit: unit)
        let total = String(localized: "\(value) of \(goal)", bundle: bundle, locale: locale,
                           comment: "What VoiceOver reads for a day's value against its daily goal, such as \"1 of 2 times\".")
        guard isDone else { return total }
        return String(localized: "\(total), done", bundle: bundle, locale: locale,
                      comment: "What VoiceOver reads for the value of a done day, such as \"2 of 2 times, done\".")
    }

    // MARK: - Entries

    /// The signed amount an entry adds, with its unit, such as "+1 time" or "−1 time". The
    /// minus is the minus sign, not a hyphen.
    func amount(_ delta: Int, unit: String) -> String {
        (delta < 0 ? "\u{2212}" : "+") + summary.amount(abs(delta), unit: unit)
    }

    /// The time of day of a moment, such as "07:45", or "07:45 AM" with a 12-hour clock.
    func time(of moment: Date) -> String {
        moment.formatted(timeStyle)
    }

    /// When a backfilled entry was written, such as "Entered Wed, Dec 23 at 08:15". A moment in
    /// another year than `now` also shows its year.
    func entered(at moment: Date, now: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: timeZone)
            .weekday(.abbreviated).month(.abbreviated).day()
        if calendar.component(.year, from: moment) != calendar.component(.year, from: now) {
            style = style.year()
        }
        let date = moment.formatted(style)
        let time = time(of: moment)
        return String(localized: "Entered \(date) at \(time)", bundle: bundle, locale: locale,
                      comment: "When a backfilled entry was written, such as \"Entered Wed, Dec 23 at 08:15\".")
    }

    // MARK: - Marking a past day

    /// The title of the sheet that marks a past day. It has a key of its own, because the button
    /// that opens the sheet reads the same in English and longer in Ukrainian, where the title
    /// has little room between Cancel and Save.
    var markPastDayTitle: String {
        String(localized: "markPastDay.title", defaultValue: "Mark a past day", bundle: bundle, locale: locale,
               comment: "The title of the sheet that records a value for a past day. Keep it short: it stands between Cancel and Save.")
    }

    /// The title of the calendar's month, such as "December 2026".
    func monthTitle(_ month: Month) -> String {
        capitalized(Self.noon(of: month.firstDay).formatted(dayStyle.month(.wide).year()))
    }

    /// The full date of a day, such as "Monday, December 21, 2026", which VoiceOver reads for a
    /// day of the calendar.
    func spokenDay(_ day: Day) -> String {
        Self.noon(of: day).formatted(dayStyle.weekday(.wide).month(.wide).day().year())
    }

    /// The note on an amount for `day`, such as "Counts toward the goal that was in force on
    /// Mon, Dec 21 (2 times). The entry keeps the date and time you enter it."
    func markNote(for day: Day, today: Day, dailyGoal: Int, unit: String) -> String {
        let date = dayTitle(day, today: today)
        let goal = summary.amount(dailyGoal, unit: unit)
        return String(localized: "Counts toward the goal that was in force on \(date) (\(goal)). The entry keeps the date and time you enter it.",
                      bundle: bundle, locale: locale,
                      comment: "The note in the sheet that records a past day. The values are the chosen day, such as \"Mon, Dec 21\", and its daily goal, such as \"2 times\".")
    }

    /// The note on a day that is already done, such as "Already done: Tue, Dec 22 has 2 of 2
    /// times. Pick another day to add a step."
    func alreadyDoneNote(for day: Day, today: Day, value: Int, dailyGoal: Int, unit: String) -> String {
        let date = dayTitle(day, today: today)
        let total = spokenTotal(value, of: dailyGoal, unit: unit, isDone: false)
        return String(localized: "Already done: \(date) has \(total). Pick another day to add a step.",
                      bundle: bundle, locale: locale,
                      comment: "The note in the sheet that records a past day, for a day already done. The values are the day, such as \"Tue, Dec 22\", and its value of the goal, such as \"2 of 2 times\".")
    }

    /// The legend under the calendar: what a dot means, and which days cannot be marked.
    ///
    /// - Parameter hasClosedPastDay: Whether the month shown has a day before today that cannot
    ///   be chosen.
    func calendarLegend(hasClosedPastDay: Bool) -> String {
        if hasClosedPastDay {
            return String(localized: "Done. Grey days can’t be marked.", bundle: bundle, locale: locale,
                          comment: "The legend under the calendar of past days, after a dot that marks a done day. Days that cannot be chosen are grey.")
        }
        return String(localized: "Done. Days from today on can’t be marked.", bundle: bundle, locale: locale,
                      comment: "The legend under the calendar of past days, after a dot that marks a done day, when only today and later days cannot be chosen.")
    }

    // MARK: - Formats

    /// Dates of days: a `Day` has no time zone, so it is written as noon in UTC and read back
    /// in UTC.
    private var dayStyle: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: Self.utcCalendar, timeZone: .gmt)
    }

    /// Two-digit hours and minutes, with AM or PM where the locale's clock has them.
    private var timeStyle: Date.FormatStyle {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return Date.FormatStyle(locale: locale, calendar: calendar, timeZone: timeZone)
            .hour(.twoDigits(amPM: .abbreviated)).minute(.twoDigits)
    }

    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private static func noon(of day: Day) -> Date {
        let components = DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)
        return utcCalendar.date(from: components) ?? .distantPast
    }

    private func capitalized(_ text: String) -> String {
        guard let first = text.first else { return text }
        return String(first).uppercased(with: locale) + text.dropFirst()
    }
}
