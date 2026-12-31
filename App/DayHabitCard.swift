// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Core
import DesignSystem
import SwiftUI

/// One habit on the Day page: its emoji on a tile, its name, the week's done days, today's
/// value against the daily goal with its unit, and the button that adds a step.
///
/// A habit still short of its goal is on a filled card with a progress bar of today's value.
/// A done habit is on an outlined card with no bar, its value in the accent colour, and a check
/// in place of +, which does nothing on a tap.
///
/// The name stays on one line and is cut at the end when it does not fit; the value keeps its
/// width. At the accessibility text sizes the tile and the button sit on top, and the name,
/// the value and the week wrap below them. The tile is medium at the standard text sizes and
/// large at the accessibility text sizes; it does not grow with the text size otherwise. The
/// button keeps its size at every text size.
///
/// VoiceOver reads the card as one element: the name, the value with its unit and the week.
/// Its default action is the + of a card still short of its goal.
struct DayHabitCard: View {
    let habit: DayHabit
    let text: DayText
    let onAdd: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityLayout
            } else {
                standardLayout
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { background }
        .contentShape(Self.shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(habit.name))
        .accessibilityValue(Text(verbatim: accessibilityValue))
        .accessibilityAddTraits(habit.isDone ? [] : .isButton)
        .accessibilityHint(habit.isDone ? Text(verbatim: "") : Text("Adds one step."))
        .accessibilityIdentifier("dayCard")
        .accessibilityAction {
            if !habit.isDone { onAdd() }
        }
    }

    // MARK: - Layouts

    private var standardLayout: some View {
        VStack(spacing: Tokens.Dimension.space12) {
            HStack(spacing: Tokens.Dimension.space12) {
                tile
                VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                    name
                        .lineLimit(1)
                    week
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: Tokens.Dimension.space4) {
                    amount
                        .dayTypography(Tokens.Typography.iOSHeadline)
                    unit
                        .dayTypography(Tokens.Typography.iOSFootnote)
                }
                .multilineTextAlignment(.trailing)
                .fixedSize()
                button
            }
            if !habit.isDone {
                ProgressBar(value: habit.fraction)
            }
        }
        .padding(Tokens.Dimension.space12 + borderInset)
    }

    private var accessibilityLayout: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            HStack(spacing: Tokens.Dimension.space12) {
                tile
                Spacer(minLength: 0)
                button
            }
            name
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Dimension.space12) {
                    amount
                    unit
                }
                VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                    amount
                    unit
                }
            }
            .dayTypography(Tokens.Typography.iOSBody)
            week
                .fixedSize(horizontal: false, vertical: true)
            if !habit.isDone {
                ProgressBar(value: habit.fraction)
            }
        }
        .padding(Tokens.Dimension.space16 + borderInset)
    }

    // MARK: - Parts

    private var tile: some View {
        EmojiTile(habit.emoji, size: dynamicTypeSize.isAccessibilitySize ? .large : .medium,
                  tone: habit.isDone ? .done : .accent)
            .dynamicTypeSize(.large)
    }

    private var name: some View {
        Text(habit.name)
            .dayTypography(Tokens.Typography.iOSHeadline)
            .foregroundStyle(Tokens.Theme.textPrimary)
    }

    private var week: some View {
        Text(verbatim: text.week(habit.week))
            .dayTypography(Tokens.Typography.iOSFootnote)
            .foregroundStyle(Tokens.Theme.textSecondary)
    }

    private var amount: some View {
        Text(verbatim: text.amount(habit.value, of: habit.dailyGoal))
            .foregroundStyle(habit.isDone ? Tokens.Theme.textAccent : Tokens.Theme.textPrimary)
    }

    private var unit: some View {
        Text(verbatim: text.unit(habit.unit, goal: habit.dailyGoal))
            .foregroundStyle(Tokens.Theme.textSecondary)
    }

    private var button: some View {
        AddStepButton(isDone: habit.isDone, action: onAdd)
    }

    @ViewBuilder private var background: some View {
        if habit.isDone {
            Self.shape.strokeBorder(Tokens.Theme.borderSubtle, lineWidth: Self.borderWidth)
        } else {
            Self.shape.fill(Tokens.Theme.bgElevated)
        }
    }

    /// The width of the outline of a done card.
    private static let borderWidth: CGFloat = 1

    /// The outline of a done card lies inside the card and takes up room of its own, so the
    /// content of a done card sits that much farther in, and the card is that much taller.
    private var borderInset: CGFloat {
        habit.isDone ? Self.borderWidth : 0
    }

    private var accessibilityValue: String {
        [text.amount(habit.value, of: habit.dailyGoal) + " " + text.unit(habit.unit, goal: habit.dailyGoal),
         text.week(habit.week)].joined(separator: ", ")
    }

    static var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Tokens.Dimension.radius20, style: .continuous)
    }
}

/// The 40-point button at the end of a Day card: + on the accent tint while the habit is
/// short of its goal, and a check on the accent fill once it is done. It takes a touch in a
/// 44-point square around its centre. The check does nothing on a tap.
///
/// VoiceOver skips it: the card it is on reads as one element, whose default action it is.
struct AddStepButton: View {
    let isDone: Bool
    let action: () -> Void

    private static let side: CGFloat = 40
    private static let touchMargin = (TouchTarget.minimum - side) / 2

    var body: some View {
        Button {
            if !isDone { action() }
        } label: {
            (isDone ? Glyph.checkmark : Glyph.plus).image
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
                .foregroundStyle(isDone ? Tokens.Theme.iconOnAccent : Tokens.Theme.iconAccent)
                .frame(width: Self.side, height: Self.side)
                .background(isDone ? Tokens.Theme.accentFill : Tokens.Theme.accentTint, in: Self.outline)
                .overlay {
                    if isDone {
                        Self.outline.strokeBorder(Tokens.Theme.accentStroke, lineWidth: 1)
                    }
                }
                .padding(Self.touchMargin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-Self.touchMargin)
        .accessibilityHidden(true)
    }

    private static var outline: RoundedRectangle {
        RoundedRectangle(cornerRadius: Tokens.Dimension.radius16, style: .continuous)
    }
}

/// The banner above the Done section once every habit scheduled today is done: a party emoji
/// on a tile, a title and a note, on the tint for something done.
struct AllDoneBanner: View {
    var body: some View {
        HStack(spacing: Tokens.Dimension.space12) {
            EmojiTile("🎉", size: .medium, tone: .done)
                .dynamicTypeSize(.large)
            VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                Text("All done for today")
                    .dayTypography(Tokens.Typography.iOSHeadline)
                    .foregroundStyle(Tokens.Theme.textPrimary)
                Text("Everything planned for today is complete. See you tomorrow.")
                    .dayTypography(Tokens.Typography.iOSFootnote)
                    .foregroundStyle(Tokens.Theme.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Tokens.Dimension.space16)
        .background(Tokens.Theme.statusDoneTint,
                    in: RoundedRectangle(cornerRadius: Tokens.Dimension.radius20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    DayHabitCardPreview()
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    DayHabitCardPreview()
        .preferredColorScheme(.dark)
}

private struct DayHabitCardPreview: View {
    var body: some View {
        VStack(spacing: Tokens.Dimension.space8) {
            DayHabitCard(habit: DayHabit(id: UUID(), emoji: "💧", name: "Water", unit: "ml", value: 750,
                                    dailyGoal: 2000, week: HabitProgress(done: 2, target: 5)),
                    text: DayText()) {}
            AllDoneBanner()
            DayHabitCard(habit: DayHabit(id: UUID(), emoji: "⏰", name: "Wake up on time", unit: "times",
                                    value: 1, dailyGoal: 1, week: HabitProgress(done: 4, target: 5)),
                    text: DayText()) {}
        }
        .padding(Tokens.Dimension.space24)
        .background(Tokens.Theme.bgCanvas)
    }
}
