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
/// The Active tab lists the active habits in the store's position order. Day is to list its
/// habits in the same order once it shows habits; it does not show them yet.
/// Each active row ends in a drag handle. A long press on a row lifts it, and a drag puts it in
/// a new place; VoiceOver offers Move up and Move down instead. The Archived tab lists the
/// archived habits, the one archived last first, each with a Restore button that makes it active again, last among the active habits.
/// A tab with no habits shows an empty state in place of the hint and the rows.
///
/// The add button opens the habit editor for a new habit. A tap on a habit, active or
/// archived, pushes its history over the page.
///
/// The title, the tabs and the hint scroll with the rows; the top bar above the page stays.
struct HabitsPage: View {
    @State private var model: HabitsModel
    @State private var tab: HabitsTab
    @State private var editor: EditorSheet?
    /// The habit editor a Debug launch asked for, until the habits it names are loaded.
    @State private var pendingEditor: HabitEditorLaunch.Request?
    /// The history a Debug launch asked for, until the habits it names are loaded.
    @State private var pendingHistory: Int?
    /// The sheet that marks a past day a Debug launch asked for, until the history opens it.
    @State private var pendingPastDay: PastDayLaunch?
    /// The histories pushed over the page when the caller does not follow them.
    @State private var ownPath: [HabitHistoryRoute] = []
    private let path: Binding<[HabitHistoryRoute]>?
    private let sides: CGFloat
    private let bottom: CGFloat

    @Environment(\.calendarSettings) private var calendarSettings
    @Environment(\.clock) private var clock
    @Environment(\.locale) private var locale

    /// - Parameters:
    ///   - store: The habits on the device. With no store, the page lists no habits.
    ///   - tab: The tab the page opens on.
    ///   - sides: The space between the edges of the screen and the page's content, the
    ///     history's and the habit editor's.
    ///   - bottom: The space between the bottom edge of the screen and the page's content.
    ///   - path: The histories pushed over the page, for a caller that follows them. With none,
    ///     the page keeps them itself.
    ///   - editorLaunch: The habit editor to open once the habits are loaded, from a Debug
    ///     launch argument.
    ///   - historyLaunch: The habit whose history to open once the habits are loaded, from a
    ///     Debug launch argument: its index, counted from 0 in the order of the tab the page
    ///     opens on.
    ///   - pastDayLaunch: The sheet that marks a past day, to open over that history, from a
    ///     Debug launch argument.
    init(store: (any HabitStoring)?, tab: HabitsTab = .active, sides: CGFloat = Tokens.Dimension.space24,
         bottom: CGFloat = 0, path: Binding<[HabitHistoryRoute]>? = nil,
         editorLaunch: HabitEditorLaunch.Request? = nil, historyLaunch: Int? = nil,
         pastDayLaunch: PastDayLaunch? = nil) {
        _model = State(initialValue: HabitsModel(store: store))
        _tab = State(initialValue: tab)
        self.sides = sides
        self.bottom = bottom
        self.path = path
        _pendingEditor = State(initialValue: editorLaunch)
        _pendingHistory = State(initialValue: historyLaunch)
        _pendingPastDay = State(initialValue: pastDayLaunch)
    }

    var body: some View {
        NavigationStack(path: path ?? $ownPath) {
            Group {
                if model.isLoaded && isEmpty {
                    emptyPage
                } else {
                    list
                }
            }
            .padding(.horizontal, sides)
            .padding(.bottom, bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The bottom inset already keeps clear of the Home indicator, so the safe area the
            // navigation stack adds is not added again.
            .ignoresSafeArea(.container, edges: .bottom)
            .containerBackground(Tokens.Theme.bgCanvas, for: .navigation)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HabitHistoryRoute.self) { route in
                HabitHistoryPage(route.id, model: model, sides: sides, bottom: bottom,
                                 pastDayLaunch: $pendingPastDay)
            }
        }
        .task { await model.follow() }
        .onChange(of: model.active.map(\.id), initial: true) {
            openPendingEditor()
            openPendingHistory()
        }
        .onChange(of: model.isLoaded) {
            openPendingEditor()
            openPendingHistory()
        }
        .sheet(item: $editor) { sheet in
            HabitEditor(sheet.target, model: model, today: today, sides: sides,
                        scrollTo: sheet.scrollTo, confirmsDelete: sheet.confirmsDelete)
        }
    }

    /// The day the habit editor opens on: the editor starts from the goals in force on it and
    /// shows the monthly goal for its month. Save does not use it: it reads the day from the
    /// clock at the moment of the save, so changed goals take effect on the day of the save.
    private var today: Day {
        calendarSettings.day(of: clock.now, in: .current)
    }

    /// Opens the editor a Debug launch asked for, once the habit it names is on the page.
    private func openPendingEditor() {
        guard let request = pendingEditor, model.isLoaded else { return }
        switch request.editor {
        case .new:
            editor = EditorSheet(target: .new, scrollTo: request.scrollTo)
        case .edit(let index, let confirmsDelete):
            guard model.active.indices.contains(index) else { return }
            editor = EditorSheet(target: .edit(model.active[index]), scrollTo: request.scrollTo,
                                 confirmsDelete: confirmsDelete)
        }
        pendingEditor = nil
    }

    /// Opens the history a Debug launch asked for, once the habit it names is on the page.
    private func openPendingHistory() {
        guard let index = pendingHistory, model.isLoaded else { return }
        let habits = tab == .active ? model.active : model.archived
        guard habits.indices.contains(index) else { return }
        openHistory(of: habits[index])
        pendingHistory = nil
    }

    /// Pushes the history of `habit` over the page.
    private func openHistory(of habit: HabitSnapshot) {
        let route = HabitHistoryRoute(id: habit.id)
        if let path {
            path.wrappedValue.append(route)
        } else {
            ownPath.append(route)
        }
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
                            open: { openHistory(of: habit) }) {
            DragHandle()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { openHistory(of: habit) }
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
                     open: { openHistory(of: habit) }) {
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

    /// Opens the editor for a new habit.
    private func newHabit() {
        editor = EditorSheet(target: .new)
    }
}

/// The habit editor open over the page: the habit it edits, and, for an editor a Debug launch
/// opened, the part scrolled into view and whether the delete confirmation is open.
private struct EditorSheet: Identifiable {
    let target: HabitEditorTarget
    var scrollTo: HabitEditorSection?
    var confirmsDelete = false

    var id: String { target.id }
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
        .background(Tokens.Theme.bgCanvas)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    HabitsPage(store: nil, tab: .archived)
        .background(Tokens.Theme.bgCanvas)
        .preferredColorScheme(.dark)
}
