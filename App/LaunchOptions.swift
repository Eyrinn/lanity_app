// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

/// The configuration the app was built in.
enum BuildConfiguration: Sendable {
    case debug
    case release

    /// The configuration of this build.
    static var current: BuildConfiguration {
        #if DEBUG
        .debug
        #else
        .release
        #endif
    }
}

/// How the app starts. A Debug build reads it from its launch arguments, so every designed
/// state can be opened in the simulator. A Release build ignores the arguments and always
/// starts the standard way.
///
/// The arguments:
/// - `-startPage more|day|habits`: the page the app opens on.
/// - `-now <ISO 8601>`: a fixed current moment, such as `2026-12-23T09:41:00Z`, or a date
///   alone, such as `2026-12-23`, which fixes that date in the device's time zone.
/// - `-seed empty|demo|demoCorrection|demoLongName|allDone|freeDay|longText`: a database in
///   memory in place of the database on the device: empty, or filled with synthetic habits.
///   `demoCorrection` also corrects today's value of the first habit, and `demoLongName` gives
///   the first habit a name of 40 characters. `allDone` reaches today's goal of every habit
///   scheduled today. `freeDay` schedules every active habit from Monday to Friday, so a
///   Saturday or a Sunday has none. `longText` gives the first habit a long name and Water a
///   value with a thousands separator.
/// - `-sheet settings|howToUse|about`: the settings sheet, open at launch. `howToUse` and
///   `about` also open the How to use or the About Lanity dialog over it.
/// - `-sheet newHabit`: the habit editor for a new habit, open over Habits at launch.
/// - `-sheet editHabit:<index>`: the habit editor for the active habit at `<index>`, counted
///   from 0 in the order of the Active tab. `deleteHabit:<index>` also opens the delete
///   confirmation over it.
/// - `-editorScroll schedule|manage`: the part of the habit editor scrolled to the top when it
///   opens.
/// - `-habitsTab active|archived`: the tab the Habits page opens on.
/// - `-history <index>`: the history of the habit at `<index>`, counted from 0 in the order of
///   the tab the Habits page opens on, open over Habits at launch.
///
/// An argument with a value it does not know is ignored.
struct LaunchOptions: Equatable, Sendable {
    /// The database to start from in place of the one on the device.
    enum Seed: String, Sendable {
        case empty
        case demo
        /// The demo habits, with today's value of the first habit corrected down after two taps.
        case demoCorrection
        /// The demo habits, with a name of 40 characters for the first habit.
        case demoLongName
        /// The demo habits, with today's goal of every habit scheduled today reached.
        case allDone
        /// The demo habits, scheduled from Monday to Friday only.
        case freeDay
        /// The demo habits, with a long name for the first habit and a long value for Water.
        case longText
    }

    /// A sheet that is open at launch.
    enum Sheet: Equatable, Sendable {
        case settings
        case howToUse
        case about
        case newHabit
        /// The editor of the active habit at this index, counted from 0.
        case editHabit(Int)
        /// The editor of the active habit at this index, with the delete confirmation open.
        case deleteHabit(Int)

        /// The sheet an argument names, such as `about` or `editHabit:2`, or nil for an
        /// argument it does not know.
        init?(argument: String) {
            switch argument {
            case "settings": self = .settings
            case "howToUse": self = .howToUse
            case "about": self = .about
            case "newHabit": self = .newHabit
            default:
                let parts = argument.split(separator: ":", omittingEmptySubsequences: false)
                guard parts.count == 2, let index = Int(parts[1]), index >= 0 else { return nil }
                switch parts[0] {
                case "editHabit": self = .editHabit(index)
                case "deleteHabit": self = .deleteHabit(index)
                default: return nil
                }
            }
        }

        /// Whether the sheet is the settings sheet, alone or with a dialog over it.
        var isSettings: Bool { self == .settings || dialog != nil }

        /// The dialog open over the settings sheet, or nil when there is none.
        var dialog: SettingsDialog? {
            switch self {
            case .howToUse: .howToUse
            case .about: .about
            default: nil
            }
        }

        /// The habit editor open over Habits, or nil when the sheet is not the editor.
        var editor: HabitEditorLaunch? {
            switch self {
            case .newHabit: .new
            case .editHabit(let index): .edit(index: index, confirmsDelete: false)
            case .deleteHabit(let index): .edit(index: index, confirmsDelete: true)
            default: nil
            }
        }
    }

    var startPage: Page = .start
    var now: Date?
    var seed: Seed?
    var sheet: Sheet?
    var editorScroll: HabitEditorSection?
    var habitsTab: HabitsTab = .active
    /// The habit whose history is open at launch, counted from 0 in the order of `habitsTab`.
    var history: Int?

    /// The standard start: Day, the device's clock and database, no sheet, and the Active tab
    /// on Habits.
    static let standard = LaunchOptions()

    init() {}

    init(arguments: [String], configuration: BuildConfiguration) {
        guard configuration == .debug else { return }
        let values = Self.values(in: arguments)
        startPage = values["-startPage"].flatMap(Page.init(rawValue:)) ?? .start
        now = values["-now"].flatMap(Self.moment)
        seed = values["-seed"].flatMap(Seed.init(rawValue:))
        sheet = values["-sheet"].flatMap(Sheet.init(argument:))
        editorScroll = values["-editorScroll"].flatMap(HabitEditorSection.init(rawValue:))
        habitsTab = values["-habitsTab"].flatMap(HabitsTab.init(rawValue:)) ?? .active
        history = values["-history"].flatMap(Int.init).flatMap { $0 >= 0 ? $0 : nil }
    }

    /// The habit editor a Debug launch opens over Habits, with the part it scrolls to.
    var editorLaunch: HabitEditorLaunch.Request? {
        sheet?.editor.map { HabitEditorLaunch.Request(editor: $0, scrollTo: editorScroll) }
    }

    /// The options of this launch.
    static var current: LaunchOptions {
        LaunchOptions(arguments: ProcessInfo.processInfo.arguments, configuration: .current)
    }

    /// Each argument that starts with `-`, with the argument after it as its value.
    private static func values(in arguments: [String]) -> [String: String] {
        var values: [String: String] = [:]
        for (name, value) in zip(arguments, arguments.dropFirst()) where name.hasPrefix("-") {
            values[name] = value
        }
        return values
    }

    /// A moment in ISO 8601: a date and a time with a time zone, or a date alone.
    ///
    /// A date alone is read as noon of that date in the device's time zone, which is the zone
    /// the app takes the current day in. Noon is later than the latest hour a new day can
    /// start, so the fixed day is that date for every day boundary.
    private static func moment(_ text: String) -> Date? {
        if let moment = try? Date(text, strategy: .iso8601) {
            return moment
        }
        guard let date = try? Date(text, strategy: .iso8601.year().month().day()) else {
            return nil
        }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        var components = utc.dateComponents([.year, .month, .day], from: date)
        components.hour = 12
        var local = Calendar(identifier: .gregorian)
        local.timeZone = .current
        return local.date(from: components)
    }
}

/// The habit editor a Debug launch opens over Habits.
enum HabitEditorLaunch: Equatable, Sendable {
    /// The editor for a new habit.
    case new
    /// The editor of the active habit at `index`, counted from 0 in the order of the Active
    /// tab, with the delete confirmation open over it when `confirmsDelete` is true.
    case edit(index: Int, confirmsDelete: Bool)

    /// The editor to open and the part of it scrolled to the top.
    struct Request: Equatable, Sendable {
        let editor: HabitEditorLaunch
        let scrollTo: HabitEditorSection?
    }
}
