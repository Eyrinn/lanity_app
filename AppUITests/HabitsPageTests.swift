// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

/// Opens the Habits page with the synthetic demo habits, as a person sees it, and restores an
/// archived habit. A screenshot of each tab is kept with the test result.
final class HabitsPageTests: XCTestCase {
    @MainActor
    func testTheActiveTabListsTheDemoHabitsInTheirOrder() throws {
        let app = launch(tab: "active")

        XCTAssertTrue(app.buttons["Active · 7"].waitForExistence(timeout: 10), "The Active tab does not count 7 habits.")
        XCTAssertTrue(app.buttons["Archived · 2"].exists, "The Archived tab does not count 2 habits.")
        XCTAssertTrue(app.staticTexts["Tap a habit for its history. Drag ≡ to reorder."].exists
            || app.staticTexts["Tap a habit for its history. To reorder, use the Move up and Move down actions."].exists,
                      "The hint of the Active tab is not shown.")
        let run = row(named: "Run", in: app)
        XCTAssertTrue(run.exists, "The Run row is not shown.")
        XCTAssertTrue(run.label.contains("Tue, Sat · 1 time · 2 of 2 a week"),
                      "The Run row reads \(run.label).")
        keepScreenshot(of: app, named: "habits-active")
    }

    @MainActor
    func testRestoreMovesAnArchivedHabitToTheEndOfTheActiveTab() throws {
        let app = launch(tab: "archived")

        let restore = app.buttons["Restore Guitar practice"]
        XCTAssertTrue(restore.waitForExistence(timeout: 10), "Guitar practice has no Restore button.")
        keepScreenshot(of: app, named: "habits-archived")
        restore.tap()

        XCTAssertTrue(app.buttons["Archived · 1"].waitForExistence(timeout: 5), "The Archived tab does not count 1 habit.")
        app.buttons["Active · 8"].tap()
        let guitar = row(named: "Guitar practice", in: app)
        XCTAssertTrue(guitar.waitForExistence(timeout: 5), "Guitar practice is not on the Active tab.")
        let run = row(named: "Run", in: app)
        XCTAssertGreaterThan(guitar.frame.minY, run.frame.minY, "Guitar practice is not after the last active habit.")
        keepScreenshot(of: app, named: "habits-restored")
    }

    @MainActor
    func testALongPressAndADragMoveTheThirdHabitToTheTop() throws {
        let app = launch(tab: "active")

        // Wait for the tab, then find each row as its list cell. The cell is the whole row that
        // the list drags, handle included, so its frame shows where the row is before and after.
        XCTAssertTrue(app.buttons["Active · 7"].waitForExistence(timeout: 10), "The Active tab is not shown.")
        let third = cell(of: "Wake up on time", in: app)
        let first = cell(of: "Teeth 2×", in: app)
        XCTAssertTrue(third.waitForExistence(timeout: 10), "The Wake up on time row is not shown.")
        XCTAssertTrue(first.exists, "The Teeth 2× row is not shown.")
        XCTAssertLessThan(first.frame.minY, third.frame.minY, "Teeth 2× is not above Wake up on time.")

        // A long press on the row lifts it, and the drag puts it above the first row. Right
        // after launch the list can still be settling, and a press then does not lift the row.
        // So the test waits until the row can be touched and stays where it is, and then
        // presses once: a press that the list ignores still fails below.
        XCTAssertTrue(third.waitUntilSettled(timeout: 10), "The Wake up on time row does not settle.")
        let window = app.windows.firstMatch
        let origin = window.coordinate(withNormalizedOffset: .zero)
        let x = third.frame.midX
        let start = origin.withOffset(CGVector(dx: x, dy: third.frame.midY))
        let end = origin.withOffset(CGVector(dx: x, dy: first.frame.minY))
        start.press(forDuration: 1.0, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)

        let deadline = Date().addingTimeInterval(5)
        while third.frame.minY > first.frame.minY, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertLessThan(third.frame.minY, first.frame.minY,
                          "Wake up on time did not move above Teeth 2× after a long press and a drag.")
    }

    @MainActor
    func testTheSummaryOfAnActiveHabitWrapsInsteadOfBeingCut() throws {
        // At this text size the summary of Reading needs more than one line.
        let app = launch(tab: "archived", textSize: "UICTContentSizeCategoryXXXL")

        // The archived row of No sweets shows two lines under the name: its daily goal and the
        // day it was archived, each on one line.
        let sweets = cell(of: "No sweets", in: app)
        XCTAssertTrue(sweets.waitForExistence(timeout: 10), "The No sweets row is not shown.")
        let twoLines = sweets.frame.height
        app.buttons["Active · 7"].tap()

        let reading = cell(of: "Reading", in: app)
        XCTAssertTrue(reading.waitForExistence(timeout: 5), "The Reading row is not shown.")
        XCTAssertGreaterThanOrEqual(reading.frame.height, twoLines - 1,
                                    "The summary of Reading is cut to one line.")
    }

    @MainActor
    func testTheArchiveDateStaysWhenTheDailyGoalOfAnArchivedHabitWraps() throws {
        // At this text size the daily goal of Guitar practice needs two lines beside its
        // Restore button, and the daily goal of No sweets needs one.
        let app = launch(tab: "archived", textSize: "UICTContentSizeCategoryXXXL")

        let guitar = cell(of: "Guitar practice", in: app)
        let sweets = cell(of: "No sweets", in: app)
        XCTAssertTrue(guitar.waitForExistence(timeout: 10), "The Guitar practice row is not shown.")
        XCTAssertTrue(sweets.exists, "The No sweets row is not shown.")
        keepScreenshot(of: app, named: "habits-archived-xxxl")
        XCTAssertGreaterThan(guitar.frame.height, sweets.frame.height + 1,
                             "The archive date of Guitar practice is cut off under its daily goal.")
    }

    /// Opens the app on Habits with the demo habits in English, on `tab`, at `textSize` when
    /// it is given.
    @MainActor
    private func launch(tab: String, textSize: String? = nil) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-startPage", "habits", "-seed", "demo", "-habitsTab", tab,
                               "-now", "2026-12-23", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if let textSize {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize]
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

    /// The list cell that holds the row of the habit `name`.
    @MainActor
    private func cell(of name: String, in app: XCUIApplication) -> XCUIElement {
        app.cells.containing(NSPredicate(format: "label BEGINSWITH %@", "\(name), ")).firstMatch
    }

    @MainActor
    private func keepScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    /// Waits until the element can be touched and its frame has not moved for one second, or
    /// until `timeout` seconds pass.
    @MainActor
    func waitUntilSettled(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        var frame = CGRect.null
        var stillSince = Date()
        while Date() < deadline {
            let now = isHittable ? self.frame : CGRect.null
            if now.isNull || now != frame {
                frame = now
                stillSince = Date()
            } else if Date().timeIntervalSince(stillSince) >= 1 {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
    }
}
