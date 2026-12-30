// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI

/// The three pages the user swipes between, under the top bar.
///
/// The pages sit side by side in a horizontal pager, in the order More to come, Day, Habits,
/// and the app opens on Day. The top bar stays in place over the pager: its dots follow the
/// page on the screen, a tap on a dot moves to its page, and its settings button opens the
/// settings sheet. When the page changes, VoiceOver announces its name and its position. A page
/// request, such as the one a tapped reminder makes, closes the settings sheet and opens its
/// page.
struct RootView: View {
    @State private var page: Page?
    @State private var isSettingsPresented: Bool
    @State private var safeArea = EdgeInsets()
    /// The dialog open over the settings sheet at launch, from a Debug launch argument. It is
    /// spent when the settings sheet closes, so the sheet opens alone after that.
    @State private var launchDialog: SettingsDialog?
    /// The tab the Habits page opens on.
    private let habitsTab: HabitsTab
    /// The habit editor open over Habits at launch, from a Debug launch argument.
    private let editorLaunch: HabitEditorLaunch.Request?

    @Environment(AppSettings.self) private var settings
    @Environment(PageRequest.self) private var pageRequest: PageRequest?
    @Environment(\.habitStore) private var habitStore

    /// - Parameters:
    ///   - startPage: The page the app opens on.
    ///   - sheet: A sheet from a Debug launch argument. `settings` opens the settings sheet
    ///     at launch; `howToUse` and `about` also open that dialog over it. The habit editor's
    ///     sheets come through `editorLaunch`.
    ///   - habitsTab: The tab the Habits page opens on.
    ///   - editorLaunch: The habit editor open over Habits at launch.
    init(startPage: Page = .start, sheet: LaunchOptions.Sheet? = nil, habitsTab: HabitsTab = .active,
         editorLaunch: HabitEditorLaunch.Request? = nil) {
        _page = State(initialValue: startPage)
        self.habitsTab = habitsTab
        self.editorLaunch = editorLaunch
        _isSettingsPresented = State(initialValue: sheet?.isSettings ?? false)
        _launchDialog = State(initialValue: sheet?.dialog)
    }

    /// The page on the screen.
    var currentPage: Page { page ?? .start }

    var body: some View {
        let insets = PageInsets(safeArea: safeArea)
        // The pages run from edge to edge of the screen and set their own insets, which take
        // the safe area into account. The safe area is read here, outside the part that
        // ignores it.
        ZStack {
            Tokens.Theme.bgCanvas
                .ignoresSafeArea()
            VStack(spacing: Tokens.Dimension.space16) {
                Toolbar(
                    selection: pageIndex,
                    count: Page.allCases.count,
                    pageDescription: { Text(Page(index: $0)?.accessibilityDescription ?? "") },
                    onSettings: { isSettingsPresented = true }
                )
                .padding(.horizontal, insets.sides)
                pager(insets: insets)
            }
            .padding(.top, insets.top)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
        }
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { safeArea = $0 }
        .onChange(of: page) { _, newPage in
            guard let newPage else { return }
            AccessibilityNotification.Announcement(newPage.accessibilityDescription).post()
        }
        .onChange(of: pageRequest?.page, initial: true) { _, requested in
            guard let requested else { return }
            isSettingsPresented = false
            page = requested
            pageRequest?.page = nil
        }
        .sheet(isPresented: $isSettingsPresented, onDismiss: { launchDialog = nil }) {
            SettingsSheet(settings: settings, sides: insets.sides, dialog: launchDialog)
        }
    }

    private func pager(insets: PageInsets) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Page.allCases) { page in
                    content(of: page, insets: insets)
                        .padding(.horizontal, insets.sides)
                        .padding(.bottom, insets.bottom)
                        .containerRelativeFrame([.horizontal, .vertical])
                        .id(page)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .scrollIndicators(.hidden)
        .scrollContentBackground(.hidden)
    }

    @ViewBuilder private func content(of page: Page, insets: PageInsets) -> some View {
        switch page {
        case .more:
            MoreToComePage()
        case .day:
            // This page shows the empty canvas.
            Color.clear
        case .habits:
            HabitsPage(store: habitStore, tab: habitsTab, sides: insets.sides, editorLaunch: editorLaunch)
        }
    }

    /// The current page as the index the top bar works with. Setting it moves the pager.
    private var pageIndex: Binding<Int> {
        Binding {
            currentPage.index
        } set: { index in
            page = Page(index: index) ?? currentPage
        }
    }
}

#Preview("Light") {
    RootView()
        .environment(AppSettings())
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    RootView()
        .environment(AppSettings())
        .preferredColorScheme(.dark)
}
