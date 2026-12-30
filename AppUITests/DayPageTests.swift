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

    @MainActor
    private func keepScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "day-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
