// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import Testing

/// December 2026: 31 days, 23 of them from Monday to Friday.
private let december = Month(year: 2026, month: 12)
private let today = Day(year: 2026, month: 12, day: 23)
private let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]

@Test func aNewHabitStartsWithTheDefaults() {
    let form = HabitForm(month: december)
    #expect(form.emoji == "🙂")
    #expect(form.name.isEmpty)
    #expect(form.unit == "times")
    #expect(form.dailyGoal == 1)
    #expect(form.step == 1)
    #expect(form.weekdays == Set(Weekday.allCases))
    #expect(form.weeklyQuota == 7)
    #expect(form.followsSuggestedMonthlyGoal)
    #expect(form.monthlyGoalValue == 31)
    #expect(!form.canSave)
}

@Test func aNewHabitRemindsAtNineInTheMorning() throws {
    var form = HabitForm(month: december)
    #expect(form.remindersEnabled)
    #expect(form.reminders == [time(9, 0)])
    form.name = "Water"
    let draft = try form.draft()
    #expect(draft.remindersEnabled)
    #expect(draft.reminders == [time(9, 0)])
}

@Test func addTimeProposesAnHourAfterTheLatestTime() {
    var form = HabitForm(month: december)
    form.addReminder()
    #expect(form.reminders == [time(9, 0), time(10, 0)])
    form.changeReminder(time(10, 0), to: time(21, 30))
    form.addReminder()
    #expect(form.reminders == [time(9, 0), time(21, 30), time(22, 30)])
}

@Test func lateInTheEveningAddTimeProposesTheNextFreeHourInTheMorning() {
    var form = HabitForm(month: december)
    form.changeReminder(time(9, 0), to: time(0, 0))
    form.addReminder()
    form.changeReminder(time(1, 0), to: time(23, 30))
    #expect(form.reminders == [time(0, 0), time(23, 30)])
    #expect(form.nextReminder == time(1, 0))
}

@Test func afterTenTimesNoTimeCanBeAdded() {
    var form = HabitForm(month: december)
    for _ in 1..<10 {
        #expect(form.canAddReminder)
        form.addReminder()
    }
    #expect(form.reminders.count == 10)
    #expect(!form.canAddReminder)
    #expect(form.nextReminder == nil)
    form.addReminder()
    #expect(form.reminders.count == 10)
    form.removeReminder(time(12, 0))
    #expect(form.canAddReminder)
}

@Test func aTimeSetToOneTheHabitHasLeavesThatTimeOnce() throws {
    var form = HabitForm(month: december)
    form.changeReminder(time(9, 0), to: time(8, 0))
    form.addReminder()
    #expect(form.reminders == [time(8, 0), time(9, 0)])
    form.changeReminder(time(9, 0), to: time(8, 0))
    #expect(form.reminders == [time(8, 0)])
    form.name = "Teeth"
    #expect(try form.draft().reminders == [time(8, 0)])
}

@Test func theTimesStayInOrder() {
    var form = HabitForm(month: december)
    form.addReminder()
    form.addReminder()
    form.changeReminder(time(9, 0), to: time(20, 15))
    #expect(form.reminders == [time(10, 0), time(11, 0), time(20, 15)])
}

@Test func theLastTimeStaysWhileTheSwitchIsOn() {
    var form = HabitForm(month: december)
    #expect(!form.canRemoveReminder(time(9, 0)))
    form.removeReminder(time(9, 0))
    #expect(form.reminders == [time(9, 0)])
    form.addReminder()
    #expect(form.canRemoveReminder(time(9, 0)))
    form.removeReminder(time(9, 0))
    #expect(form.reminders == [time(10, 0)])
}

@Test func theSwitchTurnedOffKeepsTheTimesAndMutesTheHabit() throws {
    var form = HabitForm(month: december)
    form.name = "Vitamins"
    form.addReminder()
    let initial = form
    form.remindersEnabled = false
    #expect(form.reminders == [time(9, 0), time(10, 0)])
    #expect(form.differs(from: initial))
    let draft = try form.draft()
    #expect(!draft.remindersEnabled)
    #expect(draft.reminders == [time(9, 0), time(10, 0)])
    form.remindersEnabled = true
    #expect(!form.differs(from: initial))
}

@Test func theSwitchTurnedOnForAHabitWithNoTimesGivesItNineInTheMorning() throws {
    let habit = Habit(id: UUID(), name: "Stretch", emoji: "🧘", unit: "times", position: 0,
                      createdAt: Date(timeIntervalSince1970: 0), remindersEnabled: false)
    let history = HabitHistory(rules: [HabitRule(effectiveDay: today.adding(days: -10),
                                                 goals: try HabitGoals(dailyGoal: 1))],
                               entries: [])
    let snapshot = HabitSnapshot(habit: habit, history: history, reminders: [])
    var form = HabitForm(editing: snapshot, today: today)
    #expect(form.reminders.isEmpty)

    form.remindersEnabled = true

    #expect(form.reminders == [time(9, 0)])
    let draft = try form.draft()
    #expect(draft.remindersEnabled)
    #expect(draft.reminders == [time(9, 0)])
}

@Test func saveIsEnabledByANameThatIsNotOnlySpaces() throws {
    var form = HabitForm(month: december)
    form.name = "   "
    #expect(!form.canSave)
    form.name = "  Vitamins "
    #expect(form.canSave)
    #expect(try form.draft().name == "Vitamins")
}

@Test func aNameStopsAtFortyCharacters() {
    var form = HabitForm(month: december)
    form.name = String(repeating: "a", count: 45)
    #expect(form.name.count == 40)
}

@Test func theDailyGoalStaysFromOneTo9999() {
    var form = HabitForm(month: december)
    form.setDailyGoal(0)
    #expect(form.dailyGoal == 1)
    form.setDailyGoal(10_000)
    #expect(form.dailyGoal == 9999)
}

@Test func theStepStaysFromOneToTheDailyGoal() {
    var form = HabitForm(month: december)
    form.setDailyGoal(10)
    form.setStep(0)
    #expect(form.step == 1)
    form.setStep(11)
    #expect(form.step == 10)
}

@Test func aLowerDailyGoalLowersTheStep() {
    var form = HabitForm(month: december)
    form.setDailyGoal(2000)
    form.setStep(250)
    form.setDailyGoal(200)
    #expect(form.step == 200)
    form.setDailyGoal(300)
    #expect(form.step == 200)
}

@Test func theLastWeekdayStaysSelected() {
    var form = HabitForm(month: december)
    for weekday in Weekday.allCases where weekday != .monday {
        form.toggle(weekday)
    }
    #expect(form.weekdays == [.monday])
    #expect(form.isLastSelected(.monday))
    form.toggle(.monday)
    #expect(form.weekdays == [.monday])
}

@Test func fewerWeekdaysLowerTheWeeklyQuota() {
    var form = HabitForm(month: december)
    form.setWeeklyQuota(6)
    form.toggle(.saturday)
    form.toggle(.sunday)
    #expect(form.weekdays == workdays)
    #expect(form.weeklyQuota == 5)
    #expect(form.weeklyQuotaRange == 1...5)
}

@Test func theWeeklyQuotaStaysFromOneToTheSelectedDays() {
    var form = HabitForm(month: december)
    form.setWeeklyQuota(0)
    #expect(form.weeklyQuota == 1)
    form.setWeeklyQuota(8)
    #expect(form.weeklyQuota == 7)
}

@Test func theMonthlyGoalIsSuggestedFromTheWeeklyQuota() {
    var form = HabitForm(month: december)
    form.setWeeklyQuota(6)
    #expect(form.suggestedMonthlyGoal == 26)
    #expect(form.monthlyGoalValue == 26)
    #expect(form.monthlyGoalRange == 1...31)
}

@Test func withWeekdaysTheMonthlyGoalStopsAtTheirDaysInTheMonth() {
    var form = HabitForm(month: december)
    form.toggle(.saturday)
    form.toggle(.sunday)
    #expect(form.monthlyGoalRange == 1...23)
    #expect(form.monthlyGoalValue == 23)
    form.setMonthlyGoal(30)
    #expect(form.monthlyGoalValue == 23)
}

@Test func aMonthlyGoalSetByHandKeepsItsValueUntilUseSuggested() {
    var form = HabitForm(month: december)
    form.setWeeklyQuota(6)
    form.setMonthlyGoal(20)
    #expect(!form.followsSuggestedMonthlyGoal)
    form.setWeeklyQuota(5)
    #expect(form.monthlyGoalValue == 20)
    #expect(form.suggestedMonthlyGoal == 22)
    // Fewer days cap the hand-set goal at the month's scheduled days.
    for weekday in Weekday.allCases where weekday != .monday {
        form.toggle(weekday)
    }
    #expect(form.monthlyGoalValue == 4)
    form.useSuggestedMonthlyGoal()
    #expect(form.followsSuggestedMonthlyGoal)
    #expect(form.monthlyGoalValue == form.suggestedMonthlyGoal)
}

@Test func theTileKeepsTheLastEmojiTyped() {
    var form = HabitForm(month: december)
    form.chooseEmoji(from: "💧")
    #expect(form.emoji == "💧")
    form.chooseEmoji(from: "a1 ")
    #expect(form.emoji == "💧")
    form.chooseEmoji(from: "🦷👍🏽")
    #expect(form.emoji == "👍🏽")
    form.chooseEmoji(from: "1️⃣")
    #expect(form.emoji == "1️⃣")
}

@Test func aCustomUnitIsCutAtTwelveCharactersAndAnEmptyOneKeepsTheUnit() {
    var form = HabitForm(month: december)
    form.chooseCustomUnit()
    #expect(form.isCustomUnit)
    #expect(form.unit == "times")
    form.setCustomUnit("laps of pool and more")
    #expect(form.customUnit == "laps of pool")
    #expect(form.unit == "laps of pool")
    form.setCustomUnit("  ")
    #expect(form.unit == "times")
    form.choosePreset("minutes")
    #expect(!form.isCustomUnit)
    #expect(form.unit == "minutes")
    form.chooseCustomUnit()
    #expect(form.unit == "minutes")
}

@Test func aCustomUnitDeletedOneCharacterAtATimeGivesBackTheUnitTheHabitHad() {
    var form = HabitForm(month: december)
    form.choosePreset("minutes")
    form.chooseCustomUnit()
    for text in ["l", "la", "lap", "laps", "lap", "la", "l", ""] {
        form.setCustomUnit(text)
    }
    #expect(form.customUnit.isEmpty)
    #expect(form.unit == "minutes")
}

@Test func editingStartsFromTheHabitAndTheGoalsInForceToday() throws {
    let old = try HabitGoals(dailyGoal: 1)
    let current = try HabitGoals(dailyGoal: 2, step: 1, weekdays: workdays, weeklyQuota: 4, monthlyGoal: 15)
    let habit = Habit(id: UUID(), name: "Teeth 2×", emoji: "🦷", unit: "laps", position: 0,
                      createdAt: Date(timeIntervalSince1970: 0), remindersEnabled: true)
    let history = HabitHistory(rules: [HabitRule(effectiveDay: today.adding(days: -30), goals: old),
                                       HabitRule(effectiveDay: today.adding(days: -2), goals: current)],
                               entries: [])
    let reminders = [ReminderTime(hour: 8, minute: 0)!]
    let snapshot = HabitSnapshot(habit: habit, history: history, reminders: reminders)

    let form = HabitForm(editing: snapshot, today: today)

    #expect(form.name == "Teeth 2×")
    #expect(form.emoji == "🦷")
    #expect(form.unit == "laps")
    #expect(form.isCustomUnit)
    #expect(form.goals == current)
    #expect(form.monthlyGoalValue == 15)
    #expect(form.remindersEnabled)
    #expect(form.reminders == reminders)
    #expect(!form.differs(from: HabitForm(editing: snapshot, today: today)))
    let draft = try form.draft()
    #expect(draft.remindersEnabled)
    #expect(draft.reminders == reminders)
}

@Test func aChangeIsOnlyAChangeToWhatIsSaved() {
    let initial = HabitForm(month: december)
    var form = initial
    form.name = "  "
    #expect(!form.differs(from: initial))
    form.chooseCustomUnit()
    #expect(!form.differs(from: initial))
    form.setDailyGoal(2)
    #expect(form.differs(from: initial))
}

@Test func aChangedReminderTimeIsAChange() {
    let initial = HabitForm(month: december)
    var form = initial
    form.changeReminder(time(9, 0), to: time(8, 0))
    #expect(form.differs(from: initial))
    form.changeReminder(time(8, 0), to: time(9, 0))
    #expect(!form.differs(from: initial))
}

/// The reminder time at `hour`:`minute`.
private func time(_ hour: Int, _ minute: Int) -> ReminderTime {
    ReminderTime(hour: hour, minute: minute)!
}
