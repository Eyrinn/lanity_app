// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
@testable import Lanity
import Testing

@Test func theNewDayHoursReadAsOnATwentyFourHourClock() {
    let hours = (0...CalendarSettings.latestDayBoundaryHour).map(SettingsFormat.hour)
    #expect(hours == ["00:00", "01:00", "02:00", "03:00", "04:00", "05:00", "06:00"])
}

@Test func theWeekdaysStartOnTheCalendarsFirstWeekday() {
    #expect(SettingsFormat.weekdays(startingOn: 2)
        == [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday])
    #expect(SettingsFormat.weekdays(startingOn: 1)
        == [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday])
    #expect(SettingsFormat.weekdays(startingOn: 7).first == .saturday)
}

@Test func aWeekdayIsNamedInTheAppsLanguageWithACapitalLetter() {
    // The Ukrainian names are written as Unicode escapes, so the source stays in English.
    #expect(SettingsFormat.weekdayName(.monday, locale: Locale(identifier: "en_US")) == "Monday")
    #expect(SettingsFormat.weekdayName(.sunday, locale: Locale(identifier: "en_US")) == "Sunday")
    #expect(SettingsFormat.weekdayName(.monday, locale: Locale(identifier: "uk_UA")) == "\u{041F}\u{043E}\u{043D}\u{0435}\u{0434}\u{0456}\u{043B}\u{043E}\u{043A}")
}

@Test func aLanguageIsNamedInThatLanguage() {
    // The Ukrainian name is written as Unicode escapes, so the source stays in English.
    #expect(SettingsFormat.languageName(of: "en") == "English")
    #expect(SettingsFormat.languageName(of: "uk") == "\u{0423}\u{043A}\u{0440}\u{0430}\u{0457}\u{043D}\u{0441}\u{044C}\u{043A}\u{0430}")
}

@MainActor
@Test func theHowToUseAndAboutSheetsOpenTheirDialogsOverTheSettings() {
    #expect(LaunchOptions.Sheet.settings.dialog == nil)
    #expect(LaunchOptions.Sheet.howToUse.dialog == .howToUse)
    #expect(LaunchOptions.Sheet.about.dialog == .about)
}

@MainActor
@Test func theGuideHasItsFiveSteps() {
    #expect(HowToUseDialog.steps.map(\.emoji) == ["🌱", "👆", "✅", "🗓️", "👉"])
}

@Test func theAboutDialogReadsTheVersionAndTheBuildFromTheBundle() {
    let version = AppVersion(info: ["CFBundleShortVersionString": "1.2", "CFBundleVersion": "34"])
    #expect(version == AppVersion(info: ["CFBundleShortVersionString": "1.2", "CFBundleVersion": "34"]))
    #expect(version.version == "1.2")
    #expect(version.build == "34")
}

@MainActor
@Test func theAboutLinksOpenThePublicRepositoryAndTheLicense() {
    #expect(AboutDialog.sourceCodeURL.absoluteString == "https://github.com/Eyrinn/lanity_app")
    #expect(AboutDialog.licenseURL.absoluteString == "https://mozilla.org/MPL/2.0/")
}
