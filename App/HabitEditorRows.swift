// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI
import UIKit

/// A row of the habit editor with a title and a stepper at its end. At the accessibility text
/// sizes, where the two do not fit side by side, the stepper moves under the title.
///
/// The stepper keeps its drawn size at every text size; the title grows and wraps.
struct StepperRow<Stepper: View>: View {
    private let title: LocalizedStringKey
    private let stepper: Stepper

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: LocalizedStringKey, @ViewBuilder stepper: () -> Stepper) {
        self.title = title
        self.stepper = stepper()
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
                    titleText
                    cappedStepper
                }
            } else {
                HStack(spacing: Tokens.Dimension.space12) {
                    titleText
                    cappedStepper
                }
            }
        }
        .padding(.vertical, Tokens.Dimension.space12)
        .padding(.horizontal, Tokens.Dimension.space16)
        .frame(minHeight: 52)
    }

    private var titleText: some View {
        Text(title)
            .typography(Tokens.Typography.iOSBody)
            .foregroundStyle(Tokens.Theme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
    }

    private var cappedStepper: some View {
        stepper.dynamicTypeSize(...DynamicTypeSize.large)
    }
}

/// A stepper that shows its value as a text, such as "6 of 7", between its minus and plus
/// buttons. It looks and behaves as the design system's value stepper: at a bound that side
/// loses its disc and is disabled, and VoiceOver reads the value as one adjustable element.
struct TextStepper: View {
    @Binding private var value: Int
    private let bounds: StepperBounds
    private let label: LocalizedStringKey
    private let text: (Int) -> String

    /// - Parameters:
    ///   - label: What the value is, as VoiceOver reads it.
    ///   - value: The value. A press never moves it out of `range`.
    ///   - range: The lowest and the highest value.
    ///   - text: The value as the stepper shows it and VoiceOver reads it.
    init(_ label: LocalizedStringKey, value: Binding<Int>, in range: ClosedRange<Int>,
         text: @escaping (Int) -> String) {
        _value = value
        bounds = StepperBounds(range)
        self.label = label
        self.text = text
    }

    var body: some View {
        HStack(spacing: Tokens.Dimension.space4) {
            button(.minus, label: "Decrease", isEnabled: bounds.canDecrement(value)) {
                value = bounds.decremented(value)
            }
            Text(text(value))
                .typography(Tokens.Typography.iOSHeadline)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(Tokens.Theme.textPrimary)
                .frame(minWidth: 56)
                .accessibilityLabel(label)
                .accessibilityValue(text(value))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: value = bounds.incremented(value)
                    case .decrement: value = bounds.decremented(value)
                    @unknown default: break
                    }
                }
            button(.plus, label: "Increase", isEnabled: bounds.canIncrement(value)) {
                value = bounds.incremented(value)
            }
        }
        .padding(Tokens.Dimension.space4)
        .background(Tokens.Theme.controlFill, in: Capsule())
        .accessibilityElement(children: .contain)
    }

    private func button(_ glyph: Glyph, label: LocalizedStringKey, isEnabled: Bool,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            glyph.image
                .resizable()
                .scaledToFit()
                .frame(width: 14, height: 14)
                .foregroundStyle(isEnabled ? Tokens.Theme.iconPrimary : Tokens.Theme.disabledText)
                .frame(width: 32, height: 32)
                .background(isEnabled ? Tokens.Theme.controlSelected : .clear, in: Circle())
                // A 44-point touch area around the 32-point disc, as the value stepper has. The
                // disc keeps its drawn size in the layout, so the stepper is as high as the
                // value stepper.
                .padding((TouchTarget.minimum - 32) / 2)
                .contentShape(Rectangle())
                .padding(-(TouchTarget.minimum - 32) / 2)
        }
        .buttonStyle(ActionButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}

/// A row with a title and a value at its end, followed by a chevron that points right, or down
/// while what the row opens is open under it. At the accessibility text sizes the value moves
/// under the title.
struct ValueRow: View {
    private let title: LocalizedStringKey
    private let value: String
    private let isOpen: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: LocalizedStringKey, value: String, isOpen: Bool = false) {
        self.title = title
        self.value = value
        self.isOpen = isOpen
    }

    var body: some View {
        HStack(spacing: Tokens.Dimension.space12) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Tokens.Dimension.space4) {
                    titleText
                    valueText
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                titleText
                valueText
            }
            (isOpen ? Glyph.chevronDown : Glyph.chevronRight).image
                .resizable()
                .scaledToFit()
                .frame(width: 14, height: 14)
                .foregroundStyle(Tokens.Theme.iconSecondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Tokens.Dimension.space12)
        .padding(.horizontal, Tokens.Dimension.space16)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private var titleText: some View {
        Text(title)
            .typography(Tokens.Typography.iOSBody)
            .foregroundStyle(Tokens.Theme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var valueText: some View {
        Text(value)
            .typography(Tokens.Typography.iOSBody)
            .foregroundStyle(isOpen ? Tokens.Theme.textAccent : Tokens.Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A row that runs an action, with a glyph and a title in one colour, such as "Archive habit".
struct ActionRow: View {
    private let title: LocalizedStringKey
    private let glyph: Glyph
    private let textColor: Color
    private let iconColor: Color

    init(_ title: LocalizedStringKey, glyph: Glyph, textColor: Color, iconColor: Color) {
        self.title = title
        self.glyph = glyph
        self.textColor = textColor
        self.iconColor = iconColor
    }

    var body: some View {
        HStack(spacing: Tokens.Dimension.space12) {
            glyph.image
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(iconColor)
                .accessibilityHidden(true)
            Text(title)
                .typography(Tokens.Typography.iOSBody)
                .foregroundStyle(textColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Tokens.Dimension.space12)
        .padding(.horizontal, Tokens.Dimension.space16)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// A note under a section of the habit editor.
struct EditorNote: View {
    private let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .typography(Tokens.Typography.iOSFootnote)
            .foregroundStyle(Tokens.Theme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The emoji keyboard

/// A text field that nobody sees, which opens the system emoji keyboard while it is active and
/// passes each text typed into it to `onInput`. The field itself stays empty.
///
/// The system has no setting for the keyboard a field opens with. A text field may report the
/// input mode it wants instead, and this one reports the emoji keyboard when the user has it
/// among their keyboards. Without it, the field opens the current keyboard, where emoji can
/// still be typed.
struct EmojiInput: UIViewRepresentable {
    @Binding var isActive: Bool
    let onInput: (String) -> Void

    func makeUIView(context: Context) -> EmojiTextField {
        let field = EmojiTextField()
        field.delegate = context.coordinator
        field.tintColor = .clear
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.isAccessibilityElement = false
        return field
    }

    func updateUIView(_ field: EmojiTextField, context: Context) {
        context.coordinator.parent = self
        let wantsFocus = isActive
        guard wantsFocus != field.isFirstResponder else { return }
        // A change of first responder while SwiftUI updates its views would change state in the
        // middle of the update, so it waits for the next turn of the main actor.
        Task { @MainActor in
            if wantsFocus {
                field.becomeFirstResponder()
            } else {
                field.resignFirstResponder()
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: EmojiInput

        init(parent: EmojiInput) {
            self.parent = parent
        }

        func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            if !string.isEmpty {
                parent.onInput(string)
            }
            return false
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            if parent.isActive {
                parent.isActive = false
            }
        }
    }
}

/// The text field of `EmojiInput`: it asks for the emoji keyboard.
final class EmojiTextField: UITextField {
    override var textInputContextIdentifier: String? { "" }

    override var textInputMode: UITextInputMode? {
        UITextInputMode.activeInputModes.first { $0.primaryLanguage == "emoji" } ?? super.textInputMode
    }
}

// MARK: - A swipe down over unsaved changes

/// Calls `onAttempt` when the user swipes down a sheet that cannot be swiped away, as
/// `interactiveDismissDisabled(_:)` makes it, so the sheet can ask whether to discard its
/// changes. Put it in the background of the sheet's content.
///
/// SwiftUI handles the sheet's dismissal through the delegate of the sheet's presentation
/// controller. This view puts itself in front of that delegate, takes the one call that
/// reports the attempt, and passes every call on to SwiftUI's delegate unchanged.
struct DismissAttemptObserver: UIViewControllerRepresentable {
    let onAttempt: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        Controller(onAttempt: onAttempt)
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.proxy.onAttempt = onAttempt
        controller.attach()
    }

    final class Controller: UIViewController {
        let proxy: DismissAttemptProxy

        init(onAttempt: @escaping () -> Void) {
            proxy = DismissAttemptProxy(onAttempt: onAttempt)
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not used")
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            attach()
        }

        /// Puts the proxy in front of the delegate of the sheet's presentation controller,
        /// once SwiftUI has set its own.
        ///
        /// The sheet is the controller at the root of this one's parents. Only its presentation
        /// controller is taken: a dialog presented over the sheet has a presentation controller
        /// of its own, which stays SwiftUI's.
        func attach() {
            var root: UIViewController = self
            while let parent = root.parent {
                root = parent
            }
            guard let presentation = root.presentationController,
                  presentation.presentedViewController === root,
                  presentation.delegate !== proxy else { return }
            proxy.original = presentation.delegate
            presentation.delegate = proxy
        }
    }
}

/// Passes every call of a presentation controller's delegate on to the delegate SwiftUI set,
/// and reports a dismissal the user attempted that the sheet refused.
final class DismissAttemptProxy: NSObject, UIAdaptivePresentationControllerDelegate {
    /// SwiftUI's delegate. The Objective-C runtime reads it from any thread when it forwards
    /// a call, but it is only set on the main actor.
    nonisolated(unsafe) weak var original: (any UIAdaptivePresentationControllerDelegate)?
    var onAttempt: () -> Void

    init(onAttempt: @escaping () -> Void) {
        self.onAttempt = onAttempt
    }

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        onAttempt()
        original?.presentationControllerDidAttemptToDismiss?(presentationController)
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        original
    }
}
