// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import SwiftUI
import UserNotifications

/// What the user answered when the app asked to send notifications.
enum NotificationAnswer: String, Sendable {
    /// The user has not answered yet.
    case notAsked
    /// The user turned notifications off for the app.
    case denied
    /// The app may send notifications.
    case allowed
}

/// Where the app reads the user's answer about notifications, and asks for one.
protocol NotificationPermission: Sendable {
    /// The user's answer as it is now.
    func answer() async -> NotificationAnswer

    /// Asks the user to allow alerts and sounds, and returns the answer.
    func ask() async -> NotificationAnswer
}

extension NotificationPermission {
    /// Asks the user to allow notifications when `draft`, just saved, has its reminders on and
    /// the user has not answered yet. Asks nothing otherwise.
    ///
    /// - Returns: The user's answer after the question, or the answer as it is when nothing
    ///   was asked.
    @discardableResult
    func askIfNeeded(after draft: HabitDraft) async -> NotificationAnswer {
        let current = await answer()
        guard draft.remindersEnabled, current == .notAsked else { return current }
        return await ask()
    }
}

/// The system's notification settings.
struct SystemNotificationPermission: NotificationPermission {
    func answer() async -> NotificationAnswer {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .denied
        default: .allowed
        }
    }

    func ask() async -> NotificationAnswer {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return await answer()
    }
}

/// An answer a Debug launch fixes, so a test or a screenshot shows the same state on every
/// run. It never asks: the answer stays the one it was given.
struct FixedNotificationPermission: NotificationPermission {
    let fixed: NotificationAnswer

    func answer() async -> NotificationAnswer { fixed }

    func ask() async -> NotificationAnswer { fixed }
}

extension EnvironmentValues {
    /// Where the habit editor reads the user's answer about notifications, and asks for one.
    @Entry var notificationPermission: any NotificationPermission = SystemNotificationPermission()
}
