// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// The two tabs of the Habits page.
enum HabitsTab: String, CaseIterable, Sendable {
    case active
    case archived
}

/// The page to the right of Day: the title, the add button, the Active and Archived tabs with
/// their counts, a hint, and a row per habit.
///
/// The Active tab lists the active habits in their order, which is also their order on Day.
/// Its list is in edit mode, so each row ends in the system's reorder handle, and a drag on
/// the handle moves the row at once. VoiceOver also offers Move up and Move down. The Archived tab lists the archived habits, the one archived last
/// first, each with a Restore button that makes it active again, last among the active habits.
/// A tab with no habits shows an empty state in place of the hint and the rows.
///
/// The title, the tabs and the hint scroll with the rows; the top bar above the page stays.
struct HabitsPage: View {
    @State private var model: HabitsModel
    @State private var tab: HabitsTab

    @Environment(\.calendarSettings) private var calendarSettings
    @Environment(\.clock) private var clock
    @Environment(\.locale) private var locale

    /// - Parameters:
    ///   - store: The habits on the device. With no store, the page lists no habits.
    ///   - tab: The tab the page opens on.
    init(store: (any HabitStoring)?, tab: HabitsTab = .active) {
        _model = State(initialValue: HabitsModel(store: store))
        _tab = State(initialValue: tab)
    }

    var body: some View {
        Group {
            if model.isLoaded && isEmpty {
                emptyPage
            } else {
                list
            }
        }
        .task { await model.follow() }
    }

    /// Whether the tab on the screen has no habits.
    private var isEmpty: Bool {
        switch tab {
        case .active: model.active.isEmpty
        case .archived: model.archived.isEmpty
        }
    }

    // MARK: - The rows

    private var list: some View {
        List {
            header
                .padding(.bottom, Tokens.Dimension.space8)
                .pageRow()
            switch tab {
            case .active:
                ForEach(model.active) { habit in
                    activeRow(habit)
                        .habitRow()
                }
                .onMove { offsets, destination in
                    _ = model.move(fromOffsets: offsets, toOffset: destination)
                }
            case .archived:
                ForEach(model.archived) { habit in
                    archivedRow(habit)
                        .habitRow()
                }
            }
        }
        .environment(\.editMode, .constant(tab == .active ? .active : .inactive))
        .listStyle(.plain)
        .listRowSpacing(Tokens.Dimension.space8)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
    }

    private func activeRow(_ habit: HabitSnapshot) -> some View {
        let index = model.active.firstIndex { $0.id == habit.id }
        return HabitListRow(emoji: habit.habit.emoji, tone: .accent, name: habit.habit.name,
                            nameColor: Tokens.Theme.textPrimary, detail: summaryLine(of: habit),
                            detailLines: nil) {
            EmptyView()
        }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            if let index, index > 0 {
                Button("Move up") { _ = model.move(habit.id, by: -1) }
            }
            if let index, index < model.active.count - 1 {
                Button("Move down") { _ = model.move(habit.id, by: 1) }
            }
        }
    }

    private func archivedRow(_ habit: HabitSnapshot) -> some View {
        HabitListRow(emoji: habit.habit.emoji, tone: .neutral, name: habit.habit.name,
                     nameColor: Tokens.Theme.textSecondary, detail: archivedLines(of: habit),
                     detailLines: 2) {
            Button("Restore") { _ = model.restore(habit.id) }
                .buttonStyle(.tinted(.compact))
                .accessibilityLabel(Text("Restore \(habit.habit.name)",
                                         comment: "VoiceOver reads it for the Restore button of an archived habit."))
        }
    }

    /// The days, the daily goal and the weekly quota of the habit's latest goals.
    private func summaryLine(of habit: HabitSnapshot) -> String {
        guard let goals = habit.history.rules.last?.goals else { return "" }
        return summary.line(for: goals, unit: habit.habit.unit, firstWeekday: calendarSettings.firstWeekday)
    }

    /// The daily goal of the habit's latest goals and the day it was archived, on two lines.
    private func archivedLines(of habit: HabitSnapshot) -> String {
        var lines: [String] = []
        if let goals = habit.history.rules.last?.goals {
            lines.append(summary.dailyGoal(goals, unit: habit.habit.unit))
        }
        if let archivedAt = habit.habit.archivedAt {
            lines.append(summary.archived(on: archivedAt, now: clock.now))
        }
        return lines.joined(separator: "\n")
    }

    private var summary: HabitSummary {
        HabitSummary(locale: locale)
    }

    // MARK: - The header

    private var header: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space16) {
            titleBar
            if !(model.isLoaded && isEmpty) {
                hint
            }
        }
    }

    /// The title, the add button and the tabs.
    private var titleBar: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space16) {
            HStack(spacing: Tokens.Dimension.space12) {
                Text("Habits")
                    .typography(Tokens.Typography.displayTitle)
                    .foregroundStyle(Tokens.Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                IconButton(.plus, label: "New habit", style: .accent, action: newHabit)
            }
            SegmentedControl(selection: $tab, options: HabitsTab.allCases) { title(of: $0) }
                .dynamicTypeSize(.large)
        }
    }

    private func title(of tab: HabitsTab) -> LocalizedStringKey {
        switch tab {
        case .active: "Active · \(model.active.count)"
        case .archived: "Archived · \(model.archived.count)"
        }
    }

    @ViewBuilder private var hint: some View {
        switch tab {
        case .active:
            Text("Tap a habit for its history. Drag ≡ to reorder.")
                .hintStyle()
                .accessibilityLabel("Tap a habit for its history. To reorder, use the Move up and Move down actions.")
        case .archived:
            Text("Archived habits are hidden from Day and keep their history. Restore one to track it again.")
                .hintStyle()
        }
    }

    // MARK: - The empty states

    /// The title bar and the empty state of the tab, centred in the space under the title
    /// bar. When they do not fit, as at the largest text sizes, they scroll.
    private var emptyPage: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: Tokens.Dimension.space16) {
                titleBar
                emptyState
                    .frame(maxHeight: .infinity)
            }
            ScrollView(.vertical) {
                VStack(spacing: Tokens.Dimension.space16) {
                    titleBar
                    emptyState
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    @ViewBuilder private var emptyState: some View {
        switch tab {
        case .active:
            EmptyState(
                "🌱",
                title: "Add your first habit",
                message: "Something small you want to do regularly: brush teeth, drink water, read. Set a daily goal, the days and reminders."
            ) {
                Button(action: newHabit) {
                    Label {
                        Text("New habit")
                    } icon: {
                        Glyph.plus.image
                            .resizable()
                            .scaledToFit()
                            .frame(width: 16, height: 16)
                    }
                }
                .buttonStyle(.filled)
            }
        case .archived:
            EmptyState(
                "🗂️",
                tone: .neutral,
                title: "Nothing archived",
                message: "Archive a habit from its editor to hide it from Day. Its history stays, and you can restore it here."
            )
        }
    }

    // MARK: - Actions

    /// Opens the editor for a new habit. The app has no habit editor yet, so it does nothing.
    private func newHabit() {}
}

private extension View {
    /// A row of the page's list: no insets, no separator and no background of its own, so
    /// the page's canvas shows around it.
    func pageRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// A habit's row of the page's list: no insets and no separator, on its card.
    func habitRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(HabitCard.background)
    }

    /// The hint under the tabs.
    func hintStyle() -> some View {
        typography(Tokens.Typography.iOSFootnote)
            .foregroundStyle(Tokens.Theme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("Light") {
    HabitsPage(store: nil)
        .padding(.horizontal, Tokens.Dimension.space24)
        .background(Tokens.Theme.bgCanvas)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    HabitsPage(store: nil, tab: .archived)
        .padding(.horizontal, Tokens.Dimension.space24)
        .background(Tokens.Theme.bgCanvas)
        .preferredColorScheme(.dark)
}
