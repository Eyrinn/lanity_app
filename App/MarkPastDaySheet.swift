// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// The sheet that records an amount for a past day of a habit: the day, with a calendar that
/// opens under it, the amount, and what the entry will look like.
///
/// The sheet opens on the latest past day that is not done, with what remains to its goal as
/// the amount. A tap on the Day row opens and closes the calendar, and a chosen day closes it.
/// Save writes one backfill entry for the chosen day and closes the sheet. For a day already
/// done, Save and the stepper are disabled and the note says so. Cancel and a swipe down close
/// the sheet and write nothing.
///
/// It is a system sheet as high as its content. Content taller than the screen, as with the
/// calendar open on a small screen or at the largest text sizes, scrolls under the header.
struct MarkPastDaySheet: View {
    private let id: Habit.ID
    private let unit: String
    private let today: Day
    private let model: HabitsModel

    @State private var form: PastDayForm
    @State private var isCalendarOpen: Bool
    /// Whether a save is running. Save cannot be tapped again until the store answers.
    @State private var isSaving = false
    /// Whether the message that the day was not saved is shown.
    @State private var isSaveFailurePresented = false
    /// The heights of the header and of the content under it, which the sheet takes.
    @State private var headerHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0

    @Environment(\.dismiss) private var dismiss
    @Environment(\.clock) private var clock
    @Environment(\.calendarSettings) private var calendarSettings
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameters:
    ///   - form: The day and the amount the sheet opens with.
    ///   - habit: The habit the amount is recorded for.
    ///   - today: The day the sheet opens on.
    ///   - model: The habits the sheet saves to.
    ///   - isCalendarOpen: Whether the calendar is open when the sheet opens.
    init(_ form: PastDayForm, for habit: Habit, today: Day, model: HabitsModel, isCalendarOpen: Bool = false) {
        _form = State(initialValue: form)
        _isCalendarOpen = State(initialValue: isCalendarOpen)
        id = habit.id
        unit = habit.unit
        self.today = today
        self.model = model
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            ScrollView(.vertical) {
                content
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents(contentHeight > 0 ? [.height(headerHeight + contentHeight)] : [.medium])
        .presentationBackground(Tokens.Theme.bgSheet)
        .presentationDragIndicator(.hidden)
        // The sheet stays open with what the user entered, so Save can be tapped again.
        .alert("Past day not saved", isPresented: $isSaveFailurePresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your changes are still here. Tap Save to try again.")
        }
    }

    private var text: HistoryText { HistoryText(locale: locale) }

    private var header: some View {
        SheetHeader(
            "\(text.markPastDayTitle)",
            cancel: HeaderAction("Cancel") { dismiss() },
            confirm: HeaderAction("Save", isEnabled: !form.isAlreadyDone && !isSaving, action: save)
        )
        .dynamicTypeSize(...DynamicTypeSize.large)
        .padding(.horizontal, Tokens.Dimension.space20)
        .padding(.top, Tokens.Dimension.space12)
        .padding(.bottom, Tokens.Dimension.space16)
    }

    private var content: some View {
        VStack(spacing: Tokens.Dimension.space16) {
            fields
            badgePreview
            note
        }
        .padding(.horizontal, Tokens.Dimension.space20)
        .padding(.bottom, Tokens.Dimension.space24)
    }

    // MARK: - The fields

    private var fields: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy) { isCalendarOpen.toggle() }
            } label: {
                dayRow
            }
            .buttonStyle(.plain)
            .accessibilityHint(isCalendarOpen ? "Closes the calendar." : "Opens a calendar to choose the day.")
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Tokens.Theme.separator)
                    .frame(height: 1)
                    .padding(.leading, Tokens.Dimension.space16)
            }
            if isCalendarOpen {
                PastDayCalendar(form: $form) {
                    withAnimation(.snappy) { isCalendarOpen = false }
                }
            }
            amountRow
        }
        .background(Tokens.Theme.bgCanvas)
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Dimension.radius20, style: .continuous))
    }

    /// The Day row: the chosen day and a chevron, which points down while the calendar is open.
    /// At the accessibility text sizes the glyph, the title and the day stand one under another.
    @ViewBuilder private var dayRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(spacing: Tokens.Dimension.space8) {
                VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                    FieldGlyph(.calendar)
                    FieldTitle("Day")
                    dayValue
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                dayChevron
            }
            .padding(.vertical, Tokens.Dimension.space12)
            .padding(.horizontal, Tokens.Dimension.space16)
            .contentShape(Rectangle())
        } else {
            ListRow("Day", icon: .calendar) {
                dayValue
                dayChevron
            }
        }
    }

    private var dayValue: some View {
        Text(text.dayTitle(form.day, today: today))
            .typography(Tokens.Typography.iOSBody)
            .foregroundStyle(isCalendarOpen ? Tokens.Theme.textAccent : Tokens.Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var dayChevron: some View {
        (isCalendarOpen ? Glyph.chevronDown : Glyph.chevronRight).image
            .resizable()
            .scaledToFit()
            .frame(width: 14, height: 14)
            .foregroundStyle(Tokens.Theme.iconSecondary)
            .accessibilityHidden(true)
    }

    /// The Amount row. At the accessibility text sizes the stepper stands under the title.
    @ViewBuilder private var amountRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
                FieldGlyph(.plus)
                FieldTitle("Amount")
                stepper
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Tokens.Dimension.space12)
            .padding(.horizontal, Tokens.Dimension.space16)
        } else {
            ListRow("Amount", icon: .plus) { stepper }
        }
    }

    private var stepper: some View {
        ValueStepper("Amount", value: Binding { form.amount } set: { form.setAmount($0) },
                     in: form.amountRange, step: form.step)
            .dynamicTypeSize(...DynamicTypeSize.large)
    }

    // MARK: - The badge and the note

    /// The badge the entry will show in the history.
    private var badgePreview: some View {
        HStack(spacing: Tokens.Dimension.space8) {
            Badge("Backfilled", icon: .arrowUturnBackward, iconLabel: "Backfilled", tone: .accent)
                .dynamicTypeSize(...DynamicTypeSize.large)
                .fixedSize()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Backfilled")
            Text("shown on this entry")
                .typography(Tokens.Typography.iOSFootnote)
                .foregroundStyle(Tokens.Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var note: some View {
        Text(form.isAlreadyDone
            ? text.alreadyDoneNote(for: form.day, today: today, value: form.value, dailyGoal: form.dailyGoal,
                                   unit: unit)
            : text.markNote(for: form.day, today: today, dailyGoal: form.dailyGoal, unit: unit))
            .typography(Tokens.Typography.iOSFootnote)
            .foregroundStyle(Tokens.Theme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Actions

    private func save() {
        guard !form.isAlreadyDone, !isSaving else { return }
        isSaving = true
        let (day, amount) = (form.day, form.amount)
        Task {
            // The moment is read at Save, not when the sheet opened: the entry shows it.
            let saved = await model.markPastDay(day, of: id, adding: amount, at: clock.now,
                                                settings: calendarSettings, in: .current)
            isSaving = false
            if saved {
                dismiss()
            } else {
                isSaveFailurePresented = true
            }
        }
    }
}

/// The glyph of a field that stands above its title, at the accessibility text sizes.
private struct FieldGlyph: View {
    private let glyph: Glyph

    init(_ glyph: Glyph) {
        self.glyph = glyph
    }

    var body: some View {
        glyph.image
            .resizable()
            .scaledToFit()
            .frame(width: 20, height: 20)
            .foregroundStyle(Tokens.Theme.iconAccent)
            .accessibilityHidden(true)
    }
}

/// The title of a field that stands above its value, at the accessibility text sizes.
private struct FieldTitle: View {
    private let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .typography(Tokens.Typography.iOSBody)
            .foregroundStyle(Tokens.Theme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
