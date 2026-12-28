// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI
import UIKit

/// The dialogs the settings sheet opens over itself.
enum SettingsDialog: String, Identifiable, Sendable {
    case howToUse
    case about

    var id: Self { self }
}

/// The sheet the settings button opens: the theme, the language, when a new day starts, the
/// first day of the week, and the How to use and About Lanity dialogs. Done closes it.
///
/// Each choice applies at once. The theme is kept by the app settings, and the hour a new day
/// starts and the first day of the week are saved to the habit store through them. The sheet
/// scrolls when its content is taller than the screen, as at the largest text sizes.
struct SettingsSheet: View {
    @Bindable private var settings: AppSettings
    private let sides: CGFloat
    @State private var dialog: SettingsDialog?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale

    /// - Parameters:
    ///   - settings: The preferences the sheet shows and changes.
    ///   - sides: The space between the edges of the screen and the content.
    ///   - dialog: A dialog that is open over the sheet when it appears.
    init(settings: AppSettings, sides: CGFloat = Tokens.Dimension.space24, dialog: SettingsDialog? = nil) {
        self.settings = settings
        self.sides = sides
        _dialog = State(initialValue: dialog)
    }

    var body: some View {
        VStack(spacing: Tokens.Dimension.space16) {
            SheetHeader("Settings", confirm: HeaderAction("Done") { dismiss() })
                .padding(.horizontal, sides)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Tokens.Dimension.space20) {
                    themeSection
                    generalSection
                    helpSection
                }
                .padding(.horizontal, sides)
                .padding(.bottom, Tokens.Dimension.space20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .padding(.top, Tokens.Dimension.space8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationBackground(Tokens.Theme.bgCanvas)
        .presentationDragIndicator(.hidden)
        .sheet(item: $dialog) { dialog in
            switch dialog {
            case .howToUse:
                HowToUseDialog()
            case .about:
                AboutDialog()
            }
        }
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            SectionHeader("Theme")
            SegmentedControl(selection: $settings.theme, options: AppSettings.Theme.allCases) { $0.title }
                .accessibilityLabel("Theme")
        }
    }

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            GroupedSection("General") {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    ListRow("Language", icon: .world, value: SettingsFormat.languageName(of: SettingsFormat.appLanguage))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the system Settings, where the language is chosen.")
                Menu {
                    Picker("New day starts at", selection: dayBoundaryHour) {
                        ForEach(0...CalendarSettings.latestDayBoundaryHour, id: \.self) { hour in
                            Text(verbatim: SettingsFormat.hour(hour)).tag(hour)
                        }
                    }
                } label: {
                    ListRow("New day starts at", icon: .clock,
                            value: SettingsFormat.hour(settings.calendarSettings.dayBoundaryHour))
                }
                .buttonStyle(.plain)
                Menu {
                    Picker("First day of week", selection: firstWeekday) {
                        ForEach(SettingsFormat.weekdays(startingOn: Calendar.current.firstWeekday), id: \.self) { day in
                            Text(verbatim: SettingsFormat.weekdayName(day, locale: locale)).tag(day)
                        }
                    }
                } label: {
                    ListRow("First day of week", icon: .calendar,
                            value: SettingsFormat.weekdayName(settings.calendarSettings.firstWeekday, locale: locale))
                }
                .buttonStyle(.plain)
            }
            Text("Steps logged before the new day starts count for the previous day.")
                .typography(Tokens.Typography.iOSFootnote)
                .foregroundStyle(Tokens.Theme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var helpSection: some View {
        GroupedSection("Help") {
            Button {
                dialog = .howToUse
            } label: {
                ListRow("How to use", icon: .handTap) { RowChevron() }
            }
            .buttonStyle(.plain)
            Button {
                dialog = .about
            } label: {
                ListRow("About Lanity", icon: .info) { RowChevron() }
            }
            .buttonStyle(.plain)
        }
    }

    /// The hour a new day starts. A choice applies at once and is saved to the habit store.
    private var dayBoundaryHour: Binding<Int> {
        Binding {
            settings.calendarSettings.dayBoundaryHour
        } set: { hour in
            Task { await settings.setDayBoundaryHour(hour) }
        }
    }

    /// The first day of the week. A choice applies at once and is saved to the habit store.
    private var firstWeekday: Binding<Weekday> {
        Binding {
            settings.calendarSettings.firstWeekday
        } set: { weekday in
            Task { await settings.setFirstWeekday(weekday) }
        }
    }
}

extension AppSettings.Theme {
    /// The name of the theme in the settings sheet.
    var title: LocalizedStringKey {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .system: "System"
        }
    }
}

/// How the settings sheet writes its values.
enum SettingsFormat {
    /// The hour a new day starts, as on a 24-hour clock: "00:00" to "06:00".
    static func hour(_ hour: Int) -> String {
        let digits = String(hour)
        return (hour < 10 ? "0" + digits : digits) + ":00"
    }

    /// The seven days of the week, from `firstWeekday`, 1 for Sunday, as a calendar orders
    /// them.
    static func weekdays(startingOn firstWeekday: Int) -> [Weekday] {
        let first = Weekday(rawValue: firstWeekday) ?? .monday
        return (0..<7).map { Weekday(rawValue: (first.rawValue - 1 + $0) % 7 + 1)! }
    }

    /// The name of `weekday` in the language of `locale`, with a capital first letter, such as
    /// "Monday", or its Ukrainian name in Ukrainian.
    static func weekdayName(_ weekday: Weekday, locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return capitalized(calendar.standaloneWeekdaySymbols[weekday.rawValue - 1], locale: locale)
    }

    /// The language the app runs in, such as "en" or "uk": the one the system chose from the
    /// languages the app declares.
    static var appLanguage: String {
        Bundle.main.preferredLocalizations.first ?? "en"
    }

    /// The name of a language in that language, with a capital first letter, such as
    /// "English", or the Ukrainian name of Ukrainian.
    static func languageName(of code: String) -> String {
        let locale = Locale(identifier: code)
        let name = locale.localizedString(forLanguageCode: code) ?? code
        return capitalized(name, locale: locale)
    }

    private static func capitalized(_ text: String, locale: Locale) -> String {
        guard let first = text.first else { return text }
        return String(first).uppercased(with: locale) + text.dropFirst()
    }
}

#Preview("Light") {
    SettingsSheet(settings: AppSettings())
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    SettingsSheet(settings: AppSettings())
        .preferredColorScheme(.dark)
}
