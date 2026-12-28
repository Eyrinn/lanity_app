// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import BackgroundTasks
import Foundation
import OSLog

/// The background refresh that keeps the reminders filled when the app is not opened for days.
enum ReminderRefresh {
    /// The identifier of the task. `project.yml` lists it as permitted, and the system refuses
    /// a task that is not listed there.
    static let taskIdentifier = "app.lanity.ios.reminder-refresh"

    /// The least time from one refresh to the next. The system picks the moment after it.
    static let interval: TimeInterval = 24 * 60 * 60

    private static let logger = Logger(subsystem: "app.lanity.ios", category: "reminders")

    /// A request for one refresh, `interval` after `moment` at the earliest.
    static func request(after moment: Date) -> BGAppRefreshTaskRequest {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = moment.addingTimeInterval(interval)
        return request
    }

    /// Asks the system for the next refresh, in place of one asked for before. The system
    /// refuses it when the user turned background refresh off, and in the simulator.
    static func schedule() {
        do {
            try BGTaskScheduler.shared.submit(request(after: Date()))
        } catch {
            logger.notice("The background refresh was not scheduled: \(String(describing: error), privacy: .public)")
        }
    }
}
