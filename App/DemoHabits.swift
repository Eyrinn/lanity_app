// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

#if DEBUG
import Core
import Foundation

/// Invented habits for the demo seeds of a Debug build: the active and archived habits of
/// `samples`, each with the reminders its sample gives. The first active habit has a history of
/// `firstHabitHistoryDays` days, and every other active habit one of `historyDays` days. None of
/// it is anybody's real data.
///
/// Past values are written as the taps a person would make that day, at times of that day, so a
/// habit's history reads like a real one. The first habit's history ends as a history page is
/// designed: a day short of its goal, a day with a backfilled entry, and a day with nothing
/// recorded. The first archived habit's last days before it was archived are filled the same
/// way.
///
/// A variant changes the demo to show one designed state: on Day, every habit done today, no
/// habit scheduled on a weekend, or a long name and a long value; on a history page, a corrected
/// day or a long name.
///
/// The names are in the app's language, so the demo shows the page as a person who speaks it
/// would see it.
enum DemoHabits {
    /// Which state of the demo habits to add.
    enum Variant: Sendable {
        /// The demo habits as they are: some of today's goals are reached, some are not.
        case demo
        /// The demo habits, with today's value of the first habit corrected down after two taps.
        case demoCorrection
        /// The demo habits, with a name of 40 characters for the first habit.
        case demoLongName
        /// Today's goal of every habit scheduled today is reached.
        case allDone
        /// Every active habit is scheduled from Monday to Friday only.
        case freeDay
        /// The first habit has a 40-character name, and Water has 1,250 of its 2,000 ml today.
        case longText

        /// The variant a seed asks for, or nil for the empty seed.
        init?(_ seed: LaunchOptions.Seed) {
            switch seed {
            case .empty: return nil
            case .demo: self = .demo
            case .demoCorrection: self = .demoCorrection
            case .demoLongName: self = .demoLongName
            case .allDone: self = .allDone
            case .freeDay: self = .freeDay
            case .longText: self = .longText
            }
        }
    }

    private struct Sample {
        var name: String
        let emoji: String
        let unit: String
        let dailyGoal: Int
        var step = 1
        var weekdays = Set(Weekday.allCases)
        var weeklyQuota: Int?
        /// The value of each past scheduled day, from the oldest; the pattern repeats.
        var pastValues: [Int] = []
        /// The number of taps already recorded today.
        var tapsToday = 0
        /// The hours of its reminders.
        var reminderHours: [Int] = []
        /// The number of days before today the habit was archived, or nil for an active habit.
        /// It is less than `archivedHistoryDays`, so the habit is archived after it was created.
        var archivedDaysAgo: Int?
    }

    private static let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]

    private static var samples: [Sample] {
        [
            // The first habit's days are written by `addFirstHabitDays`, so it has no past values
            // and no taps today here.
            Sample(name: String(localized: "Teeth 2×", comment: "A demo habit's name."),
                   emoji: "🦷", unit: "times", dailyGoal: 2, weeklyQuota: 6,
                   reminderHours: [8, 21]),
            Sample(name: String(localized: "Water", comment: "A demo habit's name."),
                   emoji: "💧", unit: "ml", dailyGoal: 2000, step: 250, weeklyQuota: 5,
                   pastValues: [2000, 1500, 2000, 1750, 2000, 1000, 2000], tapsToday: 3,
                   reminderHours: [9, 11, 13, 15, 17, 19]),
            Sample(name: String(localized: "Wake up on time", comment: "A demo habit's name."),
                   emoji: "⏰", unit: "times", dailyGoal: 1, weekdays: workdays,
                   pastValues: [1, 1, 0, 1, 1], tapsToday: 1,
                   reminderHours: [7]),
            Sample(name: String(localized: "Reading", comment: "A demo habit's name."),
                   emoji: "📖", unit: "minutes", dailyGoal: 30, step: 10, weeklyQuota: 4,
                   pastValues: [30, 20, 30, 0, 30], tapsToday: 1,
                   reminderHours: [21]),
            Sample(name: String(localized: "Stretching", comment: "A demo habit's name."),
                   emoji: "🧘", unit: "minutes", dailyGoal: 10, step: 5, weeklyQuota: 5,
                   pastValues: [10, 10, 5, 10, 0], tapsToday: 2,
                   reminderHours: [8]),
            Sample(name: String(localized: "Vitamins", comment: "A demo habit's name."),
                   emoji: "💊", unit: "times", dailyGoal: 1, pastValues: [1], tapsToday: 1,
                   reminderHours: [21]),
            Sample(name: String(localized: "Run", comment: "A demo habit's name."),
                   emoji: "🏃", unit: "times", dailyGoal: 1, weekdays: [.tuesday, .saturday],
                   pastValues: [1, 0, 1],
                   reminderHours: [12, 18]),
            Sample(name: String(localized: "Guitar practice", comment: "A demo habit's name."),
                   emoji: "🎸", unit: "minutes", dailyGoal: 20, step: 10, archivedDaysAgo: 23),
            Sample(name: String(localized: "No sweets", comment: "A demo habit's name."),
                   emoji: "🍬", unit: "times", dailyGoal: 1, archivedDaysAgo: 72),
        ]
    }

    /// The number of past days each active habit but the first has a history for.
    static let historyDays = 14

    /// The number of past days the first habit has a history for: enough to fill this month's
    /// card on most days of the month.
    static let firstHabitHistoryDays = 30

    /// The number of days before today an archived habit was created.
    private static let archivedHistoryDays = 120

    private static let secondsPerDay: TimeInterval = 86_400

    /// A long name of 40 characters for the first habit.
    private static var longName: String {
        String(localized: "Drink a full glass of water after waking",
               comment: "A demo habit's name, 40 characters long, for the state with a long name.")
    }

    /// The samples as `variant` changes them.
    private static func samples(for variant: Variant) -> [Sample] {
        samples.enumerated().map { index, sample in
            var sample = sample
            guard sample.archivedDaysAgo == nil else { return sample }
            switch variant {
            case .demo, .demoCorrection:
                break
            case .demoLongName:
                if index == 0 {
                    sample.name = longName
                }
            case .allDone:
                sample.tapsToday = (sample.dailyGoal + sample.step - 1) / sample.step
            case .freeDay:
                sample.weekdays = workdays
                sample.weeklyQuota = sample.weeklyQuota.map { min($0, workdays.count) }
                sample.pastValues = sample.pastValues.isEmpty ? [sample.dailyGoal] : sample.pastValues
            case .longText:
                if index == 0 {
                    sample.name = longName
                }
                if sample.unit == "ml" {
                    sample.tapsToday = 5
                }
            }
            return sample
        }
    }

    /// Adds the habits to `store` in the order Habits lists them, as `variant` changes them. An
    /// active habit is created at `moment`. The goals of the first one take effect
    /// `firstHabitHistoryDays` days before `today`, and `addFirstHabitDays` writes its days, so
    /// its sample's `pastValues` and `tapsToday` are not read. The goals of every other active
    /// habit take effect `historyDays` days before `today`, and it gets a value on each past
    /// scheduled day and today's taps, as its sample gives them. An archived habit is created
    /// `archivedHistoryDays` days before `moment` and is archived the number of days before
    /// `moment` its sample gives; the first one has values on its last days.
    ///
    /// No entry is written later than `moment`.
    static func add(to store: any HabitStoring, today: Day, at moment: Date,
                    variant: Variant = .demo) async throws {
        var isFirstActive = true
        var isFirstArchived = true
        for sample in samples(for: variant) {
            let goals = try HabitGoals(dailyGoal: sample.dailyGoal, step: sample.step,
                                       weekdays: sample.weekdays, weeklyQuota: sample.weeklyQuota)
            let draft = try HabitDraft(name: sample.name, emoji: sample.emoji, unit: sample.unit,
                                       goals: goals, remindersEnabled: !sample.reminderHours.isEmpty,
                                       reminders: sample.reminderHours.compactMap {
                                           ReminderTime(hour: $0, minute: 0)
                                       })
            let clock = DemoClock(moment: moment)
            if let daysAgo = sample.archivedDaysAgo {
                let created = moment.addingTimeInterval(-secondsPerDay * Double(archivedHistoryDays))
                let id = try await store.createHabit(draft, on: today.adding(days: -archivedHistoryDays),
                                                     at: created)
                let archiveDay = today.adding(days: -daysAgo)
                if isFirstArchived {
                    try await addLastDays(of: id, draft: draft, before: archiveDay, to: store, clock: clock)
                    isFirstArchived = false
                }
                try await store.archiveHabit(id, at: clock.at(21, 0, on: archiveDay))
                continue
            }
            let days = isFirstActive ? firstHabitHistoryDays : historyDays
            let firstDay = today.adding(days: -days)
            let id = try await store.createHabit(draft, on: firstDay, at: moment)
            if isFirstActive {
                try await addFirstHabitDays(of: id, goals: goals, from: firstDay, today: today, to: store,
                                            clock: clock, variant: variant)
                isFirstActive = false
                continue
            }
            var scheduledDay = 0
            for offset in 0..<days {
                let day = firstDay.adding(days: offset)
                guard goals.isScheduled(on: day), !sample.pastValues.isEmpty else { continue }
                let value = sample.pastValues[scheduledDay % sample.pastValues.count]
                scheduledDay += 1
                for time in tapTimes(count: value / sample.step) {
                    try await store.recordStep(for: id, on: day, at: clock.at(time.hour, time.minute, on: day))
                }
            }
            for index in 0..<sample.tapsToday {
                try await store.recordStep(for: id, on: today, at: clock.at(7, 45 + 60 * index, on: today))
            }
        }
    }

    /// The first habit's days, a goal of 2 every day: two taps on most past days, one tap on
    /// every seventh day from five days ago, and then, from three days ago to today, nothing; a
    /// tap and a backfilled tap written the next morning; two taps; and one tap today. With
    /// `demoCorrection`, today has two taps and a correction that takes one back; with `allDone`,
    /// today has both taps. A day the habit is not scheduled on gets no taps.
    private static func addFirstHabitDays(of id: Habit.ID, goals: HabitGoals, from firstDay: Day,
                                          today: Day, to store: any HabitStoring, clock: DemoClock,
                                          variant: Variant) async throws {
        for daysAgo in stride(from: firstDay.days(until: today), through: 1, by: -1) {
            let day = today.adding(days: -daysAgo)
            guard goals.isScheduled(on: day) else { continue }
            switch daysAgo {
            case 3:
                continue
            case 2:
                try await store.recordStep(for: id, on: day, at: clock.at(8, 5, on: day))
                let nextDay = day.adding(days: 1)
                try await store.backfillDay(day, for: id, to: 2, today: nextDay,
                                            at: clock.at(8, 15, on: nextDay))
            default:
                for time in tapTimes(count: daysAgo % 7 == 5 ? 1 : 2) {
                    try await store.recordStep(for: id, on: day, at: clock.at(time.hour, time.minute, on: day))
                }
            }
        }
        guard goals.isScheduled(on: today) else { return }
        try await store.recordStep(for: id, on: today, at: clock.at(7, 45, on: today))
        if variant == .allDone {
            try await store.recordStep(for: id, on: today, at: clock.at(22, 10, on: today))
        }
        if variant == .demoCorrection {
            try await store.recordStep(for: id, on: today, at: clock.at(7, 46, on: today))
            try await store.correctDay(today, for: id, to: 1, at: clock.at(7, 52, on: today))
        }
    }

    /// The first archived habit's last days, a goal of 20 minutes: nothing three days before it
    /// was archived; a tap of 10 minutes and a backfilled 10 minutes written the next morning;
    /// two taps of 10 minutes; and, on the day it was archived, one tap of 20 minutes, after the
    /// step was raised to 20 that day.
    private static func addLastDays(of id: Habit.ID, draft: HabitDraft, before archiveDay: Day,
                                    to store: any HabitStoring, clock: DemoClock) async throws {
        let saturday = archiveDay.adding(days: -2)
        let sunday = archiveDay.adding(days: -1)
        try await store.recordStep(for: id, on: saturday, at: clock.at(11, 0, on: saturday))
        try await store.backfillDay(saturday, for: id, to: 20, today: sunday, at: clock.at(9, 12, on: sunday))
        try await store.recordStep(for: id, on: sunday, at: clock.at(10, 5, on: sunday))
        try await store.recordStep(for: id, on: sunday, at: clock.at(19, 40, on: sunday))
        var raised = draft
        raised.goals = try HabitGoals(dailyGoal: draft.goals.dailyGoal, step: 20,
                                      weekdays: draft.goals.weekdays, weeklyQuota: draft.goals.weeklyQuota)
        try await store.updateHabit(id, to: raised, on: archiveDay)
        try await store.recordStep(for: id, on: archiveDay, at: clock.at(18, 30, on: archiveDay))
    }

    /// The times of a day's taps: one in the morning, a morning and an evening one for two, and
    /// more spread from 08:00 to 21:00.
    private static func tapTimes(count: Int) -> [(hour: Int, minute: Int)] {
        switch count {
        case ..<1: return []
        case 1: return [(8, 5)]
        case 2: return [(7, 50), (22, 10)]
        default:
            let span = 13 * 60
            return (0..<count).map { index in
                let minutes = 8 * 60 + span * index / (count - 1)
                return (minutes / 60, minutes % 60)
            }
        }
    }
}

/// Moments of the demo days, in the device's time zone, never later than the moment the demo
/// is added.
private struct DemoClock {
    let moment: Date

    /// The moment `hour`:`minute` on `day`. A minute past 59 runs into the next hours.
    func at(_ hour: Int, _ minute: Int, on day: Day) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let components = DateComponents(year: day.year, month: day.month, day: day.day,
                                        hour: hour, minute: minute)
        return min(calendar.date(from: components) ?? moment, moment)
    }
}
#endif
