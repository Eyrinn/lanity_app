// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// The month calendar of the "Mark a past day" sheet: the month with an arrow to each side, the
/// weekdays from the first day of the week, the days, and a legend.
///
/// A day that can be chosen is a button; any other day is grey and takes no tap. The chosen day
/// is on a disc in the accent colour, and every other done day that can be chosen has a dot. An
/// arrow is disabled when there is no month to show on its side.
///
/// The days keep their size at every text size, so the seven columns always fit. The month and
/// the legend grow. VoiceOver reads each day that can be chosen by its full date.
struct PastDayCalendar: View {
    @Binding var form: PastDayForm
    /// What a tap on a day that can be chosen does, once the day is chosen.
    let onChoose: () -> Void

    @Environment(\.calendarSettings) private var calendarSettings
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            monthBar
            weekdays
            days
            legend
            Rectangle()
                .fill(Tokens.Theme.separator)
                .frame(height: 1)
        }
        .padding(Tokens.Dimension.space12)
    }

    private var text: HistoryText { HistoryText(locale: locale) }

    // MARK: - The month

    private var monthBar: some View {
        HStack(spacing: Tokens.Dimension.space20) {
            Text(text.monthTitle(form.month))
                .typography(Tokens.Typography.iOSHeadline)
                .foregroundStyle(Tokens.Theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            arrow(.chevronLeft, label: "Previous month", isEnabled: form.canShowPreviousMonth) {
                form.showPreviousMonth()
            }
            arrow(.chevronRight, label: "Next month", isEnabled: form.canShowNextMonth) {
                form.showNextMonth()
            }
        }
        .padding(.horizontal, Tokens.Dimension.space4)
    }

    /// A 20-point arrow that takes a touch over 40 by 44 points, so the two arrows' areas meet
    /// and do not overlap.
    private func arrow(_ glyph: Glyph, label: LocalizedStringKey, isEnabled: Bool,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            glyph.image
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(isEnabled ? Tokens.Theme.iconAccent : Tokens.Theme.disabledText)
                .padding(.horizontal, Tokens.Dimension.space20 / 2)
                .padding(.vertical, (TouchTarget.minimum - 20) / 2)
                .contentShape(Rectangle())
                .padding(.horizontal, -Tokens.Dimension.space20 / 2)
                .padding(.vertical, -(TouchTarget.minimum - 20) / 2)
        }
        .buttonStyle(CalendarButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }

    // MARK: - The days

    private var weekdays: some View {
        HStack(spacing: 0) {
            ForEach(HabitSummary.week(startingOn: calendarSettings.firstWeekday), id: \.self) { weekday in
                Text(HabitSummary(locale: locale).weekdayLetter(weekday))
                    .typography(Tokens.Typography.iOSFootnoteEmphasized)
                    .foregroundStyle(Tokens.Theme.textTertiary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(.large)
        // Each day reads its own weekday.
        .accessibilityHidden(true)
    }

    private var days: some View {
        VStack(spacing: 0) {
            ForEach(Array(form.weeks(startingOn: calendarSettings.firstWeekday).enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        if let day {
                            cell(day)
                        } else {
                            Color.clear
                                .frame(maxWidth: .infinity)
                                .frame(height: TouchTarget.minimum)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        .dynamicTypeSize(.large)
    }

    private func cell(_ day: Day) -> some View {
        let isChosen = day == form.day
        let canChoose = form.canChoose(day)
        let isDone = canChoose && form.isDone(day)
        return Button {
            form.choose(day)
            onChoose()
        } label: {
            VStack(spacing: 1) {
                Text(day.day, format: .number.locale(locale))
                    .typography(isChosen ? Tokens.Typography.iOSHeadline : Tokens.Typography.iOSBody)
                    .foregroundStyle(color(isChosen: isChosen, canChoose: canChoose))
                    .lineLimit(1)
                    .frame(width: 34, height: 34)
                    .background(isChosen ? Tokens.Theme.accentFill : .clear, in: Circle())
                Circle()
                    .fill(Tokens.Theme.progressFill)
                    .frame(width: 4, height: 4)
                    .opacity(isDone && !isChosen ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: TouchTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(CalendarButtonStyle())
        .disabled(!canChoose)
        .accessibilityLabel(text.spokenDay(day))
        .accessibilityValue(isDone ? Text("done", comment: "What VoiceOver adds for a done day in the calendar of past days.") : Text(verbatim: ""))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func color(isChosen: Bool, canChoose: Bool) -> Color {
        if isChosen { return Tokens.Theme.textOnAccent }
        return canChoose ? Tokens.Theme.textPrimary : Tokens.Theme.disabledText
    }

    // MARK: - The legend

    private var legend: some View {
        HStack(spacing: Tokens.Dimension.space8) {
            Circle()
                .fill(Tokens.Theme.progressFill)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(text.calendarLegend(hasClosedPastDay: form.hasClosedPastDay))
                .typography(Tokens.Typography.iOSFootnote)
                .foregroundStyle(Tokens.Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, Tokens.Dimension.space4)
    }
}

/// A button of the calendar, drawn as its label is. The plain style also fades a disabled
/// button, which would make the disabled colour of a grey day and of an arrow lighter than it is.
private struct CalendarButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
