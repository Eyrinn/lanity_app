// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// The page Habits pushes to show a habit's history.
struct HabitHistoryRoute: Hashable, Sendable {
    let id: Habit.ID
}

/// A habit's history: a back button, the habit's name and Edit, which opens the habit editor;
/// this week's done days against the weekly quota and this month's done days against the
/// monthly goal, each with a bar; "Mark a past day"; and the habit's days from today back to its
/// first day, newest first, each with its entries.
///
/// The cards count today's week and month against the goals in force today. Each day shows its
/// value against the daily goal in force that day. The days are built as they scroll into
/// view, and the list scrolls under the bottom edge of the screen while the bar stays at the
/// top.
///
/// For an archived habit, Edit, the cards and "Mark a past day" are hidden. A banner shows the
/// day it was archived and Restore, which makes it active again, and the list starts on the day
/// it was archived. The page follows the habit as the store reports it, and goes back to Habits
/// when the habit is deleted.
struct HabitHistoryPage: View {
    private let id: Habit.ID
    private let model: HabitsModel
    private let sides: CGFloat
    private let bottom: CGFloat
    @State private var editor: HabitEditorTarget?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.clock) private var clock
    @Environment(\.calendarSettings) private var calendarSettings
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameters:
    ///   - id: The habit whose history the page shows.
    ///   - model: The habits the page reads the habit from, and restores it through.
    ///   - sides: The space between the edges of the screen and the content.
    ///   - bottom: The space the end of the list keeps above the bottom edge of the screen.
    init(_ id: Habit.ID, model: HabitsModel, sides: CGFloat, bottom: CGFloat) {
        self.id = id
        self.model = model
        self.sides = sides
        self.bottom = bottom
    }

    var body: some View {
        VStack(spacing: Tokens.Dimension.space16) {
            if let snapshot {
                navigationBar(for: snapshot)
                content(for: snapshot)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .containerBackground(Tokens.Theme.bgCanvas, for: .navigation)
        .toolbar(.hidden, for: .navigationBar)
        .swipeBackEnabled()
        .onChange(of: snapshot == nil, initial: true) { _, isMissing in
            // The habit was deleted, from its editor or elsewhere.
            if isMissing { dismiss() }
        }
        .sheet(item: $editor) { target in
            HabitEditor(target, model: model, today: today, sides: sides)
        }
    }

    /// The habit as the store reported it last, or nil when it no longer exists.
    private var snapshot: HabitSnapshot? {
        model.snapshot(for: id)
    }

    private var today: Day {
        calendarSettings.day(of: clock.now, in: .current)
    }

    private var text: HistoryText { HistoryText(locale: locale) }

    // MARK: - The bar

    private func navigationBar(for snapshot: HabitSnapshot) -> some View {
        // The habit's name is the user's own text, so it is shown as it is, never looked up
        // among the app's strings.
        NavigationBar(
            "\(snapshot.habit.name)",
            leading: .back { dismiss() },
            confirm: snapshot.habit.isArchived ? nil : HeaderAction("Edit") { editor = .edit(snapshot) }
        )
        .dynamicTypeSize(...DynamicTypeSize.large)
        .padding(.horizontal, sides)
    }

    // MARK: - The content

    private func content(for snapshot: HabitSnapshot) -> some View {
        let days = HistoryDays(
            history: snapshot.history,
            through: HistoryDays.lastDay(of: snapshot.habit, today: today, settings: calendarSettings,
                                         in: .current)
        )
        let isArchived = snapshot.habit.isArchived
        return ScrollView(.vertical) {
            LazyVStack(spacing: isArchived ? Tokens.Dimension.space16 : Tokens.Dimension.space12) {
                if isArchived {
                    if let archivedAt = snapshot.habit.archivedAt {
                        ArchivedBanner(title: HabitSummary(locale: locale).archived(on: archivedAt, now: clock.now)) {
                            _ = model.restore(snapshot.id)
                        }
                    }
                } else {
                    VStack(spacing: Tokens.Dimension.space16) {
                        stats(for: snapshot.history)
                        markPastDay
                    }
                    .padding(.bottom, Tokens.Dimension.space4)
                }
                ForEach(days.days, id: \.self) { day in
                    DayCard(detail: days.detail(of: day), today: today, unit: snapshot.habit.unit,
                            now: clock.now)
                }
            }
            .padding(.horizontal, sides)
        }
        .contentMargins(.bottom, bottom, for: .scrollContent)
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .bottom)
    }

    /// This week's and this month's done days. They stand side by side, and one above the other
    /// at the accessibility text sizes.
    @ViewBuilder private func stats(for history: HabitHistory) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Tokens.Dimension.space12))
            : AnyLayout(HStackLayout(spacing: Tokens.Dimension.space12))
        let week = history.weekProgress(containing: today, today: today, settings: calendarSettings)
        let month = history.monthProgress(today.calendarMonth, today: today)
        if let week, let month {
            layout {
                StatCard(label: String(localized: "This week", comment: "The label of the card with this week's done days in a habit's history."),
                         progress: week)
                StatCard(label: text.monthName(today.calendarMonth), progress: month)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The button that opens the sheet to record a past day.
    private var markPastDay: some View {
        Button {
            // The sheet that records a past day is to open here.
        } label: {
            Label {
                Text("Mark a past day", comment: "The button in a habit's history that records a value for a past day.")
                    .lineLimit(nil)
                    .multilineTextAlignment(.center)
            } icon: {
                Glyph.calendar.image
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
                    .foregroundStyle(Tokens.Theme.iconAccent)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.tinted)
    }
}
