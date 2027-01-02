// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import Foundation
import LocalStore
import OSLog
import SwiftUI
import UIKit
import UserNotifications

/// The composition root: it opens the database, makes the app settings, reads the calendar
/// settings from the database, and passes the database, the app settings, the calendar settings,
/// the clock and the notification permission to the pages through the environment. It also
/// tells the reminder scheduler when to rebuild the reminders.
@main
struct LanityApp: App {
    private let launch: LaunchOptions
    private let store: (any HabitStoring)?
    private let clock: AppClock
    private let reminders: ReminderScheduler
    private let pageRequest: PageRequest
    private let reminderTaps: ReminderTaps
    private let notificationPermission: any NotificationPermission
    @State private var settings: AppSettings
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let launch = LaunchOptions.current
        self.launch = launch
        let store = Self.openStore(for: launch)
        self.store = store
        let clock = launch.now.map(AppClock.fixed) ?? .system
        self.clock = clock
        let settings = AppSettings(store: store)
        _settings = State(initialValue: settings)
        reminders = ReminderScheduler(store: store, settings: settings, clock: clock)
        let pageRequest = PageRequest()
        self.pageRequest = pageRequest
        // Set before the app finishes launching: a tap that launched the app is reported then.
        reminderTaps = ReminderTaps(pageRequest: pageRequest)
        UNUserNotificationCenter.current().delegate = reminderTaps
        notificationPermission = launch.notifications.map(FixedNotificationPermission.init)
            ?? SystemNotificationPermission()
    }

    var body: some Scene {
        WindowGroup {
            RootView(startPage: launch.startPage, sheet: launch.sheet, habitsTab: launch.habitsTab,
                     editorLaunch: launch.editorLaunch, historyLaunch: launch.history)
                .environment(\.habitStore, store)
                .environment(\.clock, clock)
                .environment(\.notificationPermission, notificationPermission)
                .environment(settings)
                .environment(pageRequest)
                .environment(\.calendarSettings, settings.calendarSettings)
                .onChange(of: settings.theme, initial: true) { _, theme in
                    Self.apply(theme)
                }
                .task {
                    await settings.loadCalendarSettings()
                    await seedDemoHabits()
                    await reminders.followStore()
                }
                .onChange(of: settings.calendarSettings) {
                    Task { await reminders.rebuild() }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await reminders.rebuild() }
            case .background:
                reminders.rebuildBeforeSuspension()
                ReminderRefresh.schedule()
            default:
                break
            }
        }
        .backgroundTask(.appRefresh(ReminderRefresh.taskIdentifier)) {
            ReminderRefresh.schedule()
            await reminders.rebuild()
        }
    }

    /// Draws every window of the app, and the sheets shown in them, in `theme`, at once.
    ///
    /// The theme is set on the windows rather than as a preferred colour scheme of the root
    /// view: a sheet that is open does not take a new preferred colour scheme from the root,
    /// and a forced one is not undone when the theme goes back to System.
    private static func apply(_ theme: AppSettings.Theme) {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.overrideUserInterfaceStyle = theme.interfaceStyle
            }
        }
    }

    private static let logger = Logger(subsystem: "app.lanity.ios", category: "database")

    /// The database file in Application Support, or a database in memory when a Debug launch
    /// asked for a seed. Nil when the database cannot be opened.
    private static func openStore(for launch: LaunchOptions) -> (any HabitStoring)? {
        do {
            if launch.seed != nil {
                return try LocalDatabase.inMemory()
            }
            let folder = try FileManager.default.url(for: .applicationSupportDirectory,
                                                     in: .userDomainMask,
                                                     appropriateFor: nil, create: true)
            return try LocalDatabase(url: folder.appending(path: "Lanity.sqlite"))
        } catch {
            logger.error("The database could not be opened: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Fills the database in memory with the synthetic habits when a Debug launch asked for
    /// `-seed demo` or one of its variants. Does nothing otherwise.
    private func seedDemoHabits() async {
        #if DEBUG
        guard let seed = launch.seed, seed != .empty, let store else { return }
        do {
            let moment = clock.now
            let today = try await store.calendarSettings().day(of: moment, in: .current)
            try await DemoHabits.add(to: store, today: today, at: moment, variant: seed)
        } catch {
            Self.logger.error("The demo habits could not be added: \(String(describing: error), privacy: .public)")
        }
        #endif
    }
}
