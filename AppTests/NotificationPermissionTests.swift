// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import Synchronization
import Testing

/// A permission that starts with `answer`, gives `reply` when it is asked, and counts the
/// questions.
private final class AskingPermission: NotificationPermission {
    private let state: Mutex<(answer: NotificationAnswer, asked: Int)>
    private let reply: NotificationAnswer

    init(answer: NotificationAnswer, reply: NotificationAnswer = .allowed) {
        state = Mutex((answer, 0))
        self.reply = reply
    }

    var asked: Int { state.withLock { $0.asked } }

    func answer() async -> NotificationAnswer {
        state.withLock { $0.answer }
    }

    func ask() async -> NotificationAnswer {
        state.withLock {
            $0.asked += 1
            $0.answer = reply
            return reply
        }
    }
}

private func draft(remindersOn: Bool) throws -> HabitDraft {
    try HabitDraft(name: "Water", emoji: "💧", unit: "ml", goals: HabitGoals(dailyGoal: 2000),
                   remindersEnabled: remindersOn, reminders: [ReminderTime(hour: 9, minute: 0)!])
}

@Test func savingTheFirstHabitWithRemindersOnAsksForPermission() async throws {
    let permission = AskingPermission(answer: .notAsked, reply: .allowed)
    let answer = await permission.askIfNeeded(after: try draft(remindersOn: true))
    #expect(permission.asked == 1)
    #expect(answer == .allowed)
}

@Test func aHabitWithRemindersOffAsksNothing() async throws {
    let permission = AskingPermission(answer: .notAsked)
    let answer = await permission.askIfNeeded(after: try draft(remindersOn: false))
    #expect(permission.asked == 0)
    #expect(answer == .notAsked)
}

@Test(arguments: [NotificationAnswer.allowed, .denied])
func aUserWhoAnsweredIsNotAskedAgain(_ given: NotificationAnswer) async throws {
    let permission = AskingPermission(answer: given)
    let answer = await permission.askIfNeeded(after: try draft(remindersOn: true))
    #expect(permission.asked == 0)
    #expect(answer == given)
}

@Test func aFixedAnswerStaysAfterTheQuestion() async {
    let permission = FixedNotificationPermission(fixed: .denied)
    #expect(await permission.ask() == .denied)
    #expect(await permission.answer() == .denied)
}
