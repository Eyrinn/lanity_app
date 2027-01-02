// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core

/// What the "Mark a past day" sheet holds: the chosen day, the amount to record for it and the
/// month its calendar shows, with the rules that keep them valid.
///
/// A day can be chosen when it is before today and the habit was scheduled on it by the goals in
/// force that day, which no day before the habit's first day is. The form opens on the latest
/// such day that is not done, or on the latest such day when all of them are done.
///
/// The amount runs from one step up to what remains to the chosen day's goal, and starts at what
/// remains. When less than a step remains, what remains is the only amount. A day that is
/// already done takes no amount.
struct PastDayForm: Equatable, Sendable {
    /// The chosen day.
    private(set) var day: Day
    /// The amount to record for the chosen day. For a day already done, the day's value.
    private(set) var amount: Int
    /// The month the calendar shows.
    private(set) var month: Month

    private let history: HabitHistory
    private let today: Day
    /// The habit's first day.
    private let firstDay: Day

    /// The form for `history` on `today`, or nil when the habit has no past day to choose, as on
    /// the day it is created.
    init?(history: HabitHistory, today: Day) {
        let days = Self.days(of: history, before: today)
        guard let firstDay = history.firstDay,
              let day = days.first(where: { !history.isDone($0) }) ?? days.first(where: { _ in true })
        else { return nil }
        self.history = history
        self.today = today
        self.firstDay = firstDay
        self.day = day
        amount = 0
        month = day.calendarMonth
        amount = amountRange.upperBound
    }

    /// Whether the habit has a past day to choose.
    static func hasDay(in history: HabitHistory, today: Day) -> Bool {
        days(of: history, before: today).contains { _ in true }
    }

    /// The days before `today` the habit was scheduled on, the latest first. They are worked out
    /// one by one as they are read, because a habit can have years of them.
    private static func days(of history: HabitHistory, before today: Day) -> some Sequence<Day> {
        let first = history.firstDay ?? today
        return stride(from: today.ordinal - 1, through: first.ordinal, by: -1)
            .lazy
            .map(Day.init(ordinal:))
            .filter { history.isScheduled(on: $0) }
    }

    // MARK: - The day

    /// Whether `day` can be chosen: it is before today and the habit was scheduled on it.
    func canChoose(_ day: Day) -> Bool {
        day < today && history.isScheduled(on: day)
    }

    /// Chooses `day`, shows its month and sets the amount to what remains to its goal. A day
    /// that cannot be chosen changes nothing.
    mutating func choose(_ day: Day) {
        guard canChoose(day) else { return }
        self.day = day
        month = day.calendarMonth
        amount = amountRange.upperBound
    }

    /// Whether the habit is done on `day`.
    func isDone(_ day: Day) -> Bool { history.isDone(day) }

    /// Whether the chosen day is already done, so there is nothing left to record for it.
    var isAlreadyDone: Bool { history.isDone(day) }

    /// The chosen day's value, as the history shows it.
    var value: Int { history.value(on: day) }

    /// The daily goal in force on the chosen day.
    var dailyGoal: Int { history.rule(on: day)?.goals.dailyGoal ?? 0 }

    // MARK: - The amount

    /// The step in force on the chosen day.
    var step: Int { history.rule(on: day)?.goals.step ?? 1 }

    /// The lowest and the highest amount for the chosen day: from one step, or what remains to
    /// its goal when that is less, up to what remains. For a day already done, only its value.
    var amountRange: ClosedRange<Int> {
        guard !isAlreadyDone else { return value...value }
        let remaining = dailyGoal - history.storedValue(on: day)
        return min(step, remaining)...remaining
    }

    /// Sets the amount, moved into `amountRange`.
    mutating func setAmount(_ value: Int) {
        amount = min(max(value, amountRange.lowerBound), amountRange.upperBound)
    }

    // MARK: - The calendar

    /// Whether the calendar can show an earlier month: not before the month of the first day.
    var canShowPreviousMonth: Bool { month > firstDay.calendarMonth }

    /// Whether the calendar can show a later month: not after the month of yesterday.
    var canShowNextMonth: Bool { month < today.adding(days: -1).calendarMonth }

    /// Shows the month before the one shown, when there is one to show.
    mutating func showPreviousMonth() {
        guard canShowPreviousMonth else { return }
        month = month.firstDay.adding(days: -1).calendarMonth
    }

    /// Shows the month after the one shown, when there is one to show.
    mutating func showNextMonth() {
        guard canShowNextMonth else { return }
        month = month.lastDay.adding(days: 1).calendarMonth
    }

    /// The weeks of the month shown, each of seven days from `firstWeekday`. A place before the
    /// month's first day or after its last one is nil.
    func weeks(startingOn firstWeekday: Weekday) -> [[Day?]] {
        let leading = (month.firstDay.weekday.rawValue - firstWeekday.rawValue + 7) % 7
        var places = [Day?](repeating: nil, count: leading) + month.days
        places += [Day?](repeating: nil, count: (7 - places.count % 7) % 7)
        return stride(from: 0, to: places.count, by: 7).map { Array(places[$0..<$0 + 7]) }
    }

    /// Whether the month shown has a day before today that cannot be chosen: a day before the
    /// habit's first day, or one it was not scheduled on.
    var hasClosedPastDay: Bool {
        month.days.contains { $0 < today && !canChoose($0) }
    }
}
