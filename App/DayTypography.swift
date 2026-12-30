// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI

extension View {
    /// Draws the text in this view with a text style of the design, as `typography(_:)` does,
    /// except at the accessibility text sizes. There the design draws the lines as far apart
    /// as the system font draws them, not at the style's ratio of the font size, so the text
    /// keeps the font's own line height.
    func dayTypography(_ token: TypographyToken) -> some View {
        modifier(DayTypographyModifier(token: token))
    }
}

private struct DayTypographyModifier: ViewModifier {
    let token: TypographyToken
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.typography(dynamicTypeSize.isAccessibilitySize ? token.withFontLineHeight : token)
    }
}

private extension TypographyToken {
    /// The same style with no space added between the lines: a line height of zero is
    /// shorter than any font's own, and the modifier never takes space away.
    var withFontLineHeight: TypographyToken {
        TypographyToken(textStyle: textStyle, design: design, weight: weight, tracking: tracking, lineHeight: 0)
    }
}
