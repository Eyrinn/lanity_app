// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI

/// One habit on the Habits page: its emoji on a tile, its name, a line or two about it, and a
/// trailing control. The list draws the card behind the row (`HabitCard`), so the list's own
/// controls in the row, such as the reorder handle, sit on the card too.
///
/// The name stays on one line at every text size and is cut at the end when it does not fit.
/// The text under it wraps. With a line limit, it is cut at the end after that many lines,
/// except at the accessibility text sizes, where it wraps without a limit. The emoji tile keeps its size at every text size. VoiceOver reads the name and the
/// lines as one element; the trailing control is its own element unless the caller hides it.
struct HabitListRow<Trailing: View>: View {
    private let emoji: String
    private let tone: EmojiTile.Tone
    private let name: String
    private let nameColor: Color
    private let detail: String
    private let detailLines: Int?
    private let trailing: Trailing

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameters:
    ///   - emoji: The habit's emoji.
    ///   - tone: The fill of the emoji tile.
    ///   - name: The habit's name.
    ///   - nameColor: The colour of the name.
    ///   - detail: The text under the name. A line break in it starts a new line.
    ///   - detailLines: The most lines of `detail` shown below the accessibility text sizes, or
    ///     nil for no limit.
    ///   - trailing: The control at the end of the row.
    init(emoji: String, tone: EmojiTile.Tone, name: String, nameColor: Color, detail: String,
         detailLines: Int?, @ViewBuilder trailing: () -> Trailing) {
        self.emoji = emoji
        self.tone = tone
        self.name = name
        self.nameColor = nameColor
        self.detail = detail
        self.detailLines = detailLines
        self.trailing = trailing()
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
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : detailLines)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            trailing
        }
        .padding(.vertical, Tokens.Dimension.space12)
        .padding(.leading, Tokens.Dimension.space12)
        .padding(.trailing, Tokens.Dimension.space16)
        .contentShape(.dragPreview, HabitCard.shape)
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
                         detail: "Tue, Sat · 1 time · 2 of 2 a week", detailLines: nil) {
                EmptyView()
            }
            .background(HabitCard.background)
            HabitListRow(emoji: "🎸", tone: .neutral, name: "Guitar practice",
                         nameColor: Tokens.Theme.textSecondary,
                         detail: "20 minutes a day\nArchived Nov 30", detailLines: 2) {
                Button("Restore") {}
                    .buttonStyle(.tinted(.compact))
            }
            .background(HabitCard.background)
        }
        .padding(Tokens.Dimension.space24)
        .background(Tokens.Theme.bgCanvas)
    }
}
