// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import Observation
import OSLog

/// The habits the Habits page lists, as the habit store holds them, and the changes the page
/// and its habit editor make to them: a new order of the active habits, an archived habit
/// restored, a habit created, changed, archived or deleted, and an amount recorded for a past
/// day.
///
/// The model follows the store: it shows the habits the store reported last. A new order, a
/// restored habit, an archived habit and a deleted habit show at once, and the store's next
/// report confirms them. A created or changed habit, and an amount recorded for a past day, show
/// only with the store's next report.
/// When the store refuses a change, the model shows the habits as the store holds them again.
@MainActor
@Observable
final class HabitsModel {
    /// The active habits, in the store's position order. Day is to use the same order once it
    /// shows habits.
    private(set) var active: [HabitSnapshot] = []
    /// The archived habits, the one archived last first.
    private(set) var archived: [HabitSnapshot] = []
    /// Whether the store has reported the habits at least once. Until then the page shows no
    /// empty state.
    private(set) var isLoaded = false

    @ObservationIgnored private let store: (any HabitStoring)?

    private static let logger = Logger(subsystem: "app.lanity.ios", category: "habits")

    /// - Parameter store: The habits on the device. With no store, the page lists no habits.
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

    /// Moves the active habits at `offsets` to before the habit at `destination`, as a list
    /// reports a drag. The new order shows at once, and the returned task saves it as the
    /// store's position order, which Day is to use once it shows habits. Returns nil when the
    /// order does not change.
    @discardableResult
    func move(fromOffsets offsets: IndexSet, toOffset destination: Int) -> Task<Void, Never>? {
        var reordered = active
        reordered.move(fromOffsets: offsets, toOffset: destination)
        guard reordered.map(\.id) != active.map(\.id) else { return nil }
        active = reordered
        let ids = reordered.map(\.id)
        return save { try await $0.reorderHabits(ids) }
    }

    /// Moves the active habit `id` one place up, toward the top, or down, and saves the new
    /// order. Returns nil, and changes nothing, at the end of the list it would move past.
    @discardableResult
    func move(_ id: Habit.ID, by step: Int) -> Task<Void, Never>? {
        guard let index = active.firstIndex(where: { $0.id == id }) else { return nil }
        let target = index + step
        guard active.indices.contains(target) else { return nil }
        return move(fromOffsets: IndexSet(integer: index), toOffset: step > 0 ? target + 1 : target)
    }

    /// Makes the archived habit `id` active again, last among the active habits. The change
    /// shows at once, and the returned task saves it.
    @discardableResult
    func restore(_ id: Habit.ID) -> Task<Void, Never>? {
        guard let index = archived.firstIndex(where: { $0.id == id }) else { return nil }
        let habit = archived.remove(at: index)
        active.append(habit)
        return save { try await $0.restoreHabit(id) }
    }

    /// Adds a new active habit from `draft`, after the other active habits, with goals that
    /// take effect on `day`. The returned task saves it, and the store's next report shows it.
    @discardableResult
    func create(_ draft: HabitDraft, on day: Day, at moment: Date) -> Task<Void, Never>? {
        save { _ = try await $0.createHabit(draft, on: day, at: moment) }
    }

    /// Saves `draft` for the habit `id`. Its name, emoji and unit change for its whole history;
    /// goals that differ from the ones in force on `day` take effect on `day`, so past days
    /// keep the goals they had. The returned task saves it.
    @discardableResult
    func update(_ id: Habit.ID, to draft: HabitDraft, on day: Day) -> Task<Void, Never>? {
        save { try await $0.updateHabit(id, to: draft, on: day) }
    }

    /// Saves `draft` from the habit editor at `moment`: a new habit for `.new`, or the edited
    /// habit. The goals take effect on the day `moment` counts for under `settings`, so an
    /// editor left open past the start of a new day saves them from the day of the save, and
    /// the day the editor was opened keeps the goals it had.
    ///
    /// - Returns: Whether the habit was saved. It is false when there is no store or the store
    ///   refuses the save, so the editor can stay open with what the user entered.
    func saveFromEditor(_ draft: HabitDraft, for target: HabitEditorTarget, at moment: Date,
                        settings: CalendarSettings, in timeZone: TimeZone) async -> Bool {
        let day = settings.day(of: moment, in: timeZone)
        switch target {
        case .new:
            return await attempt { _ = try await $0.createHabit(draft, on: day, at: moment) }
        case .edit(let snapshot):
            let id = snapshot.id
            return await attempt { try await $0.updateHabit(id, to: draft, on: day) }
        }
    }

    /// Records `amount` for the past day `day` of the habit `id`, as a backfill entry written at
    /// `moment`. The amount is added to what the day already has. The store refuses a day that
    /// is not before the day `moment` counts for under `settings`, a day the habit was not
    /// scheduled on, and an amount that takes the day past its goal.
    ///
    /// - Returns: Whether the entry was saved. It is false when there is no such habit, no store,
    ///   or the store refuses the entry, so the sheet can stay open with what the user entered.
    func markPastDay(_ day: Day, of id: Habit.ID, adding amount: Int, at moment: Date,
                     settings: CalendarSettings, in timeZone: TimeZone) async -> Bool {
        guard let snapshot = snapshot(for: id) else { return false }
        let today = settings.day(of: moment, in: timeZone)
        let value = snapshot.history.storedValue(on: day) + amount
        return await attempt { try await $0.backfillDay(day, for: id, to: value, today: today, at: moment) }
    }

    /// Archives the active habit `id` at `moment`: it moves from the active habits to the top of
    /// the archived ones at once, with its history, so a page that shows the habit keeps showing
    /// it. The returned task saves it.
    @discardableResult
    func archive(_ id: Habit.ID, at moment: Date) -> Task<Void, Never>? {
        if let index = active.firstIndex(where: { $0.id == id }) {
            let snapshot = active.remove(at: index)
            var habit = snapshot.habit
            habit.archivedAt = moment
            archived.insert(HabitSnapshot(habit: habit, history: snapshot.history,
                                          reminders: snapshot.reminders), at: 0)
        }
        return save { try await $0.archiveHabit(id, at: moment) }
    }

    /// The habit `id`, active or archived, as the page shows it, or nil when there is none.
    func snapshot(for id: Habit.ID) -> HabitSnapshot? {
        active.first { $0.id == id } ?? archived.first { $0.id == id }
    }

    /// Deletes the habit `id` with its whole history. It leaves the page at once, and the
    /// returned task deletes it from the store.
    @discardableResult
    func delete(_ id: Habit.ID) -> Task<Void, Never>? {
        active.removeAll { $0.id == id }
        archived.removeAll { $0.id == id }
        return save { try await $0.deleteHabit(id) }
    }

    /// Splits the store's habits into the active ones, in position order, and the archived
    /// ones, the one archived last first.
    func show(_ habits: [HabitSnapshot]) {
        active = habits.filter { !$0.habit.isArchived }
        archived = habits
            .filter(\.habit.isArchived)
            .sorted { ($0.habit.archivedAt ?? .distantPast) > ($1.habit.archivedAt ?? .distantPast) }
        isLoaded = true
    }

    /// Runs `change` on the store in a task, and returns the task. When the store refuses
    /// the change, shows the habits the store holds.
    private func save(_ change: @escaping @Sendable (any HabitStoring) async throws -> Void) -> Task<Void, Never>? {
        guard store != nil else { return nil }
        return Task { _ = await attempt(change) }
    }

    /// Runs `change` on the store and returns whether it was saved. With no store it is not.
    /// When the store refuses the change, shows the habits the store holds.
    private func attempt(_ change: @Sendable (any HabitStoring) async throws -> Void) async -> Bool {
        guard let store else { return false }
        do {
            try await change(store)
            return true
        } catch {
            Self.logger.error("The habits could not be saved: \(String(describing: error), privacy: .public)")
            if let habits = try? await store.habits() {
                show(habits)
            }
            return false
        }
    }
}
