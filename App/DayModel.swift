// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import Observation
import OSLog

/// One habit as the Day page shows it on one day: its emoji, name and unit, the day's value
/// against the daily goal, and the done days of the week against the weekly quota.
struct DayHabit: Identifiable, Hashable, Sendable {
    let id: Habit.ID
    let emoji: String
    let name: String
    let unit: String
    /// The day's value, from 0 to the daily goal.
    let value: Int
    let dailyGoal: Int
    /// The done days of the week that contains the day, the day itself included once it is
    /// done, against the weekly quota.
    let week: HabitProgress

    /// Whether the day's value has reached the daily goal.
    var isDone: Bool { value >= dailyGoal }

    /// The part of the daily goal reached, from 0 to 1.
    var fraction: Double {
        dailyGoal > 0 ? Double(value) / Double(dailyGoal) : 0
    }
}

/// What the Day page shows on one day, worked out from the habits the store holds.
///
/// Only active habits scheduled on the day are shown, in the order of the Habits page: the
/// ones still short of their daily goal first, then the done ones in the same order.
struct DayContent: Equatable, Sendable {
    /// Whether the store holds at least one active habit, scheduled on the day or not.
    let hasActiveHabits: Bool
    /// The habits scheduled on the day that have not reached their daily goal yet.
    let pending: [DayHabit]
    /// The habits scheduled on the day that have reached their daily goal.
    let done: [DayHabit]

    /// - Parameters:
    ///   - habits: The habits as the store reports them, in position order.
    ///   - day: The day to show.
    ///   - settings: Which day starts the week, for the week's done days.
    init(habits: [HabitSnapshot], day: Day, settings: CalendarSettings) {
        let active = habits.filter { !$0.habit.isArchived }
        hasActiveHabits = !active.isEmpty
        let scheduled: [DayHabit] = active.compactMap { snapshot in
            let history = snapshot.history
            guard history.isScheduled(on: day), let goals = history.rule(on: day)?.goals,
                  let week = history.weekProgress(containing: day, today: day, settings: settings)
            else { return nil }
            return DayHabit(id: snapshot.id, emoji: snapshot.habit.emoji, name: snapshot.habit.name,
                            unit: snapshot.habit.unit, value: history.value(on: day),
                            dailyGoal: goals.dailyGoal, week: week)
        }
        pending = scheduled.filter { !$0.isDone }
        done = scheduled.filter(\.isDone)
    }

    /// The number of habits scheduled on the day.
    var scheduledCount: Int { pending.count + done.count }

    /// Whether every habit scheduled on the day is done. False when none is scheduled.
    var isAllDone: Bool { scheduledCount > 0 && pending.isEmpty }

    /// The part of the scheduled habits that are done, from 0 to 1.
    var doneFraction: Double {
        scheduledCount > 0 ? Double(done.count) / Double(scheduledCount) : 0
    }
}

/// What a tap on + did.
enum StepResult: Equatable, Sendable {
    /// The step was recorded, and the day's value is still short of the daily goal.
    case added
    /// The step was recorded, and the day's value reached the daily goal.
    case reachedGoal
    /// Nothing was recorded: there is no store, the store could not read the habits or does
    /// not hold the habit, or the store refused the step.
    case refused
}

/// The habits the Day page shows, as the habit store holds them, and the steps the page
/// records.
///
/// The model follows the store: the page shows the habits the store reported last, so a
/// recorded step shows with the store's next report.
@MainActor
@Observable
final class DayModel {
    /// Every habit, in the store's position order.
    private(set) var habits: [HabitSnapshot] = []
    /// Whether the store has reported the habits at least once. Until then the page shows no
    /// empty state.
    private(set) var isLoaded = false

    @ObservationIgnored private let store: (any HabitStoring)?

    private static let logger = Logger(subsystem: "app.lanity.ios", category: "day")

    /// - Parameter store: The habits on the device. With no store, the page shows no habits.
    init(store: (any HabitStoring)?) {
        self.store = store
    }

    /// Shows every report of the store until the task that calls it is cancelled. With no
    /// store, it shows no habits.
    func follow() async {
        guard let store else {
            isLoaded = true
            return
        }
        do {
            for try await habits in store.habitUpdates() {
                show(habits)
            }
        } catch {
            Self.logger.error("The habits could not be read: \(String(describing: error), privacy: .public)")
        }
    }

    /// Shows `habits` as the store reported them.
    func show(_ habits: [HabitSnapshot]) {
        self.habits = habits
        isLoaded = true
    }

    /// What the page shows on `day`.
    func content(on day: Day, settings: CalendarSettings) -> DayContent {
        DayContent(habits: habits, day: day, settings: settings)
    }

    /// Records one step of the habit `id` on `day` at `moment`. The store adds the step in
    /// force that day, or only what remains to the daily goal when that is less.
    ///
    /// Steps are recorded one at a time, in the order of the calls. Each step starts from the
    /// habit as the store holds it when the step starts, not from the store's last report. So
    /// a tap made before the store reports the step before it still says whether it reached
    /// the goal.
    ///
    /// - Returns: Whether the step was recorded, and whether it reached the daily goal.
    func addStep(to id: Habit.ID, on day: Day, at moment: Date) async -> StepResult {
        let previous = lastStep
        let step = Task {
            _ = await previous?.value
            return await recordStep(to: id, on: day, at: moment)
        }
        lastStep = step
        return await step.value
    }

    /// The step that started last. The next step waits for it.
    @ObservationIgnored private var lastStep: Task<StepResult, Never>?

    private func recordStep(to id: Habit.ID, on day: Day, at moment: Date) async -> StepResult {
        guard let store else { return .refused }
        let current: [HabitSnapshot]
        do {
            current = try await store.habits()
        } catch {
            Self.logger.error("The habits could not be read: \(String(describing: error), privacy: .public)")
            return .refused
        }
        guard let snapshot = current.first(where: { $0.id == id }),
              let goal = snapshot.history.rule(on: day)?.goals.dailyGoal,
              let delta = try? snapshot.history.stepDelta(on: day)
        else { return .refused }
        let reached = snapshot.history.value(on: day) + delta >= goal
        do {
            try await store.recordStep(for: id, on: day, at: moment)
        } catch {
            Self.logger.error("The step could not be saved: \(String(describing: error), privacy: .public)")
            if let habits = try? await store.habits() {
                show(habits)
            }
            return .refused
        }
        return reached ? .reachedGoal : .added
    }
}

/// When a new day starts.
enum DayBoundary {
    /// The first moment after `moment` that counts for the next day under `settings`: the next
    /// calendar date in `timeZone` at the hour a new day starts.
    ///
    /// On a night when daylight saving time skips that hour, it is the first moment after the
    /// skipped hour.
    static func nextDayStart(after moment: Date, settings: CalendarSettings,
                             in timeZone: TimeZone) -> Date {
        let next = settings.day(of: moment, in: timeZone).adding(days: 1)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let start = DateComponents(year: next.year, month: next.month, day: next.day,
                                   hour: settings.dayBoundaryHour)
        return calendar.date(from: start) ?? moment.addingTimeInterval(60 * 60)
    }
}
