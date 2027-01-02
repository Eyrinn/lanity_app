// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation

/// What the habit editor holds while the user changes a habit, and the rules that keep its
/// values valid as they change.
///
/// Every value stays in its range: the daily goal from 1 to 9999, the step from 1 to the daily
/// goal, at least one weekday, the weekly quota from 1 to the number of weekdays, and the
/// monthly goal from 1 to the scheduled days of the editor's month, and from 0 to 10 reminder
/// times, each once and in order. A change that would take a value out of its range moves the
/// values that depend on it instead: a lower daily goal lowers the step, fewer weekdays lower
/// the weekly quota, and a reminder time set to one the habit already has becomes that time.
struct HabitForm: Equatable {
    /// The most characters a name has.
    static let nameLimit = 40
    /// The most characters a custom unit has.
    static let customUnitLimit = 12
    /// The lowest and the highest daily goal.
    static let dailyGoalRange = 1...9999
    /// The emoji of a new habit.
    static let defaultEmoji = "🙂"
    /// The unit of a new habit.
    static let defaultUnit = "times"
    /// The reminder time of a new habit: 09:00.
    static let defaultReminder = ReminderTime(hour: 9, minute: 0)!

    /// The habit's emoji: one emoji character.
    private(set) var emoji = Self.defaultEmoji
    /// The name as typed, at most `nameLimit` characters. The habit is saved with it trimmed.
    var name = "" {
        didSet {
            if name.count > Self.nameLimit {
                name = String(name.prefix(Self.nameLimit))
            }
        }
    }
    /// The unit the habit is saved with: the stored name of a preset unit, or a custom unit as
    /// typed and trimmed.
    private(set) var unit = Self.defaultUnit
    /// Whether the user chose a custom unit rather than a preset one.
    private(set) var isCustomUnit = false
    /// The custom unit as typed, at most `customUnitLimit` characters.
    private(set) var customUnit = ""
    /// The unit the habit had when the user chose Custom. The habit has it again while the
    /// custom unit's trimmed text is empty.
    private var unitBeforeCustom = Self.defaultUnit
    private(set) var dailyGoal = 1
    private(set) var step = 1
    private(set) var weekdays = Set(Weekday.allCases)
    private(set) var weeklyQuota = Weekday.allCases.count
    /// The monthly goal the user set, or nil to use the suggested one.
    private(set) var monthlyGoal: Int?
    /// Whether the habit reminds the user. Off, the habit keeps its reminder times and is
    /// muted. Turned on for a habit with no reminder time, it gives the habit one, 09:00.
    var remindersEnabled = true {
        didSet {
            if remindersEnabled && !oldValue && reminders.isEmpty {
                reminders = [Self.defaultReminder]
            }
        }
    }
    /// The reminder times, earliest first, each once, at most `ReminderTime.maxPerHabit`.
    private(set) var reminders = [Self.defaultReminder]
    /// The month the monthly goal is shown and bounded for: the month of today.
    let month: Month

    /// The values of a new habit: 🙂, the unit times, a daily goal and a step of 1, every day,
    /// a weekly quota of 7, the suggested monthly goal, and reminders on at 09:00.
    init(month: Month) {
        self.month = month
    }

    /// The values of an existing habit: its name, emoji, unit, reminder switch and reminder
    /// times, and the goals in force on `today`.
    init(editing snapshot: HabitSnapshot, today: Day) {
        month = today.calendarMonth
        emoji = snapshot.habit.emoji
        name = snapshot.habit.name
        unit = snapshot.habit.unit
        remindersEnabled = snapshot.habit.remindersEnabled
        reminders = snapshot.reminders
        unitBeforeCustom = snapshot.habit.unit
        isCustomUnit = !HabitSummary.presetUnits.contains(snapshot.habit.unit)
        customUnit = isCustomUnit ? String(snapshot.habit.unit.prefix(Self.customUnitLimit)) : ""
        if let goals = snapshot.history.rule(on: today)?.goals ?? snapshot.history.rules.last?.goals {
            dailyGoal = goals.dailyGoal
            step = goals.step
            weekdays = goals.weekdays
            weeklyQuota = goals.weeklyQuota
            monthlyGoal = goals.monthlyGoal
        }
    }

    // MARK: - Name and emoji

    /// The name without spaces and line breaks at either end.
    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether the habit can be saved: its trimmed name is not empty.
    var canSave: Bool { !trimmedName.isEmpty }

    /// Takes the last emoji character in `text` as the habit's emoji. Text with no emoji in it
    /// changes nothing.
    mutating func chooseEmoji(from text: String) {
        if let last = text.last(where: Self.isEmoji) {
            emoji = String(last)
        }
    }

    /// Whether `character` is one emoji, such as 💧, 👍🏽 or 1️⃣. A digit, a letter or a symbol
    /// that shows as text by default, such as ☺ with no variation selector, is not.
    static func isEmoji(_ character: Character) -> Bool {
        let scalars = character.unicodeScalars
        guard let first = scalars.first else { return false }
        if first.properties.isEmojiPresentation { return true }
        return first.properties.isEmoji && scalars.count > 1
    }

    // MARK: - Unit

    /// Chooses the preset unit with the stored name `preset`, such as "minutes".
    mutating func choosePreset(_ preset: String) {
        unit = preset
        isCustomUnit = false
    }

    /// Chooses a custom unit. The custom unit typed before, if any, becomes the unit again.
    mutating func chooseCustomUnit() {
        if !isCustomUnit {
            unitBeforeCustom = unit
        }
        isCustomUnit = true
        setCustomUnit(customUnit)
    }

    /// Sets the custom unit to `text`, cut at `customUnitLimit` characters. While the trimmed
    /// text is empty, the habit has the unit it had when the user chose Custom, however the
    /// text became empty.
    mutating func setCustomUnit(_ text: String) {
        customUnit = String(text.prefix(Self.customUnitLimit))
        guard isCustomUnit else { return }
        let trimmed = customUnit.trimmingCharacters(in: .whitespacesAndNewlines)
        unit = trimmed.isEmpty ? unitBeforeCustom : trimmed
    }

    // MARK: - Goal

    /// Sets the daily goal, moved into 1 to 9999. A step above the new goal drops to it.
    mutating func setDailyGoal(_ value: Int) {
        dailyGoal = min(max(value, Self.dailyGoalRange.lowerBound), Self.dailyGoalRange.upperBound)
        step = min(step, dailyGoal)
    }

    /// The lowest and the highest step: from 1 to the daily goal.
    var stepRange: ClosedRange<Int> { 1...dailyGoal }

    /// Sets the amount one tap adds, moved into 1 to the daily goal.
    mutating func setStep(_ value: Int) {
        step = min(max(value, 1), dailyGoal)
    }

    // MARK: - Schedule

    /// Selects `weekday` when it is not selected, and clears it when it is. The last selected
    /// weekday stays selected. A weekly quota above the new number of weekdays drops to it.
    mutating func toggle(_ weekday: Weekday) {
        if weekdays.contains(weekday) {
            guard weekdays.count > 1 else { return }
            weekdays.remove(weekday)
        } else {
            weekdays.insert(weekday)
        }
        weeklyQuota = min(weeklyQuota, weekdays.count)
    }

    /// Whether `weekday` is the only selected weekday, which cannot be cleared.
    func isLastSelected(_ weekday: Weekday) -> Bool {
        weekdays == [weekday]
    }

    /// The lowest and the highest weekly quota: from 1 to the number of selected weekdays.
    var weeklyQuotaRange: ClosedRange<Int> { 1...weekdays.count }

    /// Sets the weekly quota, moved into 1 to the number of selected weekdays.
    mutating func setWeeklyQuota(_ value: Int) {
        weeklyQuota = min(max(value, 1), weekdays.count)
    }

    /// The number of days in the editor's month the habit is scheduled on.
    var scheduledDayCount: Int { goals.scheduledDayCount(in: month) }

    /// The monthly goal the weekly quota suggests for the editor's month.
    var suggestedMonthlyGoal: Int { goals.suggestedMonthlyGoal(in: month) }

    /// The monthly goal the editor shows: the goal the user set, capped at the month's
    /// scheduled days, or the suggested goal.
    var monthlyGoalValue: Int { goals.monthlyGoal(in: month) }

    /// The lowest and the highest monthly goal: from 1 to the month's scheduled days.
    var monthlyGoalRange: ClosedRange<Int> { 1...max(1, scheduledDayCount) }

    /// Whether the monthly goal follows the suggested one. It stops following once the user
    /// sets it, until `useSuggestedMonthlyGoal()`.
    var followsSuggestedMonthlyGoal: Bool { monthlyGoal == nil }

    /// Sets the monthly goal by hand, moved into 1 to the month's scheduled days. It keeps
    /// that value when the weekdays or the weekly quota change, capped at the scheduled days
    /// of the month.
    mutating func setMonthlyGoal(_ value: Int) {
        monthlyGoal = min(max(value, monthlyGoalRange.lowerBound), monthlyGoalRange.upperBound)
    }

    /// Makes the monthly goal follow the suggested one again.
    mutating func useSuggestedMonthlyGoal() {
        monthlyGoal = nil
    }

    // MARK: - Reminders

    /// Whether another reminder time can be added: the habit has fewer than
    /// `ReminderTime.maxPerHabit`.
    var canAddReminder: Bool { reminders.count < ReminderTime.maxPerHabit }

    /// The time "Add time" proposes: one hour after the latest time, or else the first full
    /// hour after it that the habit does not have, going past midnight to the morning. A habit
    /// with no time gets 09:00. Nil when the habit has `ReminderTime.maxPerHabit` times.
    var nextReminder: ReminderTime? {
        guard canAddReminder else { return nil }
        guard let last = reminders.last else { return Self.defaultReminder }
        if let hourLater = ReminderTime(minuteOfDay: last.minuteOfDay + 60) {
            return hourLater
        }
        return (1...24)
            .compactMap { ReminderTime(hour: (last.hour + $0) % 24, minute: 0) }
            .first { !reminders.contains($0) }
    }

    /// Adds the time `nextReminder` proposes. Does nothing when the habit has
    /// `ReminderTime.maxPerHabit` times.
    mutating func addReminder() {
        guard let next = nextReminder else { return }
        reminders = (reminders + [next]).sorted()
    }

    /// Whether the time `time` can be removed. While the switch is on, the last time stays, so a
    /// habit that reminds the user always has a time to remind at.
    func canRemoveReminder(_ time: ReminderTime) -> Bool {
        reminders.contains(time) && (!remindersEnabled || reminders.count > 1)
    }

    /// Removes the time `time`, unless it is the last time while the switch is on.
    mutating func removeReminder(_ time: ReminderTime) {
        guard canRemoveReminder(time) else { return }
        reminders.removeAll { $0 == time }
    }

    /// Changes the time `old` to `new`. A time the habit already has stays once, so the two
    /// become one. The times stay in order.
    mutating func changeReminder(_ old: ReminderTime, to new: ReminderTime) {
        guard let index = reminders.firstIndex(of: old) else { return }
        reminders[index] = new
        reminders = Set(reminders).sorted()
    }

    // MARK: - Saving

    /// The goals the form holds.
    var goals: HabitGoals {
        // The form keeps every value in its range, so these goals are always valid.
        try! HabitGoals(dailyGoal: dailyGoal, step: step, weekdays: weekdays,
                        weeklyQuota: weeklyQuota, monthlyGoal: monthlyGoal)
    }

    /// The draft to save: the trimmed name, the emoji, the unit, the goals, the reminder switch
    /// and the reminder times.
    func draft() throws -> HabitDraft {
        try HabitDraft(name: trimmedName, emoji: emoji, unit: unit, goals: goals,
                       remindersEnabled: remindersEnabled, reminders: reminders)
    }

    /// Whether saving this form would save other values than `other`: another trimmed name,
    /// emoji, unit, goals, reminder switch or reminder times.
    func differs(from other: HabitForm) -> Bool {
        trimmedName != other.trimmedName || emoji != other.emoji || unit != other.unit
            || goals != other.goals || remindersEnabled != other.remindersEnabled
            || reminders != other.reminders
    }
}
