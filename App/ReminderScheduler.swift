// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import OSLog
import UIKit

/// Keeps the nearest reminders pending with the system.
///
/// Every rebuild reads the habits again, plans their reminders with `ReminderPlan`, and
/// replaces the pending ones with the plan. Rebuilds run one after another, so an older plan
/// never takes the place of a newer one.
@MainActor
final class ReminderScheduler {
    private let store: (any HabitStoring)?
    private let settings: AppSettings
    private let clock: AppClock
    private let center: any ReminderCenter
    private let debounce: Duration

    /// The rebuild that waits for the writes to pause.
    private var waiting: Task<Void, Never>?
    /// The newest rebuild that started.
    private var latest: Task<Void, Never>?

    private static let logger = Logger(subsystem: "app.lanity.ios", category: "reminders")

    /// - Parameters:
    ///   - store: The habits to remind of. With no store, nothing is scheduled or removed.
    ///   - settings: Where the plan reads the hour a new day starts.
    ///   - debounce: How long the store has to stay unchanged before a write starts a rebuild.
    init(store: (any HabitStoring)?, settings: AppSettings, clock: AppClock = .system,
         center: any ReminderCenter = SystemReminderCenter(), debounce: Duration = .seconds(1)) {
        self.store = store
        self.settings = settings
        self.clock = clock
        self.center = center
        self.debounce = debounce
    }

    /// Rebuilds the reminders for the habits as they are now, and again after every write to
    /// the store, once the writes pause. Returns when the calling task is cancelled or the
    /// store stops reporting its writes.
    func followStore() async {
        guard let store else { return }
        do {
            for try await _ in store.habitUpdates() {
                rebuildAfterPause()
            }
        } catch {
            Self.logger.error("The habits can no longer be followed: \(String(describing: error), privacy: .public)")
        }
    }

    private func rebuildAfterPause() {
        waiting?.cancel()
        waiting = Task { [debounce] in
            guard (try? await Task.sleep(for: debounce)) != nil else { return }
            await rebuild()
        }
    }

    /// Replaces the pending reminders with the plan for the habits as they are now. A rebuild
    /// that waits for the writes to pause is dropped, because this one reads those writes.
    func rebuild() async {
        waiting?.cancel()
        waiting = nil
        let previous = latest
        let rebuild = Task {
            await previous?.value
            await replacePending()
        }
        latest = rebuild
        await rebuild.value
    }

    /// Rebuilds as the app leaves the screen, and asks the system to keep the app running
    /// until the rebuild ends. Without this, a write made just before would wait for its
    /// pause in a suspended app, and a reminder of a goal already reached would be delivered.
    func rebuildBeforeSuspension() {
        let assertion = BackgroundAssertion(name: "Reminders")
        Task {
            await rebuild()
            assertion.end()
        }
    }

    private func replacePending() async {
        guard let store else { return }
        await settings.loadCalendarSettingsIfNeeded()
        do {
            let habits = try await store.habits()
            let byID = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })
            let timeZone = TimeZone.current
            let plan = ReminderPlan.reminders(for: habits, now: clock.now,
                                              settings: settings.calendarSettings,
                                              timeZone: timeZone)
            let reminders = plan.compactMap { reminder in
                byID[reminder.habitID].map {
                    ReminderNotification(reminder, of: $0, timeZone: timeZone)
                }
            }
            try await center.replacePending(with: reminders)
            Self.logger.info("\(reminders.count) reminders are pending")
        } catch is RemindersNotAllowed {
            Self.logger.info("No reminder is pending: notifications are not allowed")
        } catch {
            Self.logger.error("The reminders could not be scheduled: \(String(describing: error), privacy: .public)")
        }
    }
}

/// Asks the system to keep the app running in the background until `end()`, or until the
/// system's time for it runs out.
@MainActor
private final class BackgroundAssertion {
    private var identifier = UIBackgroundTaskIdentifier.invalid

    init(name: String) {
        identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            self?.end()
        }
    }

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}
