// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

/// A dialog that tells something and asks nothing, such as a short guide: a title, a close
/// button, and the content under them.
///
/// Show it as the content of a system sheet. The dialog sets the sheet's height to its own, up
/// to the height the system allows, and the sheet's background to the sheet colour. When the
/// content is taller than the sheet, as on a small screen or at a large text size, it scrolls.
/// The sheet's corners, its position, the dimming behind it and a drag to close it are the
/// system's.
///
/// VoiceOver reads the title as a heading, and the close button with the label it is given.
public struct InfoDialog<Content: View>: View {
    private let title: LocalizedStringKey
    private let closeLabel: LocalizedStringKey
    private let onClose: () -> Void
    private let scrolls: Bool
    private let content: Content

    /// The height of the dialog's content, which the sheet takes.
    @State private var height: CGFloat = 0

    /// - Parameters:
    ///   - title: The title at the top of the dialog.
    ///   - closeLabel: What VoiceOver reads for the close button.
    ///   - onClose: Closes the dialog.
    public init(
        _ title: LocalizedStringKey,
        closeLabel: LocalizedStringKey,
        onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.init(title, closeLabel: closeLabel, scrolls: true, onClose: onClose, content: content)
    }

    /// - Parameter scrolls: Whether the content scrolls. `ImageRenderer` draws nothing inside a
    ///   scroll view, so a dialog drawn into an image is made with `false`, at its full height.
    init(
        _ title: LocalizedStringKey,
        closeLabel: LocalizedStringKey,
        scrolls: Bool,
        onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.closeLabel = closeLabel
        self.onClose = onClose
        self.scrolls = scrolls
        self.content = content()
    }

    public var body: some View {
        if scrolls {
            ScrollView(.vertical) {
                panel
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .presentationDetents(height > 0 ? [.height(height)] : [.medium])
            .presentationBackground(Tokens.Theme.bgSheet)
        } else {
            panel
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space16) {
            HStack(spacing: Tokens.Dimension.space12) {
                Text(title)
                    .typography(Tokens.Typography.displayCard)
                    .foregroundStyle(Tokens.Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                IconButton(.xmark, label: closeLabel, style: .plain, action: onClose)
            }
            content
        }
        .padding(Tokens.Dimension.space20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Light") {
    InfoDialogPreview()
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    InfoDialogPreview()
        .preferredColorScheme(.dark)
}

private struct InfoDialogPreview: View {
    @State private var isPresented = true

    var body: some View {
        Button("Show the dialog") { isPresented = true }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Tokens.Theme.bgCanvas)
            .sheet(isPresented: $isPresented) {
                InfoDialog("How to use", closeLabel: "Close", onClose: { isPresented = false }) {
                    VStack(spacing: Tokens.Dimension.space8) {
                        ForEach(["🌱", "👆", "✅"], id: \.self) { emoji in
                            Card {
                                HStack(alignment: .top, spacing: Tokens.Dimension.space12) {
                                    EmojiTile(emoji)
                                    Text("A short step of the guide, two lines long at most sizes.")
                                        .typography(Tokens.Typography.iOSSubheadline)
                                        .foregroundStyle(Tokens.Theme.textSecondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(Tokens.Dimension.space16)
                            }
                        }
                    }
                }
            }
    }
}
