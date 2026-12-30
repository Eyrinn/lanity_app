// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI
import UIKit

/// The Notifications section of the habit editor: the "Remind me" switch, a row for each
/// reminder time, "Add time" while the habit has fewer than 10 times, and a note under them.
///
/// A tap on a time opens a wheel under it. The time shows the wheel's value as the wheel
/// turns, and the habit takes that value when the wheel closes. A time set to one the habit
/// already has becomes that time, and the rows stay in order. The remove button of the last
/// time is disabled. With the switch off, the rows and "Add time" are hidden and the times are
/// kept.
///
/// When the user turned notifications off for the app, a card above the rows says so while the
/// switch is on, with a button that opens the app's page in the system Settings. The switch and
/// the times stay editable.
struct NotificationsSection: View {
    @Binding var form: HabitForm
    /// The user's answer about notifications.
    let answer: NotificationAnswer

    /// The time whose wheel is open, as the habit has it.
    @State private var editing: ReminderTime?
    /// The value of the open wheel.
    @State private var picked = Date()

    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    /// The space from the leading edge of a reminder row to its time: the row's padding, the
    /// bell and the gap after it.
    private static let timeInset = Tokens.Dimension.space16 + 20 + Tokens.Dimension.space12

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            SectionHeader("Notifications")
            if answer == .denied && form.remindersEnabled {
                deniedNote
            }
            Card {
                VStack(spacing: 0) {
                    ToggleRow("Remind me", icon: .bell, isOn: $form.remindersEnabled)
                        .overlay(alignment: .bottom) {
                            if form.remindersEnabled {
                                separator(inset: Tokens.Dimension.space16)
                            }
                        }
                    if form.remindersEnabled {
                        ForEach(form.reminders, id: \.self) { time in
                            row(time)
                                .overlay(alignment: .bottom) {
                                    if time != form.reminders.last || form.canAddReminder {
                                        separator(inset: Self.timeInset)
                                    }
                                }
                        }
                        if form.canAddReminder {
                            Button { form.addReminder() } label: {
                                ActionRow("Add time", glyph: .plus,
                                          textColor: Tokens.Theme.textAccent, iconColor: Tokens.Theme.iconAccent)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            EditorNote(Text("Up to 10 times a day. Turn the switch off to mute this habit."))
        }
    }

    // MARK: - A reminder time

    private func row(_ time: ReminderTime) -> some View {
        HStack(spacing: Tokens.Dimension.space12) {
            Glyph.bell.image
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(Tokens.Theme.iconAccent)
                .accessibilityHidden(true)
            chip(time)
            Spacer(minLength: 0)
            removeButton(time)
        }
        .padding(.vertical, Tokens.Dimension.space12)
        .padding(.horizontal, Tokens.Dimension.space16)
        .accessibilityElement(children: .contain)
    }

    /// The time on its chip. A tap opens the wheel under it, and the chip takes the accent tint
    /// while the wheel is open. The chip keeps its drawn size at the accessibility text sizes.
    private func chip(_ time: ReminderTime) -> some View {
        let isEditing = editing == time
        let shown = isEditing ? ReminderTime(picked, in: .current) ?? time : time
        return Button {
            picked = time.date(in: .current)
            editing = time
        } label: {
            Text(text(of: shown))
                .typography(Tokens.Typography.iOSBody)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(isEditing ? Tokens.Theme.textAccent : Tokens.Theme.textPrimary)
                .padding(.vertical, Tokens.Dimension.space4)
                .padding(.horizontal, Tokens.Dimension.space12)
                .frame(minHeight: 32)
                .background(isEditing ? Tokens.Theme.accentTint : Tokens.Theme.controlFill,
                            in: RoundedRectangle(cornerRadius: Tokens.Dimension.radius8, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityLabel(Text("Reminder time"))
        .accessibilityValue(Text(text(of: shown)))
        .accessibilityHint(Text("Opens a wheel to change the time."))
        .popover(isPresented: wheelBinding(for: time), attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            wheel
        }
    }

    /// A wheel of the hours and minutes, in the device's 12- or 24-hour clock.
    private var wheel: some View {
        DatePicker("Time", selection: $picked, displayedComponents: .hourAndMinute)
            .datePickerStyle(.wheel)
            .labelsHidden()
            .frame(width: 192, height: 180)
            .clipped()
            .padding(.vertical, Tokens.Dimension.space8)
            .padding(.horizontal, Tokens.Dimension.space12)
            .presentationCompactAdaptation(.popover)
            // In dark the sheet colour sets the wheel apart from the card under it.
            .presentationBackground(colorScheme == .dark ? Tokens.Theme.bgSheet : Tokens.Theme.bgElevated)
    }

    /// Whether the wheel of `time` is open. Closing it gives the habit the wheel's value.
    private func wheelBinding(for time: ReminderTime) -> Binding<Bool> {
        Binding {
            editing == time
        } set: { isOpen in
            guard !isOpen, editing == time else { return }
            if let new = ReminderTime(picked, in: .current) {
                form.changeReminder(time, to: new)
            }
            editing = nil
        }
    }

    /// A 32-point disc with a minus, which takes a 44-point touch. It is disabled for the last
    /// time, which stays while the switch is on.
    private func removeButton(_ time: ReminderTime) -> some View {
        let isEnabled = form.canRemoveReminder(time)
        return Button {
            form.removeReminder(time)
        } label: {
            Glyph.minus.image
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .foregroundStyle(isEnabled ? Tokens.Theme.iconDestructive : Tokens.Theme.disabledText)
                .frame(width: 32, height: 32)
                .background(isEnabled ? Tokens.Theme.statusDestructiveTint : Tokens.Theme.disabledFill,
                            in: Circle())
                .padding((TouchTarget.minimum - 32) / 2)
                .contentShape(Rectangle())
                .padding(-(TouchTarget.minimum - 32) / 2)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(Text("Remove \(text(of: time))"))
        .accessibilityHint(isEnabled ? Text(verbatim: "") : Text("At least one time stays while reminders are on."))
    }

    // MARK: - Notifications denied

    private var deniedNote: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space12) {
            HStack(alignment: .top, spacing: Tokens.Dimension.space12) {
                Glyph.info.image
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(Tokens.Theme.iconSecondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                    Text("Notifications are off")
                        .typography(Tokens.Typography.iOSHeadline)
                        .foregroundStyle(Tokens.Theme.textPrimary)
                    Text("Lanity can’t remind you: notifications are turned off for it in iOS Settings. Your times are kept.")
                        .typography(Tokens.Typography.iOSFootnote)
                        .foregroundStyle(Tokens.Theme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                Text("Open Settings")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.tinted)
        }
        .padding(Tokens.Dimension.space16)
        .background(Tokens.Theme.bgElevated,
                    in: RoundedRectangle(cornerRadius: Tokens.Dimension.radius20, style: .continuous))
    }

    // MARK: - Helpers

    private func separator(inset: CGFloat) -> some View {
        Rectangle()
            .fill(Tokens.Theme.separator)
            .frame(height: 1)
            .padding(.leading, inset)
    }

    /// `time` in the device's clock: two-digit hours on a 24-hour clock, such as "08:00", and
    /// the locale's short time on a 12-hour clock, such as "8:00 AM".
    private func text(of time: ReminderTime) -> String {
        guard Self.usesTwelveHourClock(locale) else {
            return String(format: "%02d:%02d", time.hour, time.minute)
        }
        return time.date(in: .current).formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale))
    }

    /// Whether `locale` shows the hour of a time on a 12-hour clock, with AM and PM.
    static func usesTwelveHourClock(_ locale: Locale) -> Bool {
        DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale)?.contains("a") ?? false
    }
}

extension ReminderTime {
    /// The day that gives a time of day a date, for a date picker and a date format. It is
    /// fixed, so one time always gives the same date.
    private static let referenceComponents = DateComponents(year: 2001, month: 1, day: 1)

    /// This time of day on the reference day in `calendar`.
    func date(in calendar: Calendar) -> Date {
        var components = Self.referenceComponents
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components) ?? Date(timeIntervalSinceReferenceDate: 0)
    }

    /// The hour and the minute of `date` in `calendar`.
    init?(_ date: Date, in calendar: Calendar) {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        guard let hour = components.hour, let minute = components.minute else { return nil }
        self.init(hour: hour, minute: minute)
    }
}
