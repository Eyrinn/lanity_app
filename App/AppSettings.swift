// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import Observation
import OSLog
import SwiftUI

/// The preferences of the app.
///
/// The theme is kept in `UserDefaults`, so it survives a restart. The calendar settings, the
/// hour a new day starts and the first day of the week, are kept by the habit store. The store
/// does not report a change, so this model keeps the current calendar settings in memory: it
/// reads them from the store at launch, and a change applies here at once and is saved to the
/// store.
@MainActor
@Observable
final class AppSettings {
    /// The colours the app is drawn in.
    enum Theme: String, CaseIterable, Sendable {
        case light
        case dark
        /// The appearance the device is set to.
        case system

        /// The colour scheme to force on the app, or nil to follow the device.
        var colorScheme: ColorScheme? {
            switch self {
            case .light: .light
            case .dark: .dark
            case .system: nil
            }
        }
    }

    /// The theme the user chose. System until the user chooses another one.
    var theme: Theme {
        didSet { defaults.set(theme.rawValue, forKey: Self.themeKey) }
    }

    /// When a new day starts and which day starts the week. Until the store is read, the
    /// defaults for the device's calendar.
    private(set) var calendarSettings: CalendarSettings

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let store: (any HabitStoring)?

    static let themeKey = "theme"

    private static let logger = Logger(subsystem: "app.lanity.ios", category: "settings")

    /// - Parameters:
    ///   - defaults: Where the theme is kept.
    ///   - store: Where the calendar settings are kept. With no store, a change of the
    ///     calendar settings applies until the app quits and is not saved.
    ///   - calendar: The calendar whose first weekday is the default first day of the week.
    init(defaults: UserDefaults = .standard, store: (any HabitStoring)? = nil,
         calendar: Calendar = .current) {
        self.defaults = defaults
        self.store = store
        theme = defaults.string(forKey: Self.themeKey).flatMap(Theme.init(rawValue:)) ?? .system
        calendarSettings = CalendarSettings.defaults(for: calendar)
    }

    /// Reads the calendar settings from the store. Keeps the current ones when there is no
    /// store or the store cannot be read.
    func loadCalendarSettings() async {
        guard let store else { return }
        do {
            calendarSettings = try await store.calendarSettings()
        } catch {
            Self.logger.error("The calendar settings could not be read: \(String(describing: error), privacy: .public)")
        }
    }

    /// Sets the hour a new day starts, from 0 to 6, and saves it to the store.
    func setDayBoundaryHour(_ hour: Int) async {
        await setCalendarSettings(CalendarSettings(dayBoundaryHour: hour,
                                                   firstWeekday: calendarSettings.firstWeekday))
    }

    /// Sets the first day of the week and saves it to the store.
    func setFirstWeekday(_ weekday: Weekday) async {
        await setCalendarSettings(CalendarSettings(dayBoundaryHour: calendarSettings.dayBoundaryHour,
                                                   firstWeekday: weekday))
    }

    /// Applies `settings` at once, then saves them to the store. When the store refuses the
    /// save, the settings before the change apply again, so the app shows what the store keeps.
    private func setCalendarSettings(_ settings: CalendarSettings) async {
        let previous = calendarSettings
        guard settings != previous else { return }
        calendarSettings = settings
        guard let store else { return }
        do {
            try await store.saveCalendarSettings(settings)
        } catch {
            Self.logger.error("The calendar settings could not be saved: \(String(describing: error), privacy: .public)")
            if calendarSettings == settings {
                calendarSettings = previous
            }
        }
    }
}
