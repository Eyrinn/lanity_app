// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

/// Opens a habit's history from Habits with the synthetic demo habits, goes back, opens the
/// editor from it, and restores an archived habit from its history. A screenshot of each
/// history is kept with the test result.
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

    /// Recording a past day is not built yet, so the history offers no "Mark a past day" button
    /// that a tap would leave without an effect.
    @MainActor
    func testAnActiveHabitsHistoryShowsNoMarkAPastDayButtonWhileItRecordsNothing() throws {
        let app = launch(tab: "active", now: "2026-12-24", history: 0)

        XCTAssertTrue(app.staticTexts["Today, Thu, Dec 24"].waitForExistence(timeout: 10),
                      "The history of Teeth 2× is not open.")
        XCTAssertFalse(app.buttons["Mark a past day"].exists,
                       "An active habit's history shows Mark a past day, which records nothing.")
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

    /// Opens the app on Habits with the demo habits in English, with a 24-hour clock, on
    /// `tab`, on the day `now`, with the history of the habit at `history` open when it is given.
    @MainActor
    private func launch(tab: String, now: String, history: Int? = nil) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-startPage", "habits", "-seed", "demo", "-habitsTab", tab, "-now", now,
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US@hours=h23"]
        if let history {
            app.launchArguments += ["-history", String(history)]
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
