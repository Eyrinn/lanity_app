// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// The page the app opens on: today's date, how many of today's habits are done, and a card
/// per active habit scheduled today, in the order of the Habits page.
///
/// The cards still short of their daily goal come first. A + on one adds a step, or only what
/// remains to the goal when that is less than the step, with a light haptic, and a success
/// haptic when the goal is reached. A habit that reached today's goal moves to the Done section
/// below, which shows its count; once every habit of the day is done, a banner says so above
/// it. A card moves between the sections with the default animation.
///
/// With no active habits the page welcomes the user and says how to move between the pages;
/// with active habits but none scheduled today it shows a free day. Neither has a button.
///
/// The page shows the new day when the day boundary passes and when the app comes back to the
/// foreground, so a page left open overnight starts the new day at zero. The whole page
/// scrolls under the top bar.
struct DayPage: View {
    @State private var model: DayModel
    /// The moment the page last read the clock. The page shows the day it counts for.
    @State private var now: Date?
    /// Counts the steps recorded, so each one plays a light haptic.
    @State private var steps = 0
    /// Counts the goals reached, so each one plays a success haptic.
    @State private var goalsReached = 0
    private let sides: CGFloat
    private let bottom: CGFloat

    @Environment(\.calendarSettings) private var calendarSettings
    @Environment(\.clock) private var clock
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    /// - Parameters:
    ///   - store: The habits on the device. With no store, the page shows no habits.
    ///   - sides: The space between the edges of the screen and the page's content.
    ///   - bottom: The space between the bottom edge of the screen and the page's content,
    ///     which keeps the end of the scroll clear of the Home indicator.
    init(store: (any HabitStoring)?, sides: CGFloat = Tokens.Dimension.space24, bottom: CGFloat = 0) {
        _model = State(initialValue: DayModel(store: store))
        self.sides = sides
        self.bottom = bottom
    }

    var body: some View {
        let today = calendarSettings.day(of: now ?? clock.now, in: .current)
        let content = model.content(on: today, settings: calendarSettings)
        Group {
            if model.isLoaded && content.scheduledCount == 0 {
                emptyPage(today: today, content: content)
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: Tokens.Dimension.space20) {
                        header(today: today, content: content)
                        habits(content)
                    }
                    .animation(.default, value: content)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, sides)
        .padding(.bottom, bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await model.follow() }
        .task(id: calendarSettings) { await followDays() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = clock.now }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: steps)
        .sensoryFeedback(.success, trigger: goalsReached)
    }

    // MARK: - The header

    private func header(today: Day, content: DayContent) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
            title(today)
            if content.scheduledCount > 0 {
                Text(verbatim: text.summary(done: content.done.count, of: content.scheduledCount))
                    .subtitleStyle()
                // With the gap of the stack, the bar sits 12 points below the summary.
                ProgressBar(value: content.doneFraction)
                    .padding(.top, Tokens.Dimension.space8)
            } else if model.isLoaded {
                Text(content.hasActiveHabits ? "Nothing scheduled today" : "No habits yet")
                    .subtitleStyle()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func title(_ today: Day) -> some View {
        Text(verbatim: text.title(of: today))
            .dayTypography(Tokens.Typography.displayTitle)
            .foregroundStyle(Tokens.Theme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - The cards

    @ViewBuilder private func habits(_ content: DayContent) -> some View {
        if content.isAllDone {
            AllDoneBanner()
        } else if !content.pending.isEmpty {
            VStack(spacing: Tokens.Dimension.space8) {
                ForEach(content.pending) { habit in
                    card(habit)
                }
            }
        }
        if !content.done.isEmpty {
            VStack(spacing: Tokens.Dimension.space8) {
                SectionHeader(LocalizedStringKey(doneTitle), icon: .checkmark,
                              trailing: content.done.count.formatted(.number.locale(locale)))
                ForEach(content.done) { habit in
                    card(habit)
                }
            }
        }
    }

    private func card(_ habit: DayHabit) -> some View {
        DayHabitCard(habit: habit, text: text) {
            Task { await addStep(to: habit.id) }
        }
        .transition(.opacity)
    }

    /// The title of the Done section. The app's strings already hold "Done" as the button
    /// that closes a sheet, which another language may translate differently, so the section
    /// has its own key. `SectionHeader` looks its title up again. In English the translated
    /// title is "Done", which is the key of that button, so the second lookup finds it: the
    /// English title stays "Done" only while that button's English text is "Done" too. In
    /// another language the translated title is not a key, so it is shown as it is.
    private var doneTitle: String {
        String(localized: "Done section", defaultValue: "Done", bundle: .main, locale: locale,
               comment: "The header of the section of habits that reached today's goal on Day.")
    }

    // MARK: - The empty states

    /// The header and the empty state, centred in the space under the header. When they do not
    /// fit, as at the largest text sizes, they scroll, with space above and below the empty
    /// state.
    private func emptyPage(today: Day, content: DayContent) -> some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: Tokens.Dimension.space20) {
                header(today: today, content: content)
                emptyState(today: today, content: content)
                    .frame(maxHeight: .infinity)
            }
            ScrollView(.vertical) {
                VStack(spacing: Tokens.Dimension.space20) {
                    header(today: today, content: content)
                    emptyState(today: today, content: content)
                        .padding(.vertical, Tokens.Dimension.space40)
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    @ViewBuilder private func emptyState(today: Day, content: DayContent) -> some View {
        if content.hasActiveHabits {
            EmptyState(
                "☕️",
                tone: .neutral,
                title: "A free day",
                message: "None of your habits is planned for \(text.weekday(of: today)). Change a habit’s days on Habits."
            )
            .dayTypography()
        } else {
            EmptyState(
                "🌱",
                title: "Welcome to Lanity",
                message: "Swipe sideways to move between pages: Habits is to the right, More to the left. Your habits show up here on the days they are planned."
            )
            .dayTypography()
        }
    }

    // MARK: - Actions

    /// Records a step of the habit `id` on the day the clock reads now, and plays the haptics.
    private func addStep(to id: Habit.ID) async {
        let moment = clock.now
        let day = calendarSettings.day(of: moment, in: .current)
        switch await model.addStep(to: id, on: day, at: moment) {
        case .added:
            steps += 1
        case .reachedGoal:
            steps += 1
            goalsReached += 1
        case .refused:
            break
        }
    }

    /// Reads the clock now and again at each day boundary, until the task is cancelled. The
    /// task starts again when the calendar settings change, because the boundary moves with
    /// them.
    private func followDays() async {
        while !Task.isCancelled {
            let moment = clock.now
            now = moment
            let next = DayBoundary.nextDayStart(after: moment, settings: calendarSettings, in: .current)
            do {
                try await Task.sleep(for: .seconds(max(next.timeIntervalSince(moment), 1)))
            } catch {
                return
            }
        }
    }

    private var text: DayText {
        DayText(locale: locale)
    }
}

private extension View {
    /// The line under the date.
    func subtitleStyle() -> some View {
        dayTypography(Tokens.Typography.iOSSubheadline)
            .foregroundStyle(Tokens.Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("Light") {
    DayPage(store: nil)
        .background(Tokens.Theme.bgCanvas)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    DayPage(store: nil)
        .background(Tokens.Theme.bgCanvas)
        .preferredColorScheme(.dark)
}
