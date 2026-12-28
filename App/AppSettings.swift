// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import Observation
import OSLog
import SwiftUI
import UIKit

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

        /// The interface style to force on the app's windows, or unspecified to follow the
        /// device.
        var interfaceStyle: UIUserInterfaceStyle {
            switch self {
            case .light: .light
            case .dark: .dark
            case .system: .unspecified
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
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var hasReadCalendarSettings = false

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
        self.calendar = calendar
        theme = defaults.string(forKey: Self.themeKey).flatMap(Theme.init(rawValue:)) ?? .system
        calendarSettings = CalendarSettings.defaults(for: calendar)
    }

    /// Reads the calendar settings from the store. A first weekday the user never chose is the
    /// first weekday of this model's calendar. Keeps the current settings when there is no
    /// store or the store cannot be read.
    func loadCalendarSettings() async {
        guard let store else { return }
        do {
            calendarSettings = try await store.calendarSettings(for: calendar)
            hasReadCalendarSettings = true
        } catch {
            Self.logger.error("The calendar settings could not be read: \(String(describing: error), privacy: .public)")
        }
    }

    /// Reads the calendar settings from the store unless they were read before. For work that
    /// can start before the first page is shown, or with no page at all.
    func loadCalendarSettingsIfNeeded() async {
        guard !hasReadCalendarSettings else { return }
        await loadCalendarSettings()
    }

    /// Sets the hour a new day starts, from 0 to 6, and saves only the hour to the store, so a
    /// first weekday the user never chose keeps following the device's calendar.
    func setDayBoundaryHour(_ hour: Int) async {
        await setCalendarSettings(CalendarSettings(dayBoundaryHour: hour,
                                                   firstWeekday: calendarSettings.firstWeekday),
                                  saving: .dayBoundaryHour)
    }

    /// Sets the first day of the week and saves it to the store as the user's choice.
    func setFirstWeekday(_ weekday: Weekday) async {
        await setCalendarSettings(CalendarSettings(dayBoundaryHour: calendarSettings.dayBoundaryHour,
                                                   firstWeekday: weekday),
                                  saving: .all)
    }

    /// What a change saves to the store.
    private enum CalendarSave {
        /// The hour a new day starts, and nothing else.
        case dayBoundaryHour
        /// The hour and the first weekday, the first weekday as the user's choice.
        case all
    }

    /// Applies `settings` at once, then saves to the store what `save` names. When the store
    /// refuses the save, the settings before the change apply again, so the app shows what the
    /// store keeps.
    ///
    /// A first weekday equal to the one shown is saved too: the one shown can be the device's
    /// default, and choosing it makes it the user's choice, which a later change of the device
    /// calendar does not move.
    private func setCalendarSettings(_ settings: CalendarSettings, saving save: CalendarSave) async {
        let previous = calendarSettings
        if save == .dayBoundaryHour, settings == previous { return }
        calendarSettings = settings
        guard let store else { return }
        do {
            switch save {
            case .dayBoundaryHour:
                try await store.saveDayBoundaryHour(settings.dayBoundaryHour)
            case .all:
                try await store.saveCalendarSettings(settings)
            }
        } catch {
            Self.logger.error("The calendar settings could not be saved: \(String(describing: error), privacy: .public)")
            if calendarSettings == settings {
                calendarSettings = previous
            }
        }
    }
}
