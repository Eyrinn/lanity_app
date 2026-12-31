// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI

/// What a page shows in place of a list that has nothing in it: an emoji on a tile, a title,
/// a note, and an action when there is one.
///
/// The emoji tile keeps its size at every text size; the title and the note grow and wrap.
struct EmptyState<Action: View>: View {
    private let emoji: String
    private let tone: EmojiTile.Tone
    private let title: LocalizedStringKey
    private let message: LocalizedStringKey
    private let action: Action?
    private var followsDayTypography = false

    /// - Parameters:
    ///   - emoji: The emoji on the tile.
    ///   - tone: The fill of the tile.
    ///   - title: What the page has nothing of.
    ///   - message: What the user can do about it.
    ///   - action: A button below the note.
    init(_ emoji: String, tone: EmojiTile.Tone = .accent, title: LocalizedStringKey,
         message: LocalizedStringKey, @ViewBuilder action: () -> Action) {
        self.emoji = emoji
        self.tone = tone
        self.title = title
        self.message = message
        self.action = action()
    }

    var body: some View {
        VStack(spacing: Tokens.Dimension.space12) {
            EmojiTile(emoji, size: .large, tone: tone)
                .dynamicTypeSize(.large)
            Text(title)
                .dayTypography(Tokens.Typography.displayCard, isEnabled: followsDayTypography)
                .foregroundStyle(Tokens.Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .dayTypography(Tokens.Typography.iOSSubheadline, isEnabled: followsDayTypography)
                .foregroundStyle(Tokens.Theme.textSecondary)
            if let action {
                action
                    .padding(.top, Tokens.Dimension.space4)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, Tokens.Dimension.space32)
        .padding(.horizontal, Tokens.Dimension.space24)
        .frame(maxWidth: .infinity)
    }

    /// The same empty state with its title and note drawn as the Day page draws its text: at
    /// the accessibility text sizes, the lines are as far apart as the system font draws them.
    func dayTypography() -> Self {
        var copy = self
        copy.followsDayTypography = true
        return copy
    }
}

extension EmptyState where Action == EmptyView {
    /// An empty state with no action.
    init(_ emoji: String, tone: EmojiTile.Tone = .accent, title: LocalizedStringKey,
         message: LocalizedStringKey) {
        self.emoji = emoji
        self.tone = tone
        self.title = title
        self.message = message
        action = nil
    }
}
