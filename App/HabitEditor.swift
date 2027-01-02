// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// The habit an editor sheet opens for: a new one, or an existing one.
enum HabitEditorTarget: Identifiable {
    case new
    case edit(HabitSnapshot)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let snapshot): snapshot.id.uuidString
        }
    }
}

/// The parts of the habit editor that a Debug launch can scroll to.
enum HabitEditorSection: String, Sendable {
    case schedule
    case notifications
    case manage
}

/// The sheet that creates a habit or changes one: its emoji, name, unit, daily goal, step per
/// tap, weekdays, weekly quota, monthly goal and reminders, and, for an existing habit, Archive
/// and Delete.
///
/// Holding the plus or the minus of the daily goal repeats the change, faster the longer it is
/// held.
///
/// Save writes the habit and closes the sheet; it is disabled while the trimmed name is
/// empty. A new habit goes after the other active habits. For an existing habit, goals that
/// changed take effect from today, and past days keep the goals they had. When the saved habit
/// has its reminders on and the user has not answered whether the app may send notifications,
/// the system asks after the save, and the sheet closes after the answer. Close discards every
/// change. A swipe down closes the sheet the same way when nothing changed, and asks whether to
/// discard the changes when something did.
///
/// Archive hides the habit at once and closes the sheet. Delete asks first, then removes the
/// habit with its whole history.
struct HabitEditor: View {
    private let target: HabitEditorTarget
    private let model: HabitsModel
    private let sides: CGFloat
    private let initialScroll: HabitEditorSection?
    private let initial: HabitForm

    @State private var form: HabitForm
    @State private var path: [UnitPage.Route] = []
    @State private var isStepWheelOpen = false
    @State private var isEmojiKeyboardOpen = false
    @State private var isDeleteConfirmationPresented = false
    /// Whether a save is running. Save cannot be tapped again until the store answers.
    @State private var isSaving = false
    /// Whether the message that the habit was not saved is shown.
    @State private var isSaveFailurePresented = false
    /// How far the next press of the daily goal's plus or minus moves it, which grows while
    /// the button is held.
    @State private var dailyGoalHold = HoldAcceleration()
    /// Whether a finger is on the daily goal's stepper. Separate taps are separate touches, so
    /// only a held button speeds up.
    @GestureState private var isDailyGoalTouched = false
    /// Whether the delete confirmation opens once the sheet is on the screen.
    private let confirmsDeleteOnAppear: Bool
    @State private var isDiscardConfirmationPresented = false
    /// The user's answer about notifications, read when the sheet opens and each time the app
    /// is active again, such as after a visit to the system Settings.
    @State private var notificationAnswer = NotificationAnswer.notAsked
    @FocusState private var isNameFocused: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.clock) private var clock
    @Environment(\.locale) private var locale
    @Environment(\.calendarSettings) private var calendarSettings
    @Environment(\.notificationPermission) private var notificationPermission
    @Environment(\.scenePhase) private var scenePhase

    /// - Parameters:
    ///   - target: The habit to edit, or `.new` for a new one.
    ///   - model: The habits the editor saves to.
    ///   - today: The day the editor opens on: the form starts from the goals in force on it,
    ///     and the monthly goal is shown for its month. Save reads the day again from the clock.
    ///   - sides: The space between the edges of the screen and the content.
    ///   - scrollTo: A part of the editor scrolled into view when it opens.
    ///   - confirmsDelete: Whether the delete confirmation is open when the editor opens.
    init(_ target: HabitEditorTarget, model: HabitsModel, today: Day,
         sides: CGFloat = Tokens.Dimension.space24, scrollTo: HabitEditorSection? = nil,
         confirmsDelete: Bool = false) {
        self.target = target
        self.model = model
        self.sides = sides
        initialScroll = scrollTo
        let form = switch target {
        case .new: HabitForm(month: today.calendarMonth)
        case .edit(let snapshot): HabitForm(editing: snapshot, today: today)
        }
        initial = form
        _form = State(initialValue: form)
        confirmsDeleteOnAppear = confirmsDelete && target.snapshot != nil
    }

    private var hasChanges: Bool { form.differs(from: initial) }

    var body: some View {
        NavigationStack(path: $path) {
            editor
                .navigationDestination(for: UnitPage.Route.self) { _ in
                    UnitPage(form: $form, sides: sides)
                }
        }
        .presentationDetents([.large])
        .presentationBackground(Tokens.Theme.bgCanvas)
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled(hasChanges)
        .background {
            DismissAttemptObserver { isDiscardConfirmationPresented = true }
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        .confirmationDialog("Discard changes?", isPresented: $isDiscardConfirmationPresented,
                            titleVisibility: .visible) {
            Button("Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        }
    }

    private var editor: some View {
        VStack(spacing: Tokens.Dimension.space16) {
            NavigationBar(
                title,
                leading: .close { dismiss() },
                confirm: HeaderAction("Save", isEnabled: form.canSave && !isSaving, action: save)
            )
            .dynamicTypeSize(...DynamicTypeSize.large)
            .padding(.horizontal, sides)
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(spacing: Tokens.Dimension.space20) {
                        identity
                        nameCard
                        goalSection
                        scheduleSection
                            .id(HabitEditorSection.schedule)
                        NotificationsSection(form: $form, answer: notificationAnswer)
                            .id(HabitEditorSection.notifications)
                        if target.snapshot != nil {
                            manageSection
                                .id(HabitEditorSection.manage)
                        }
                    }
                    .padding(.horizontal, sides)
                    .padding(.bottom, Tokens.Dimension.space20)
                    .background {
                        // A tap on the canvas between the sections closes the step wheel and
                        // the emoji keyboard.
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                isStepWheelOpen = false
                                isEmojiKeyboardOpen = false
                            }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .task {
                    guard let initialScroll else { return }
                    // The sections are laid out once the sheet is in place.
                    try? await Task.sleep(for: .milliseconds(300))
                    proxy.scrollTo(initialScroll, anchor: .top)
                }
            }
        }
        .padding(.top, Tokens.Dimension.space16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .containerBackground(Tokens.Theme.bgCanvas, for: .navigation)
        .toolbar(.hidden, for: .navigationBar)
        // An alert, so that Cancel is a button on every screen size. A confirmation dialog can
        // show as a popover, where Cancel is only a tap outside it.
        .alert(deleteTitle, isPresented: $isDeleteConfirmationPresented) {
            Button("Delete habit", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The habit and its whole history will be deleted for good. This can’t be undone. To keep the history, archive it instead.")
        }
        // The editor stays open with what the user entered, so Save can be tapped again.
        .alert("Habit not saved", isPresented: $isSaveFailurePresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your changes are still here. Tap Save to try again.")
        }
        .task {
            guard confirmsDeleteOnAppear else { return }
            // A dialog asked for while the sheet still slides in is not shown, so it waits
            // until the sheet is in place.
            try? await Task.sleep(for: .milliseconds(600))
            isDeleteConfirmationPresented = true
        }
        .onChange(of: isNameFocused) { _, focused in
            if focused {
                isStepWheelOpen = false
            }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            notificationAnswer = await notificationPermission.answer()
        }
    }

    private var title: LocalizedStringKey {
        target.snapshot == nil ? "New habit" : "Edit habit"
    }

    // MARK: - Emoji and name

    /// The emoji on its tile, with the action under it. A tap on either opens the emoji
    /// keyboard, and the last emoji typed becomes the habit's emoji.
    private var identity: some View {
        Button {
            isStepWheelOpen = false
            isNameFocused = false
            isEmojiKeyboardOpen = true
        } label: {
            VStack(spacing: Tokens.Dimension.space8) {
                EmojiTile(form.emoji, size: .large, tone: target.snapshot == nil ? .neutral : .accent)
                    .dynamicTypeSize(.large)
                Text(target.snapshot == nil ? "Choose emoji" : "Change emoji")
                    .typography(Tokens.Typography.iOSFootnoteEmphasized)
                    .foregroundStyle(Tokens.Theme.textAccent)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(form.emoji)
        .background {
            EmojiInput(isActive: $isEmojiKeyboardOpen) { form.chooseEmoji(from: $0) }
                .frame(width: 1, height: 1)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }

    private var nameCard: some View {
        Card {
            TextField("Habit name", text: $form.name,
                      prompt: Text("Habit name").foregroundStyle(Tokens.Theme.textTertiary))
                .typography(Tokens.Typography.iOSBody)
                .foregroundStyle(Tokens.Theme.textPrimary)
                .tint(Tokens.Theme.accentFill)
                .lineLimit(1)
                .submitLabel(.done)
                .focused($isNameFocused)
                .padding(.vertical, Tokens.Dimension.space12)
                .padding(.horizontal, Tokens.Dimension.space16)
                .frame(minHeight: 52)
        }
    }

    // MARK: - Goal

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            GroupedSection("Goal") {
                Button {
                    isStepWheelOpen = false
                    path.append(.unit)
                } label: {
                    ValueRow("Unit", value: summary.unitName(form.unit))
                }
                .buttonStyle(.plain)
                StepperRow("Daily goal") {
                    ValueStepper("Daily goal", value: dailyGoal, in: HabitForm.dailyGoalRange)
                        .buttonRepeatBehavior(.enabled)
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 0)
                                .updating($isDailyGoalTouched) { _, isTouched, _ in isTouched = true }
                        )
                        .onChange(of: isDailyGoalTouched) { _, isTouched in
                            if isTouched {
                                dailyGoalHold.press()
                            } else {
                                dailyGoalHold.release()
                            }
                        }
                }
                Button {
                    isNameFocused = false
                    isStepWheelOpen.toggle()
                } label: {
                    ValueRow("Step per tap", value: summary.step(form.step, unit: form.unit),
                             isOpen: isStepWheelOpen)
                }
                .buttonStyle(.plain)
                .accessibilityHint(isStepWheelOpen ? "Closes the wheel." : "Opens a wheel to choose the amount.")
                if isStepWheelOpen {
                    stepWheel
                }
            }
            EditorNote(isStepWheelOpen
                ? Text(summary.stepNote(dailyGoal: form.dailyGoal, unit: form.unit))
                : Text("Today’s value can’t go above the daily goal."))
        }
    }

    /// A wheel of the steps from 1 to the daily goal, with the unit beside the chosen one. The
    /// step is saved to the form as the wheel turns.
    private var stepWheel: some View {
        HStack(spacing: Tokens.Dimension.space8) {
            Picker("Step per tap", selection: step) {
                ForEach(Array(form.stepRange), id: \.self) { value in
                    Text(value, format: .number).tag(value)
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: 160)
            Text(summary.unitName(form.unit))
                .typography(Tokens.Typography.iOSTitle3)
                .foregroundStyle(Tokens.Theme.textPrimary)
                .lineLimit(1)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 196)
        .clipped()
        .padding(.vertical, Tokens.Dimension.space8)
    }

    // MARK: - Schedule

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            SectionHeader("Schedule")
            Card {
                VStack(spacing: 0) {
                    days
                    Rectangle()
                        .fill(Tokens.Theme.separator)
                        .frame(height: 1)
                    StepperRow("Weekly quota") {
                        TextStepper("Weekly quota", value: weeklyQuota, in: form.weeklyQuotaRange) {
                            summary.quotaValue($0, of: form.weekdays.count)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(Tokens.Theme.separator)
                            .frame(height: 1)
                            .padding(.leading, Tokens.Dimension.space16)
                    }
                    StepperRow("Monthly goal") {
                        ValueStepper("Monthly goal", value: monthlyGoal, in: form.monthlyGoalRange)
                    }
                }
            }
            monthlyNote
        }
    }

    /// The Days label with its summary, and a chip for each weekday in the order of the week.
    private var days: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Tokens.Dimension.space8) {
                    daysLabel
                    daysSummary
                }
                VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                    daysLabel
                    daysSummary
                }
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                let week = HabitSummary.week(startingOn: calendarSettings.firstWeekday)
                ForEach(week, id: \.self) { weekday in
                    chip(weekday)
                    if weekday != week.last {
                        Spacer(minLength: 0)
                    }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .padding(.top, Tokens.Dimension.space12)
        .padding(.horizontal, Tokens.Dimension.space16)
        .padding(.bottom, Tokens.Dimension.space16)
    }

    private var daysLabel: some View {
        Text("Days")
            .typography(Tokens.Typography.iOSBody)
            .foregroundStyle(Tokens.Theme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var daysSummary: some View {
        Text(summary.selectedDays(form.weekdays))
            .typography(Tokens.Typography.iOSBody)
            .foregroundStyle(Tokens.Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func chip(_ weekday: Weekday) -> some View {
        DayChip(LocalizedStringKey(summary.weekdayLetter(weekday)),
                accessibilityName: LocalizedStringKey(summary.weekdayName(weekday)),
                isOn: Binding {
                    form.weekdays.contains(weekday)
                } set: { _ in
                    form.toggle(weekday)
                })
            // The chip takes a 44-point touch, which overlaps its neighbours' by 2 points on a
            // narrow screen, so seven 40-point chips fit the card at every width.
            .padding(.horizontal, -2)
            .accessibilityHint(form.isLastSelected(weekday) ? lastDayHint : Text(verbatim: ""))
    }

    /// What VoiceOver adds for the only selected weekday, which a tap does not clear.
    private var lastDayHint: Text {
        Text("At least one day stays selected.")
    }

    /// The note under the monthly goal, with "Use suggested" while the goal was set by hand.
    private var monthlyNote: some View {
        HStack(alignment: .top, spacing: Tokens.Dimension.space12) {
            EditorNote(Text(summary.suggestedNote(form.suggestedMonthlyGoal, monthDays: form.month.dayCount)))
            if !form.followsSuggestedMonthlyGoal {
                Button("Use suggested") { form.useSuggestedMonthlyGoal() }
                    .typography(Tokens.Typography.iOSFootnoteEmphasized)
                    .foregroundStyle(Tokens.Theme.textAccent)
                    .buttonStyle(.plain)
                    .fixedSize()
            }
        }
    }

    // MARK: - Manage

    private var manageSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            GroupedSection("Manage") {
                Button(action: archive) {
                    ActionRow("Archive habit", glyph: .archivebox,
                              textColor: Tokens.Theme.textAccent, iconColor: Tokens.Theme.iconAccent)
                }
                .buttonStyle(.plain)
                Button {
                    isDeleteConfirmationPresented = true
                } label: {
                    ActionRow("Delete habit", glyph: .trash,
                              textColor: Tokens.Theme.textDestructive, iconColor: Tokens.Theme.iconDestructive)
                }
                .buttonStyle(.plain)
            }
            EditorNote(Text("Archive hides the habit from Day and keeps its history. Delete removes it for good."))
        }
    }

    private var deleteTitle: Text {
        Text("Delete “\(target.snapshot?.habit.name ?? form.trimmedName)”?")
    }

    // MARK: - Bindings

    /// The daily goal as its stepper sees it. The stepper moves it by 1 a press, and a held
    /// plus or minus repeats the press; each press here moves it by as much as the hold has
    /// earned, so a long hold reaches a large goal.
    private var dailyGoal: Binding<Int> {
        Binding { form.dailyGoal } set: { value in
            // The time between presses is real time, not the app's clock, which a Debug launch
            // can fix to one moment.
            let moved = dailyGoalHold.value(movedFrom: form.dailyGoal, direction: value - form.dailyGoal,
                                            at: .now, in: HabitForm.dailyGoalRange)
            form.setDailyGoal(moved)
        }
    }

    private var step: Binding<Int> {
        Binding { form.step } set: { form.setStep($0) }
    }

    private var weeklyQuota: Binding<Int> {
        Binding { form.weeklyQuota } set: { form.setWeeklyQuota($0) }
    }

    private var monthlyGoal: Binding<Int> {
        Binding { form.monthlyGoalValue } set: { form.setMonthlyGoal($0) }
    }

    private var summary: HabitSummary {
        HabitSummary(locale: locale)
    }

    // MARK: - Actions

    private func save() {
        guard form.canSave, !isSaving, let draft = try? form.draft() else { return }
        // The day is read at Save, not when the sheet opened, so an editor left open past the
        // start of a new day saves its goals from the new day.
        let moment = clock.now
        isSaving = true
        Task {
            let saved = await model.saveFromEditor(draft, for: target, at: moment,
                                                   settings: calendarSettings, in: .current)
            if saved {
                // The system asks over the editor. A system alert makes the app inactive, and
                // the app rebuilds the reminders when it is active again after the answer.
                notificationAnswer = await notificationPermission.askIfNeeded(after: draft)
            }
            isSaving = false
            if saved {
                dismiss()
            } else {
                isSaveFailurePresented = true
            }
        }
    }

    private func archive() {
        guard let snapshot = target.snapshot else { return }
        model.archive(snapshot.id, at: clock.now)
        dismiss()
    }

    private func delete() {
        guard let snapshot = target.snapshot else { return }
        model.delete(snapshot.id)
        dismiss()
    }
}

extension HabitEditorTarget {
    /// The habit being edited, or nil for a new one.
    var snapshot: HabitSnapshot? {
        if case .edit(let snapshot) = self { snapshot } else { nil }
    }
}
