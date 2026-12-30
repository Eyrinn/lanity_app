// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// A card with the done days of a week or a month against its goal: a label, such as
/// "This week", the count, such as "3 of 6", "days done", and a bar that fills in proportion.
/// VoiceOver reads it as one element.
struct StatCard: View {
    let label: String
    let progress: HabitProgress

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            Text(label)
                .typography(Tokens.Typography.iOSFootnote)
                .foregroundStyle(Tokens.Theme.textSecondary)
            Text(HistoryText(locale: locale).progress(progress))
                .typography(Tokens.Typography.displayCard)
                .foregroundStyle(Tokens.Theme.textPrimary)
            Text("days done", comment: "The caption under the done days of a week or a month in a habit's history, such as \"3 of 6\".")
                .typography(Tokens.Typography.iOSFootnote)
                .foregroundStyle(Tokens.Theme.textTertiary)
            ProgressBar(value: progress.target > 0 ? Double(progress.done) / Double(progress.target) : 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(Tokens.Dimension.space16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Tokens.Theme.bgElevated, in: HabitCard.shape)
        .accessibilityElement(children: .combine)
    }
}

/// The card of one day in a habit's history: the day's title and its value against the daily
/// goal in force that day, with a check mark when the day is done, then each entry, or
/// "Nothing recorded" when it has none.
///
/// At the accessibility text sizes the value moves under the title, and each entry's amount
/// moves under its time.
struct DayCard: View {
    let detail: HistoryDays.Detail
    let today: Day
    let unit: String
    let now: Date

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if detail.entries.isEmpty {
                Text("Nothing recorded", comment: "A day in a habit's history that has no entries.")
                    .typography(Tokens.Typography.iOSFootnote)
                    .foregroundStyle(Tokens.Theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Tokens.Dimension.space16)
                    .padding(.bottom, Tokens.Dimension.space12)
            } else {
                ForEach(Array(detail.entries.enumerated()), id: \.element.id) { index, entry in
                    HistoryEntryRow(entry: entry, unit: unit, now: now,
                                    showsSeparator: index < detail.entries.count - 1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.Theme.bgElevated, in: HabitCard.shape)
        .clipShape(HabitCard.shape)
    }

    private var text: HistoryText { HistoryText(locale: locale) }

    private var header: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Dimension.space4))
            : AnyLayout(HStackLayout(spacing: Tokens.Dimension.space8))
        return layout {
            Text(text.dayTitle(detail.day, today: today))
                .typography(Tokens.Typography.iOSHeadline)
                .foregroundStyle(Tokens.Theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: Tokens.Dimension.space8) {
                if detail.isDone {
                    Glyph.checkmark.image
                        .resizable()
                        .scaledToFit()
                        .frame(width: 14, height: 14)
                        .foregroundStyle(Tokens.Theme.iconAccent)
                        .accessibilityHidden(true)
                }
                Text(text.total(detail.value, of: detail.dailyGoal, unit: unit))
                    .typography(Tokens.Typography.iOSSubheadlineEmphasized)
                    .foregroundStyle(detail.isDone ? Tokens.Theme.textAccent : Tokens.Theme.textSecondary)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityLabel(text.spokenTotal(detail.value, of: detail.dailyGoal, unit: unit,
                                                         isDone: detail.isDone))
            }
        }
        .padding(.horizontal, Tokens.Dimension.space16)
        .padding(.top, Tokens.Dimension.space12)
        .padding(.bottom, Tokens.Dimension.space8)
    }
}

/// One entry of a day in a habit's history: the time it was written and the amount it adds.
/// A backfilled entry shows "—" for its time, a "Backfilled" badge and when it was entered; a
/// correction shows a "Corrected" badge. VoiceOver reads the entry as one element.
struct HistoryEntryRow: View {
    let entry: Entry
    let unit: String
    let now: Date
    /// Whether a line under the entry parts it from the next one.
    let showsSeparator: Bool

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                    time
                    detail
                }
                .padding(.vertical, Tokens.Dimension.space12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { separator }
                .padding(.leading, Tokens.Dimension.space16)
            } else {
                HStack(alignment: .top, spacing: Tokens.Dimension.space12) {
                    // The column is as wide as the widest time, so the amounts of all rows
                    // line up.
                    ZStack(alignment: .leading) {
                        Text(text.time(of: Self.widestTime)).hidden()
                        time
                    }
                    .frame(minWidth: 48, alignment: .leading)
                    .padding(.vertical, Tokens.Dimension.space12)
                    detail
                        .padding(.vertical, Tokens.Dimension.space12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .bottom) { separator }
                }
                .padding(.leading, Tokens.Dimension.space16)
            }
        }
        .typography(Tokens.Typography.iOSSubheadline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
    }

    private var text: HistoryText { HistoryText(locale: locale) }

    private var time: some View {
        Text(entry.kind == .backfill ? "—" : text.time(of: entry.recordedAt))
            .typography(Tokens.Typography.iOSSubheadline)
            .foregroundStyle(Tokens.Theme.textSecondary)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
            Text(text.amount(entry.delta, unit: unit))
                .typography(Tokens.Typography.iOSBody)
                .foregroundStyle(Tokens.Theme.textPrimary)
            switch entry.kind {
            case .backfill:
                Badge("Backfilled", icon: .arrowUturnBackward, iconLabel: "Backfilled", tone: .accent)
                    .dynamicTypeSize(...DynamicTypeSize.large)
                Text(text.entered(at: entry.recordedAt, now: now))
                    .typography(Tokens.Typography.iOSFootnote)
                    .foregroundStyle(Tokens.Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            case .correction:
                Badge("Corrected", icon: .pencil, iconLabel: "Corrected", tone: .neutral)
                    .dynamicTypeSize(...DynamicTypeSize.large)
            case .tap:
                EmptyView()
            }
        }
        // The line under the entry runs to the edge of the card.
        .padding(.trailing, Tokens.Dimension.space16)
    }

    @ViewBuilder private var separator: some View {
        if showsSeparator {
            Rectangle()
                .fill(Tokens.Theme.separator)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    /// The entry as VoiceOver reads it, such as "07:52, −1 time, Corrected".
    private var spokenLabel: String {
        let amount = text.amount(entry.delta, unit: unit)
        switch entry.kind {
        case .tap:
            return [text.time(of: entry.recordedAt), amount].joined(separator: ", ")
        case .correction:
            let corrected = String(localized: "Corrected", comment: "The badge of a correction entry in a habit's history.")
            return [text.time(of: entry.recordedAt), amount, corrected].joined(separator: ", ")
        case .backfill:
            let backfilled = String(localized: "Backfilled", comment: "The badge of an entry recorded later for a past day in a habit's history.")
            return [amount, backfilled, text.entered(at: entry.recordedAt, now: now)].joined(separator: ", ")
        }
    }

    /// A moment whose time is the widest a clock writes: two digits for the hour, in the
    /// afternoon.
    private static let widestTime: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 22, minute: 22)) ?? .now
    }()
}

/// The banner at the top of an archived habit's history: the day it was archived, that it is
/// hidden from Day and keeps its history, and Restore, which makes it active again.
struct ArchivedBanner: View {
    let title: String
    let restore: () -> Void

    var body: some View {
        HStack(spacing: Tokens.Dimension.space12) {
            Glyph.archivebox.image
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(Tokens.Theme.iconSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                Text(title)
                    .typography(Tokens.Typography.iOSHeadline)
                    .foregroundStyle(Tokens.Theme.textPrimary)
                Text("Hidden from Day. Its history is kept.",
                     comment: "The note on the banner of an archived habit's history.")
                    .typography(Tokens.Typography.iOSFootnote)
                    .foregroundStyle(Tokens.Theme.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button("Restore", action: restore)
                .buttonStyle(.tinted)
                .fixedSize()
        }
        .padding(Tokens.Dimension.space16)
        .frame(maxWidth: .infinity)
        .background(Tokens.Theme.bgElevated, in: HabitCard.shape)
    }
}
