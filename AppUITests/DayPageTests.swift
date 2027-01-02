// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import XCTest

/// Taps + on a Day card as a person does, with the demo habits on a fixed Thursday.
final class DayPageTests: XCTestCase {
    /// Teeth has 1 of its 2 times. One tap on its + reaches the goal: the card moves below the
    /// Done header, and "Done today" grows from 3 to 4. A screenshot before and after is kept
    /// with the test result.
    @MainActor
    func testATapThatReachesTheGoalMovesTheCardToDone() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let app = XCUIApplication()
        app.launchArguments = ["-seed", "demo", "-now", "2026-12-24",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let summary = app.staticTexts["Done today: 3 of 6"]
        XCTAssertTrue(summary.waitForExistence(timeout: 10), "The summary is not on the screen.")
        let teeth = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND label == %@", "dayCard", "Teeth 2×"))
            .firstMatch
        XCTAssertTrue(teeth.exists, "The Teeth card is not on the screen.")
        XCTAssertTrue((teeth.value as? String)?.hasPrefix("1 / 2 times") ?? false)
        let doneHeader = app.staticTexts["Done"]
        XCTAssertLessThan(teeth.frame.minY, doneHeader.frame.minY, "Teeth is not above Done.")
        keepScreenshot(of: app, named: "before")

        // The + is the 40-point button at the end of the card's top row.
        teeth.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0))
            .withOffset(CGVector(dx: -32, dy: 34))
            .tap()

        XCTAssertTrue(app.staticTexts["Done today: 4 of 6"].waitForExistence(timeout: 5),
                      "Done today did not grow by one.")
        let moved = NSPredicate { _, _ in teeth.frame.minY > doneHeader.frame.minY }
        expectation(for: moved, evaluatedWith: nil)
        waitForExpectations(timeout: 5)
        XCTAssertTrue((teeth.value as? String)?.hasPrefix("2 / 2 times") ?? false)
        keepScreenshot(of: app, named: "after")
    }

    /// The page keeps 24 points from each side of the screen, as the other pages do on a phone
    /// with a Home indicator, and the end of its content stays at least 40 points above the
    /// bottom edge, clear of the Home indicator.
    ///
    /// The test runs at the largest accessibility text size. There the demo page is taller than
    /// the screen, so at the end of the scroll only the bottom inset keeps the last card off
    /// the bottom edge.
    @MainActor
    func testThePageKeepsItsInsetsFromTheEdgesOfTheScreen() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let app = XCUIApplication()
        app.launchArguments = ["-seed", "demo", "-now", "2026-12-24",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-UIPreferredContentSizeCategoryName",
                               "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()

        let summary = app.staticTexts["Done today: 3 of 6"]
        XCTAssertTrue(summary.waitForExistence(timeout: 10), "The summary is not on the screen.")
        let screen = app.windows.firstMatch.frame
        let sides: CGFloat = 24
        let bottom: CGFloat = 40
        XCTAssertGreaterThanOrEqual(summary.frame.minX - screen.minX, sides - 0.5,
                                    "The summary starts closer than 24 points to the left edge.")

        let cards = app.descendants(matching: .any).matching(identifier: "dayCard")
        XCTAssertGreaterThan(cards.count, 0, "No card is on the screen.")
        let first = cards.element(boundBy: 0)
        XCTAssertGreaterThanOrEqual(first.frame.minX - screen.minX, sides - 0.5,
                                    "A card starts closer than 24 points to the left edge.")
        XCTAssertGreaterThanOrEqual(screen.maxX - first.frame.maxX, sides - 0.5,
                                    "A card ends closer than 24 points to the right edge.")

        // The last card starts below the screen, so the page has to scroll to show it.
        let last = cards.element(boundBy: cards.count - 1)
        XCTAssertGreaterThan(last.frame.maxY, screen.maxY,
                             "The page fits on the screen, so it cannot show the bottom inset.")

        // Swipe up until the last card stops moving: that is the end of the scroll.
        var lastEnd = last.frame.maxY
        for _ in 0..<12 {
            app.swipeUp()
            let end = last.frame.maxY
            if abs(end - lastEnd) < 0.5 { break }
            lastEnd = end
        }
        XCTAssertLessThanOrEqual(last.frame.maxY, screen.maxY - bottom + 0.5,
                                 "The last card ends closer than 40 points to the bottom edge.")
    }

    @MainActor
    private func keepScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "day-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
