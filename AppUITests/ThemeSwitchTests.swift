// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import CoreGraphics
import XCTest

/// Chooses a theme in the settings sheet on a light device, as a person does, and checks the
/// colours the app is drawn in. The colour is read from screenshots: a strip of the sheet's
/// background at its left edge, and the same strip of the page.
///
/// Each test opens the app once. A test that opened it a second time was stopped by the test
/// runner on some machines, so the theme kept across a restart has a test of its own.
final class ThemeSwitchTests: XCTestCase {
    /// The brightness, from 0 to 1, that separates the light colours from the dark ones.
    private let darkBelow = 0.5

    /// Dark makes the open sheet and the page under it dark at once, and System makes the app
    /// follow the light device again.
    @MainActor
    func testChoosingDarkSwitchesTheAppAtOnce() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let app = XCUIApplication()
        app.launchArguments = [
            "-seed", "empty", "-sheet", "settings", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()

        // Start from Light, whatever an earlier run left chosen.
        let light = app.buttons["Light"]
        XCTAssertTrue(light.waitForExistence(timeout: 10), "The settings sheet is not on the screen.")
        light.tap()
        try waitUntil(app, isDark: false, named: "sheet-light")

        // The sheet that is open turns dark at once.
        app.buttons["Dark"].tap()
        try waitUntil(app, isDark: true, named: "sheet-dark-at-once")

        // So does the page under it.
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Dark"].waitForNonExistence(timeout: 5), "The settings sheet did not close.")
        try waitUntil(app, isDark: true, named: "page-dark-at-once")

        // System follows the light device again. It also leaves the app as the tests after this
        // one expect it.
        app.buttons["Settings"].tap()
        let system = app.buttons["System"]
        XCTAssertTrue(system.waitForExistence(timeout: 5), "The settings sheet did not open.")
        system.tap()
        try waitUntil(app, isDark: false, named: "sheet-system")
    }

    /// The app opens dark on a light device when Dark is the theme it keeps. The launch argument
    /// stands for the value a choice saved: `theChosenThemeSurvivesARestart` shows that a choice
    /// is saved and read again.
    @MainActor
    func testAKeptDarkThemeOpensTheAppDark() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let app = XCUIApplication()
        app.launchArguments = [
            "-seed", "empty", "-theme", "dark", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()

        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10), "The page is not on the screen.")
        try waitUntil(app, isDark: true, named: "page-dark-at-launch")

        settings.tap()
        XCTAssertTrue(app.buttons["Dark"].waitForExistence(timeout: 5), "The settings sheet did not open.")
        try waitUntil(app, isDark: true, named: "sheet-dark-at-launch")
    }

    /// Waits until the left edge of the screen is dark, or light, then keeps a screenshot with
    /// the test result under `name`.
    @MainActor
    private func waitUntil(_ app: XCUIApplication, isDark: Bool, named name: String) throws {
        var brightness = Double.nan
        let deadline = Date.now.addingTimeInterval(5)
        repeat {
            brightness = try edgeBrightness(of: app.screenshot())
            if (brightness < darkBelow) == isDark { break }
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.2))
        } while Date.now < deadline

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        XCTAssertEqual(
            brightness < darkBelow, isDark,
            "The screen is \(isDark ? "not dark" : "not light") at \(name): its edge has brightness \(brightness)."
        )
    }

    /// The mean brightness of a narrow strip at the left edge of the screen, halfway down. The
    /// sheet and the pages keep their content 16 points or more from that edge, so the strip
    /// shows only their background.
    @MainActor
    private func edgeBrightness(of screenshot: XCUIScreenshot) throws -> Double {
        let image = try XCTUnwrap(screenshot.image.cgImage, "The screenshot has no bitmap.")
        let scale = Double(image.width) / screenshot.image.size.width
        let strip = CGRect(
            x: 4 * scale, y: Double(image.height) / 2 - 20 * scale,
            width: 8 * scale, height: 40 * scale
        ).integral
        let cropped = try XCTUnwrap(image.cropping(to: strip), "The strip is outside the screenshot.")

        var pixel = [UInt8](repeating: 0, count: 4)
        let drawn = pixel.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(cropped, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        XCTAssertTrue(drawn, "The strip could not be measured.")
        let red = Double(pixel[0]), green = Double(pixel[1]), blue = Double(pixel[2])
        return (0.2126 * red + 0.7152 * green + 0.0722 * blue) / 255
    }
}
