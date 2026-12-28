// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Observation
import UserNotifications

/// A page something outside the pages asks the app to open. `RootView` opens it and clears
/// the request.
@MainActor
@Observable
final class PageRequest {
    var page: Page?
}

/// Opens Day when the user taps a reminder, and shows a reminder that arrives while the app
/// is on the screen.
///
/// The notification center does not keep its delegate, so `LanityApp` does.
@MainActor
final class ReminderTaps: NSObject, UNUserNotificationCenterDelegate {
    private let pageRequest: PageRequest

    init(pageRequest: PageRequest) {
        self.pageRequest = pageRequest
    }

    func openDay() {
        pageRequest.page = .day
    }

    // The system calls both methods on the main thread, and expects the completion handler
    // there too.

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        MainActor.assumeIsolated { openDay() }
        completionHandler()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
