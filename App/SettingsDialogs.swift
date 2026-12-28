// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI

/// The How to use dialog: a short guide to the app, one card for each entry of `steps`.
struct HowToUseDialog: View {
    /// One card of the guide.
    struct Step: Identifiable {
        let emoji: String
        let title: LocalizedStringKey
        let body: LocalizedStringKey

        var id: String { emoji }
    }

    /// The steps, in the order the dialog shows them.
    static let steps = [
        Step(emoji: "🌱", title: "Add a habit",
             body: "On Habits, tap + and set the goal, the days and a weekly quota."),
        Step(emoji: "👆", title: "Tap + to count",
             body: "On Day, each tap adds one step. Long press a row to correct today’s value."),
        Step(emoji: "✅", title: "Done moves down",
             body: "When a habit reaches today’s goal, it moves to Done."),
        Step(emoji: "🗓️", title: "Fix a past day",
             body: "Open a habit and tap Mark a past day. Such entries are marked as backfilled."),
        Step(emoji: "👉", title: "Swipe between screens",
             body: "Habits are one screen to the right of Day; what’s coming is one screen to the left."),
    ]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        InfoDialog("How to use", closeLabel: "Close", onClose: { dismiss() }) {
            VStack(spacing: Tokens.Dimension.space8) {
                ForEach(Self.steps) { step in
                    Card {
                        HStack(alignment: .top, spacing: Tokens.Dimension.space12) {
                            EmojiTile(step.emoji, size: .medium, tone: .accent)
                            VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                                Text(step.title)
                                    .typography(Tokens.Typography.iOSHeadline)
                                    .foregroundStyle(Tokens.Theme.textPrimary)
                                Text(step.body)
                                    .typography(Tokens.Typography.iOSSubheadline)
                                    .foregroundStyle(Tokens.Theme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(Tokens.Dimension.space16)
                    }
                    // VoiceOver reads the title and the text of a card as one element.
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// The version and the build of the app, as its bundle gives them.
struct AppVersion: Equatable {
    let version: String
    let build: String

    /// The version and the build in `info`, a bundle's information property list. A key that
    /// is missing reads as an empty text.
    init(info: [String: Any]?) {
        version = info?["CFBundleShortVersionString"] as? String ?? ""
        build = info?["CFBundleVersion"] as? String ?? ""
    }

    /// The version and the build of this app.
    static var current: AppVersion { AppVersion(info: Bundle.main.infoDictionary) }
}

/// The About Lanity dialog: the app's tile, its name, its version and build, what it is, and
/// links to its source code and its license.
struct AboutDialog: View {
    /// The public repository of the app's source code.
    static let sourceCodeURL = URL(string: "https://github.com/Eyrinn/lanity_app")!
    /// The text of the app's license, the Mozilla Public License 2.0.
    static let licenseURL = URL(string: "https://mozilla.org/MPL/2.0/")!

    private let version: AppVersion

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    init(version: AppVersion = .current) {
        self.version = version
    }

    var body: some View {
        InfoDialog("About Lanity", closeLabel: "Close", onClose: { dismiss() }) {
            VStack(spacing: Tokens.Dimension.space8) {
                // 20 points from the tile to the name: this padding and the stack's spacing.
                AppTile()
                    .padding(.bottom, Tokens.Dimension.space12)
                Text(verbatim: "Lanity")
                    .typography(Tokens.Typography.displayTitle)
                    .foregroundStyle(Tokens.Theme.textPrimary)
                Text("Version \(version.version) (\(version.build))")
                    .typography(Tokens.Typography.iOSFootnote)
                    .foregroundStyle(Tokens.Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            Text("An open-source app for organizing everyday life. This first version is a habit tracker. Everything stays on this iPhone: no account, no sync, no ads.")
                .typography(Tokens.Typography.iOSSubheadline)
                .foregroundStyle(Tokens.Theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            GroupedSection {
                Button {
                    openURL(Self.sourceCodeURL)
                } label: {
                    ListRow("Source code", icon: .github) { RowChevron() }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isLink)
                Button {
                    openURL(Self.licenseURL)
                } label: {
                    ListRow("License", icon: .doc, value: "MPL-2.0")
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isLink)
            }
            Text("Free software: you can read, change and share its code.")
                .typography(Tokens.Typography.iOSFootnote)
                .foregroundStyle(Tokens.Theme.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }
}

/// The app's tile in the About dialog: the letter L on the brand colour. It is drawn here, not
/// taken from the app icon, and it is decoration, so VoiceOver skips it.
private struct AppTile: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Tokens.Dimension.radius24, style: .continuous)
        Text(verbatim: "L")
            .typography(Tokens.Typography.displayHero)
            .foregroundStyle(Tokens.Theme.textOnAccent)
            // The tile keeps its size, so the letter stops growing where it would leave it.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: 88, height: 88)
            .background(Tokens.Theme.bgBrand, in: shape)
            .overlay { shape.strokeBorder(Tokens.Theme.accentStroke, lineWidth: 1) }
            .clipShape(shape)
            .accessibilityHidden(true)
    }
}

#Preview("How to use") {
    Color.clear.sheet(isPresented: .constant(true)) { HowToUseDialog() }
}

#Preview("About") {
    Color.clear.sheet(isPresented: .constant(true)) {
        AboutDialog(version: AppVersion(info: ["CFBundleShortVersionString": "1.0", "CFBundleVersion": "1"]))
    }
}
