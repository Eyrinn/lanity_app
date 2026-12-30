// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI

/// One habit on the Habits page: its emoji on a tile, its name, a line or two about it, and a
/// trailing control. The list draws the card behind the row (`HabitCard`).
///
/// The name stays on one line at every text size and is cut at the end when it does not fit.
/// The text under it wraps and is never cut, so every line the caller gives stays readable at
/// every text size. The emoji tile keeps its size at every text size. VoiceOver reads the name
/// and the lines as one element; the trailing control is its own element unless the caller
/// hides it.
///
/// A row given an action to open runs it on a tap anywhere outside its trailing control, and
/// VoiceOver reads the name and the lines as a button that runs it.
struct HabitListRow<Trailing: View>: View {
    private let emoji: String
    private let tone: EmojiTile.Tone
    private let name: String
    private let nameColor: Color
    private let detail: String
    private let trailing: Trailing
    private let open: (() -> Void)?

    /// - Parameters:
    ///   - emoji: The habit's emoji.
    ///   - tone: The fill of the emoji tile.
    ///   - name: The habit's name.
    ///   - nameColor: The colour of the name.
    ///   - detail: The text under the name. A line break in it starts a new line.
    ///   - open: What a tap on the row does, such as opening the habit's history.
    ///   - trailing: The control at the end of the row.
    init(emoji: String, tone: EmojiTile.Tone, name: String, nameColor: Color, detail: String,
         open: (() -> Void)? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.emoji = emoji
        self.tone = tone
        self.name = name
        self.nameColor = nameColor
        self.detail = detail
        self.trailing = trailing()
        self.open = open
    }

    var body: some View {
        HStack(spacing: Tokens.Dimension.space12) {
            EmojiTile(emoji, size: .medium, tone: tone)
                .dynamicTypeSize(.large)
            VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                Text(name)
                    .typography(Tokens.Typography.iOSHeadline)
                    .foregroundStyle(nameColor)
                    .lineLimit(1)
                Text(detail)
                    .typography(Tokens.Typography.iOSFootnote)
                    .foregroundStyle(Tokens.Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(open == nil ? [] : .isButton)
            .accessibilityAction { open?() }
            trailing
        }
        .padding(.vertical, Tokens.Dimension.space12)
        .padding(.leading, Tokens.Dimension.space12)
        .padding(.trailing, Tokens.Dimension.space16)
        .contentShape(.dragPreview, HabitCard.shape)
        .contentShape(.interaction, Rectangle())
        .onTapGesture { open?() }
    }
}

/// The drag handle at the end of an active habit's row. It shows that the row can be dragged;
/// the drag itself starts with a long press anywhere on the row. VoiceOver skips it, because
/// the row offers Move up and Move down.
struct DragHandle: View {
    var body: some View {
        Glyph.line3Horizontal.image
            .resizable()
            .scaledToFit()
            .frame(width: 20, height: 20)
            .foregroundStyle(Tokens.Theme.iconSecondary)
            .accessibilityHidden(true)
    }
}

/// The card behind a habit's row.
enum HabitCard {
    static var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Tokens.Dimension.radius20, style: .continuous)
    }

    /// The card as a list row's background.
    static var background: some View {
        shape.fill(Tokens.Theme.bgElevated)
    }
}

#Preview("Light") {
    HabitListRowPreview()
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    HabitListRowPreview()
        .preferredColorScheme(.dark)
}

private struct HabitListRowPreview: View {
    var body: some View {
        VStack(spacing: Tokens.Dimension.space8) {
            HabitListRow(emoji: "🏃", tone: .accent, name: "Run", nameColor: Tokens.Theme.textPrimary,
                         detail: "Tue, Sat · 1 time · 2 of 2 a week") {
                DragHandle()
            }
            .background(HabitCard.background)
            HabitListRow(emoji: "🎸", tone: .neutral, name: "Guitar practice",
                         nameColor: Tokens.Theme.textSecondary,
                         detail: "20 minutes a day\nArchived Nov 30") {
                Button("Restore") {}
                    .buttonStyle(.tinted(.compact))
            }
            .background(HabitCard.background)
        }
        .padding(Tokens.Dimension.space24)
        .background(Tokens.Theme.bgCanvas)
    }
}
