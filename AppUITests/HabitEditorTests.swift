// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

/// Drives the habit editor over the synthetic demo habits, as a person does. Each test name says
/// the case it checks. A screenshot of each editor state is kept with the test result.
final class HabitEditorTests: XCTestCase {
    @MainActor
    func testAHabitSavedWithTheDefaultsAppearsLastOnHabits() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["Active · 7"].waitForExistence(timeout: 10), "The Active tab is not shown.")
        app.buttons["New habit"].firstMatch.tap()

        let save = app.buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "The editor has no Save button.")
        XCTAssertFalse(save.isEnabled, "Save is enabled before the habit has a name.")
        XCTAssertTrue(app.staticTexts["New habit"].exists, "The editor is not titled New habit.")
        keepScreenshot(of: app, named: "editor-new-default")

        let name = app.textFields["Habit name"]
        name.tap()
        name.typeText("Floss")
        XCTAssertTrue(save.isEnabled, "Save is not enabled by a name.")
        save.tap()

        XCTAssertTrue(app.buttons["Active · 8"].waitForExistence(timeout: 5), "The Active tab does not count 8 habits.")
        let floss = row(named: "Floss", in: app)
        XCTAssertTrue(floss.waitForExistence(timeout: 5), "The new habit is not on the Active tab.")
        XCTAssertTrue(floss.label.contains("Every day · 1 time · 7 of 7 a week"), "The new habit reads \(floss.label).")
        let run = row(named: "Run", in: app)
        XCTAssertGreaterThan(floss.frame.minY, run.frame.minY, "The new habit is not after the last active habit.")
    }

    @MainActor
    func testLeavingFiveOfSevenWeekdaysLowersAQuotaOfSixToFive() throws {
        let app = launch(sheet: "editHabit:0")
        let quota = app.staticTexts["Weekly quota"]
        XCTAssertTrue(quota.waitForExistence(timeout: 10), "The editor has no weekly quota.")
        XCTAssertEqual(quota.value as? String, "6 of 7")
        keepScreenshot(of: app, named: "editor-edit-top")

        app.buttons["Saturday"].tap()
        app.buttons["Sunday"].tap()

        XCTAssertEqual(quota.value as? String, "5 of 5", "The weekly quota did not drop to the five weekdays.")
        XCTAssertTrue(app.staticTexts["Weekdays"].exists, "The days do not read Weekdays.")
        keepScreenshot(of: app, named: "editor-fewer-days")
    }

    @MainActor
    func testTheLastSelectedWeekdayStaysSelected() throws {
        let app = launch(sheet: "editHabit:0")
        XCTAssertTrue(app.buttons["Monday"].waitForExistence(timeout: 10), "The editor has no weekday chips.")
        for day in ["Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"] {
            app.buttons[day].tap()
        }
        app.buttons["Monday"].tap()
        XCTAssertTrue(app.buttons["Monday"].isSelected, "The last selected weekday was cleared.")
        XCTAssertEqual(app.staticTexts["Weekly quota"].value as? String, "1 of 1")
    }

    @MainActor
    func testClosingWithoutSaveKeepsTheOldName() throws {
        let app = launch(sheet: "editHabit:0")
        let name = app.textFields["Habit name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "The editor has no name field.")
        XCTAssertTrue(app.staticTexts["Edit habit"].exists, "The editor is not titled Edit habit.")
        name.tap()
        name.typeText(" and floss")
        app.buttons["Close"].tap()

        XCTAssertTrue(row(named: "Teeth 2×", in: app).waitForExistence(timeout: 5), "The habit lost its old name.")
        XCTAssertFalse(row(named: "Teeth 2× and floss", in: app).exists, "The changed name was saved.")
    }

    @MainActor
    func testASwipeDownOverUnsavedChangesAsksWhetherToDiscardThem() throws {
        let app = launch(sheet: "editHabit:0")
        let name = app.textFields["Habit name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "The editor has no name field.")
        name.tap()
        name.typeText(" and floss")

        let title = app.staticTexts["Edit habit"]
        let start = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.05, thenDragTo: end)

        XCTAssertTrue(app.staticTexts["Discard changes?"].waitForExistence(timeout: 5),
                      "A swipe down did not ask whether to discard the changes.")
        XCTAssertTrue(title.exists, "The editor closed with unsaved changes.")
    }

    @MainActor
    func testHoldingThePlusOfTheDailyGoalKeepsRaisingItFasterTheLongerItIsHeld() throws {
        let app = launch(sheet: "newHabit")
        let goal = app.staticTexts["Daily goal"]
        XCTAssertTrue(goal.waitForExistence(timeout: 10), "The editor has no daily goal.")
        XCTAssertEqual(goal.value as? String, "1")

        // The plus of the daily goal is the Increase button on the daily goal's row; the
        // monthly goal has one too.
        let pluses = app.buttons.matching(identifier: "Increase").allElementsBoundByIndex
        let plus = try XCTUnwrap(pluses.min { abs($0.frame.midY - goal.frame.midY) < abs($1.frame.midY - goal.frame.midY) },
                                 "The daily goal has no plus button.")
        plus.press(forDuration: 6)

        let value = Int((goal.value as? String ?? "").filter(\.isNumber)) ?? 0
        // One step a tap, or a repeat at one constant rate, stays far below this in six seconds.
        XCTAssertGreaterThanOrEqual(value, 300, "A six-second hold raised the daily goal only to \(value).")
    }

    @MainActor
    func testTheEditorScrolledToTheEndShowsArchiveAndDelete() throws {
        let app = launch(sheet: "editHabit:0", scrollTo: "manage")
        let archive = app.buttons["Archive habit"]
        XCTAssertTrue(archive.waitForExistence(timeout: 10), "The editor has no Archive habit.")
        XCTAssertTrue(app.buttons["Delete habit"].exists, "The editor has no Delete habit.")
        let deadline = Date().addingTimeInterval(5)
        while !archive.isHittable, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertTrue(archive.isHittable, "The editor did not open scrolled to Manage.")
        keepScreenshot(of: app, named: "editor-edit-scrolled")
    }

    @MainActor
    func testCancelInTheDeleteConfirmationKeepsTheHabit() throws {
        let app = launch(sheet: "deleteHabit:0")
        let dialog = app.alerts.firstMatch
        XCTAssertTrue(dialog.waitForExistence(timeout: 10), "The delete confirmation is not shown.")
        XCTAssertTrue(dialog.staticTexts["Delete “Teeth 2×”?"].exists, "The confirmation does not name the habit.")
        keepScreenshot(of: app, named: "editor-delete-confirm")
        dialog.buttons["Cancel"].tap()
        XCTAssertTrue(dialog.waitForNonExistence(timeout: 5), "The delete confirmation did not close.")

        XCTAssertTrue(app.staticTexts["Edit habit"].waitForExistence(timeout: 5), "The editor closed on Cancel.")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Active · 7"].waitForExistence(timeout: 5), "A habit is missing after Cancel.")
        XCTAssertTrue(row(named: "Teeth 2×", in: app).exists, "Teeth 2× is not on Habits after Cancel.")
    }

    @MainActor
    func testDeleteInTheConfirmationRemovesTheHabit() throws {
        let app = launch(sheet: "deleteHabit:0")
        let dialog = app.alerts.firstMatch
        XCTAssertTrue(dialog.waitForExistence(timeout: 10), "The delete confirmation is not shown.")
        dialog.buttons["Delete habit"].tap()

        XCTAssertTrue(app.buttons["Active · 6"].waitForExistence(timeout: 5), "The Active tab does not count 6 habits.")
        XCTAssertFalse(row(named: "Teeth 2×", in: app).exists, "Teeth 2× is still on Habits.")
    }

    @MainActor
    func testArchiveMovesTheHabitToTheArchivedTab() throws {
        let app = launch(sheet: "editHabit:0", scrollTo: "manage")
        let archive = app.buttons["Archive habit"]
        XCTAssertTrue(archive.waitForExistence(timeout: 10), "The editor has no Archive habit.")
        archive.tap()

        XCTAssertTrue(app.buttons["Archived · 3"].waitForExistence(timeout: 5), "The Archived tab does not count 3 habits.")
        app.buttons["Archived · 3"].tap()
        XCTAssertTrue(row(named: "Teeth 2×", in: app).waitForExistence(timeout: 5), "Teeth 2× is not on the Archived tab.")
    }

    /// Opens the app on Habits with the demo habits in English, with the editor sheet
    /// `sheet` open when it is given, scrolled to `scrollTo`. The app reads `notifications` as
    /// the user's answer about notifications, so no system question covers the app.
    @MainActor
    private func launch(sheet: String? = nil, scrollTo: String? = nil,
                        notifications: String = "allowed") -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-startPage", "habits", "-seed", "demo", "-now", "2026-12-23",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-notifications", notifications]
        if let sheet {
            app.launchArguments += ["-sheet", sheet]
        }
        if let scrollTo {
            app.launchArguments += ["-editorScroll", scrollTo]
        }
        app.launch()
        return app
    }

    /// The element VoiceOver reads for the row of the habit `name`: its name and its lines.
    @MainActor
    private func row(named name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "\(name), "))
            .firstMatch
    }

    @MainActor
    private func keepScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
