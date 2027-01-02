// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

/// Opens a habit's history from Habits with the synthetic demo habits, goes back, opens the
/// editor from it, restores an archived habit from its history, and marks a past day. A
/// screenshot of each history and of the sheet that marks a past day is kept with the test
/// result.
final class HabitHistoryTests: XCTestCase {
    @MainActor
    func testATapOnAHabitOpensItsHistoryAndBackReturnsToHabits() throws {
        let app = launch(tab: "active", now: "2026-12-24")

        let teeth = row(named: "Teeth 2×", in: app)
        XCTAssertTrue(teeth.waitForExistence(timeout: 10), "The Teeth 2× row is not shown.")
        teeth.tap()

        XCTAssertTrue(app.staticTexts["Today, Thu, Dec 24"].waitForExistence(timeout: 5),
                      "The history of Teeth 2× does not show today.")
        XCTAssertTrue(app.staticTexts["Teeth 2×"].exists, "The bar does not show the habit's name.")
        XCTAssertTrue(element(labelled: "This week, 3 of 6, days done", in: app).exists,
                      "The week card does not count 3 of 6.")
        XCTAssertTrue(element(labelled: "December, 19 of 26, days done", in: app).exists,
                      "The month card does not count 19 of 26.")
        XCTAssertTrue(app.staticTexts["Nothing recorded"].exists, "Monday does not read Nothing recorded.")
        XCTAssertTrue(app.buttons["Edit"].exists, "The bar has no Edit button.")
        XCTAssertFalse(app.buttons["Settings"].exists, "The top bar shows over the history.")
        keepScreenshot(of: app, named: "history-default")

        app.buttons["Back"].tap()
        XCTAssertTrue(app.buttons["Active · 7"].waitForExistence(timeout: 5), "Back does not return to Habits.")
        XCTAssertTrue(app.buttons["Settings"].exists, "The top bar does not come back on Habits.")
    }

    @MainActor
    func testASwipeFromTheLeadingEdgeGoesBackToHabits() throws {
        let app = launch(tab: "active", now: "2026-12-24", history: 0)

        XCTAssertTrue(app.staticTexts["Today, Thu, Dec 24"].waitForExistence(timeout: 10),
                      "The history of Teeth 2× is not open.")
        let window = app.windows.firstMatch
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end)

        // The pager holds still, so the swipe returns to Habits rather than moving to Day.
        XCTAssertTrue(app.buttons["Active · 7"].waitForExistence(timeout: 5),
                      "A swipe from the leading edge does not return to Habits.")
    }

    @MainActor
    func testEditOnTheHistoryOpensTheHabitEditor() throws {
        let app = launch(tab: "active", now: "2026-12-24", history: 0)

        let edit = app.buttons["Edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 10), "The history has no Edit button.")
        edit.tap()
        XCTAssertTrue(app.staticTexts["Edit habit"].waitForExistence(timeout: 5),
                      "Edit does not open the habit editor.")
    }

    @MainActor
    func testRestoreOnAnArchivedHabitsHistoryMakesItActiveAgain() throws {
        let app = launch(tab: "archived", now: "2026-12-23")

        let guitar = row(named: "Guitar practice", in: app)
        XCTAssertTrue(guitar.waitForExistence(timeout: 10), "The Guitar practice row is not shown.")
        guitar.tap()

        XCTAssertTrue(element(labelled: "Archived Nov 30", in: app).waitForExistence(timeout: 5),
                      "The history of an archived habit has no archive banner.")
        XCTAssertTrue(app.staticTexts["Mon, Nov 30"].exists, "The list does not start on the archive day.")
        XCTAssertFalse(app.buttons["Edit"].exists, "An archived habit's history shows Edit.")
        XCTAssertFalse(element(labelled: "This week", in: app).exists, "An archived habit's history shows the cards.")
        XCTAssertFalse(app.buttons["Mark a past day"].exists, "An archived habit's history shows Mark a past day.")
        keepScreenshot(of: app, named: "history-archived")

        app.buttons["Restore"].tap()
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 5), "The restored habit's history has no Edit.")
        XCTAssertTrue(element(labelled: "This week", in: app).exists, "The restored habit's history has no cards.")
        XCTAssertFalse(element(labelled: "Archived Nov 30", in: app).exists, "The archive banner stays after Restore.")

        app.buttons["Back"].tap()
        XCTAssertTrue(app.buttons["Active · 8"].waitForExistence(timeout: 5),
                      "Guitar practice is not on the Active tab.")
    }

    @MainActor
    func testMarkingAPastDayAddsABackfilledEntryToIt() throws {
        // At noon on Thursday, December 24. Nothing is recorded on Monday, December 21.
        let app = launch(tab: "active", now: "2026-12-24", history: 0)
        let mark = app.buttons["Mark a past day"]
        XCTAssertTrue(mark.waitForExistence(timeout: 10), "The history has no Mark a past day button.")
        XCTAssertTrue(app.staticTexts["Nothing recorded"].exists, "Monday has entries before it is marked.")
        mark.tap()

        let day = app.buttons["Day, Mon, Dec 21"]
        XCTAssertTrue(day.waitForExistence(timeout: 5), "The sheet does not open on Monday, December 21.")
        XCTAssertTrue(element(labelled: "Counts toward the goal that was in force on Mon, Dec 21 (2 times).", in: app).exists,
                      "The note does not name the day and its goal.")
        keepScreenshot(of: app, named: "mark-past-day-default")

        app.buttons["Save"].tap()
        XCTAssertTrue(element(labelled: "+2 times, Backfilled, Entered Thu, Dec 24 at 12:00", in: app)
            .waitForExistence(timeout: 5), "Monday has no backfilled entry with the moment it was entered.")
        XCTAssertFalse(app.staticTexts["Nothing recorded"].exists, "Monday still reads Nothing recorded.")
        XCTAssertFalse(app.buttons["Save"].exists, "Save does not close the sheet.")
        keepScreenshot(of: app, named: "history-marked")
    }

    @MainActor
    func testADayAlreadyDoneCannotBeSaved() throws {
        let app = launch(tab: "active", now: "2026-12-24", history: 0)
        let mark = app.buttons["Mark a past day"]
        XCTAssertTrue(mark.waitForExistence(timeout: 10), "The history has no Mark a past day button.")
        mark.tap()
        let day = app.buttons["Day, Mon, Dec 21"]
        XCTAssertTrue(day.waitForExistence(timeout: 5), "The sheet does not open on Monday, December 21.")
        XCTAssertTrue(app.buttons["Save"].isEnabled, "Save is disabled for a day that is not done.")

        day.tap()
        let tuesday = app.buttons["Tuesday, December 22, 2026"]
        XCTAssertTrue(tuesday.waitForExistence(timeout: 5), "The Day row does not open the calendar.")
        XCTAssertFalse(app.buttons["Thursday, December 24, 2026"].isEnabled, "The calendar offers today.")
        keepScreenshot(of: app, named: "mark-past-day-picker")
        tuesday.tap()

        XCTAssertTrue(app.staticTexts["Already done: Tue, Dec 22 has 2 of 2 times. Pick another day to add a step."]
            .waitForExistence(timeout: 5), "The note does not say that the day is already done.")
        XCTAssertFalse(app.buttons["Save"].isEnabled, "Save is enabled for a day already done.")
        XCTAssertTrue(tuesday.waitForNonExistence(timeout: 5), "A chosen day does not close the calendar.")

        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["Nothing recorded"].waitForExistence(timeout: 5), "Cancel wrote an entry.")
    }

    @MainActor
    func testASwipeDownAndATapOutsideCloseTheSheetAndWriteNothing() throws {
        let app = launch(tab: "active", now: "2026-12-24", history: 0)
        let mark = app.buttons["Mark a past day"]
        let day = app.buttons["Day, Mon, Dec 21"]
        XCTAssertTrue(mark.waitForExistence(timeout: 10), "The history has no Mark a past day button.")

        mark.tap()
        XCTAssertTrue(day.waitForExistence(timeout: 5), "The sheet does not open.")
        XCTAssertFalse(app.buttons["Edit"].exists, "VoiceOver reaches the history behind the sheet.")
        // The swipe starts on the title and goes down by a third of the screen.
        swipeDown(from: app.staticTexts["Mark a past day"].firstMatch, by: 280)
        XCTAssertTrue(day.waitForNonExistence(timeout: 5), "A swipe down on the header does not close the sheet.")

        mark.tap()
        XCTAssertTrue(day.waitForExistence(timeout: 5), "The sheet does not open again.")
        // A swipe that starts on a row closes the sheet, and does not tap the row.
        swipeDown(from: day, by: 280)
        XCTAssertTrue(day.waitForNonExistence(timeout: 5), "A swipe down on a row does not close the sheet.")

        mark.tap()
        XCTAssertTrue(day.waitForExistence(timeout: 5), "The sheet does not open again.")
        swipeDown(from: day, by: 40)
        XCTAssertTrue(day.isHittable, "A short swipe closes the sheet.")
        XCTAssertFalse(app.buttons["Next month"].exists, "A swipe that starts on the Day row taps it.")
        // The top of the screen is the page behind the sheet, where Edit is.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.09)).tap()
        XCTAssertTrue(day.waitForNonExistence(timeout: 5), "A tap outside does not close the sheet.")
        XCTAssertFalse(app.staticTexts["Edit habit"].exists, "A tap outside the sheet reaches the page behind it.")

        XCTAssertTrue(app.staticTexts["Nothing recorded"].waitForExistence(timeout: 5),
                      "Closing the sheet wrote an entry.")
    }

    @MainActor
    func testATallSheetScrollsAndASwipeDownFromItsTopClosesIt() throws {
        let app = launch(tab: "active", now: "2026-12-24", history: 0, sheet: "markPastDayPicker",
                         textSize: "UICTContentSizeCategoryAccessibilityXXXL")
        let friday = app.buttons["Friday, December 18, 2026"]
        XCTAssertTrue(friday.waitForExistence(timeout: 10), "The calendar is not open.")
        keepScreenshot(of: app, named: "mark-past-day-largest-text")

        let top = friday.frame.minY
        scroll(from: friday, by: -300)
        XCTAssertTrue(app.buttons["Cancel"].isHittable, "The header scrolls away with the content.")
        XCTAssertLessThan(friday.frame.minY, top, "The content of a tall sheet does not scroll.")

        // The first swipe scrolls the content back to its top, and the next one moves the sheet.
        // It is longer than the scroll above: on a slow machine the content starts to move only
        // after the finger has gone a part of the way.
        scroll(from: app.windows.firstMatch, at: 0.35, by: 500)
        XCTAssertTrue(friday.exists, "A swipe down on content scrolled down closes the sheet.")
        // On a slow machine the content is still on its way to the top here.
        let deadline = Date().addingTimeInterval(5)
        while abs(friday.frame.minY - top) > 1, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertEqual(friday.frame.minY, top, accuracy: 1, "A swipe down does not scroll the content back to its top.")
        swipeDown(from: app.windows.firstMatch, by: 280)
        XCTAssertTrue(friday.waitForNonExistence(timeout: 5), "A swipe down from the top does not close the sheet.")
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 5), "The history does not come back.")
    }

    @MainActor
    func testASwipeDownOnTheHeaderClosesASheetScrolledDown() throws {
        let app = launch(tab: "active", now: "2026-12-24", history: 0, sheet: "markPastDayPicker",
                         textSize: "UICTContentSizeCategoryAccessibilityXXXL")
        let friday = app.buttons["Friday, December 18, 2026"]
        XCTAssertTrue(friday.waitForExistence(timeout: 10), "The calendar is not open.")

        let top = friday.frame.minY
        scroll(from: friday, by: -300)
        XCTAssertLessThan(friday.frame.minY, top, "The content of a tall sheet does not scroll.")
        swipeDown(from: app.staticTexts["Mark a past day"].firstMatch, by: 280)
        XCTAssertTrue(friday.waitForNonExistence(timeout: 5), "A swipe down on the header does not close the sheet.")
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 5), "The history does not come back.")
    }

    @MainActor
    func testTheCalendarOfAWeekdayHabitOffersNoWeekend() throws {
        // Wake up on time is scheduled from Monday to Friday, from December 10.
        let app = launch(tab: "active", now: "2026-12-24", history: 2, sheet: "markPastDayPicker")

        let friday = app.buttons["Friday, December 18, 2026"]
        XCTAssertTrue(friday.waitForExistence(timeout: 10), "The calendar is not open.")
        XCTAssertTrue(friday.isEnabled, "The calendar does not offer a past Friday.")
        XCTAssertFalse(app.buttons["Saturday, December 19, 2026"].isEnabled, "The calendar offers a Saturday.")
        XCTAssertFalse(app.buttons["Sunday, December 20, 2026"].isEnabled, "The calendar offers a Sunday.")
        XCTAssertFalse(app.buttons["Wednesday, December 9, 2026"].isEnabled,
                       "The calendar offers a day before the habit's first day.")
        XCTAssertFalse(app.buttons["Previous month"].isEnabled, "The calendar goes before the first day's month.")
        XCTAssertFalse(app.buttons["Next month"].isEnabled, "The calendar goes past yesterday's month.")
        keepScreenshot(of: app, named: "mark-past-day-grey-days")
    }

    /// Opens the app on Habits with the demo habits in English, with a 24-hour clock, on
    /// `tab`, on the day `now`, with the history of the habit at `history` open when it is given,
    /// with `sheet` open when it is given, and at the system text size `textSize` when it is
    /// given.
    @MainActor
    private func launch(tab: String, now: String, history: Int? = nil, sheet: String? = nil,
                        textSize: String? = nil) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-startPage", "habits", "-seed", "demo", "-habitsTab", tab, "-now", now,
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US@hours=h23"]
        if let history {
            app.launchArguments += ["-history", String(history)]
        }
        if let sheet {
            app.launchArguments += ["-sheet", sheet]
        }
        if let textSize {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize]
        }
        app.launch()
        return app
    }

    /// Scrolls with a finger by `distance` points from the middle of `element`, or from the part
    /// `height` of its height, down when `distance` is positive. The finger stops before it
    /// lifts, so the content does not run on: how far it would run depends on the speed of the
    /// machine.
    @MainActor
    private func scroll(from element: XCUIElement, at height: CGFloat = 0.5, by distance: CGFloat) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: height))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                    withVelocity: .default, thenHoldForDuration: 0.5)
    }

    /// Drags a finger down by `distance` points from the middle of `element`, without a flick.
    @MainActor
    private func swipeDown(from element: XCUIElement, by distance: CGFloat) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                    withVelocity: .default, thenHoldForDuration: 0.1)
    }

    /// The element VoiceOver reads for the row of the habit `name`: its name and its lines.
    @MainActor
    private func row(named name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "\(name), "))
            .firstMatch
    }

    /// The first element whose label starts with `prefix`, such as a card VoiceOver reads as one
    /// element.
    @MainActor
    private func element(labelled prefix: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", prefix))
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
