// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import Testing

@Test func aReminderTimeKeepsItsHourAndMinuteThroughADate() {
    let calendar = Calendar.current
    for (hour, minute) in [(0, 0), (8, 0), (21, 30), (23, 59)] {
        let time = ReminderTime(hour: hour, minute: minute)!
        #expect(ReminderTime(time.date(in: calendar), in: calendar) == time)
    }
}

@Test func theClockOfTheLocaleDecidesHowATimeShows() {
    #expect(NotificationsSection.usesTwelveHourClock(Locale(identifier: "en_US")))
    #expect(!NotificationsSection.usesTwelveHourClock(Locale(identifier: "uk_UA")))
    #expect(!NotificationsSection.usesTwelveHourClock(Locale(identifier: "en_GB")))
}
