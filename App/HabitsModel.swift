// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import Observation
import OSLog

/// The habits the Habits page lists, as the habit store holds them, and the changes the page
/// makes to them: a new order of the active habits, and an archived habit restored.
///
/// The model follows the store: it shows the habits the store reported last. A change shows
/// at once, and the store's next report confirms it. When the store refuses a change, the
/// model shows the habits as the store holds them again.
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
        guard let store else { return nil }
        return Task {
            do {
                try await change(store)
            } catch {
                Self.logger.error("The habits could not be saved: \(String(describing: error), privacy: .public)")
                if let habits = try? await store.habits() {
                    show(habits)
                }
            }
        }
    }
}
