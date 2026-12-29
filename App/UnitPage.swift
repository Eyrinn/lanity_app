// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI

/// The page the habit editor pushes to choose the unit: the preset units, each with a check
/// when it is chosen, and Custom, which shows a field for the user's own unit.
///
/// A choice applies to the editor at once. A custom unit is cut at 12 characters, and a counter
/// beside the field shows how many are typed. While the field is empty, the habit has the unit
/// it had when the user chose Custom. Back returns to the editor.
struct UnitPage: View {
    /// The pages the habit editor pushes.
    enum Route: Hashable {
        case unit
    }

    @Binding private var form: HabitForm
    private let sides: CGFloat
    @FocusState private var isFieldFocused: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    /// - Parameters:
    ///   - form: The editor's values; the page changes the unit.
    ///   - sides: The space between the edges of the screen and the content.
    init(form: Binding<HabitForm>, sides: CGFloat) {
        _form = form
        self.sides = sides
    }

    var body: some View {
        VStack(spacing: Tokens.Dimension.space16) {
            NavigationBar("Unit", leading: .back { dismiss() })
                .dynamicTypeSize(...DynamicTypeSize.large)
                .padding(.horizontal, sides)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Tokens.Dimension.space20) {
                    presets
                    custom
                }
                .padding(.horizontal, sides)
                .padding(.bottom, Tokens.Dimension.space20)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.top, Tokens.Dimension.space16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .containerBackground(Tokens.Theme.bgCanvas, for: .navigation)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var presets: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            GroupedSection {
                ForEach(HabitSummary.presetUnits, id: \.self) { preset in
                    CheckRow(LocalizedStringKey(summary.unitName(preset)),
                             isSelected: !form.isCustomUnit && form.unit == preset) {
                        isFieldFocused = false
                        form.choosePreset(preset)
                    }
                }
            }
            EditorNote(Text("Preset units follow the amount: 1 time, 2 times."))
        }
    }

    private var custom: some View {
        VStack(alignment: .leading, spacing: Tokens.Dimension.space8) {
            GroupedSection {
                CheckRow("Custom", isSelected: form.isCustomUnit) {
                    form.chooseCustomUnit()
                    isFieldFocused = true
                }
                if form.isCustomUnit {
                    field
                        .padding(.top, Tokens.Dimension.space12)
                        .padding(.horizontal, Tokens.Dimension.space16)
                        .padding(.bottom, Tokens.Dimension.space16)
                }
            }
            EditorNote(form.isCustomUnit
                ? Text("Up to 12 characters. A custom unit is shown as you type it, for any amount.")
                : Text("Your own word for the amount, up to 12 characters."))
        }
    }

    /// The field for a custom unit, with a counter of the characters typed out of 12.
    private var field: some View {
        HStack(spacing: Tokens.Dimension.space8) {
            TextField("Unit name", text: customUnit,
                      prompt: Text("Unit name").foregroundStyle(Tokens.Theme.textTertiary))
                .typography(Tokens.Typography.iOSBody)
                .foregroundStyle(Tokens.Theme.textPrimary)
                .tint(Tokens.Theme.accentFill)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($isFieldFocused)
            Text(verbatim: "\(form.customUnit.count) / \(HabitForm.customUnitLimit)")
                .typography(Tokens.Typography.iOSBody)
                .monospacedDigit()
                .foregroundStyle(Tokens.Theme.textSecondary)
                .fixedSize()
                .accessibilityLabel(Text("\(form.customUnit.count) of \(HabitForm.customUnitLimit) characters"))
        }
        .padding(.vertical, Tokens.Dimension.space12)
        .padding(.horizontal, Tokens.Dimension.space16)
        .background(Tokens.Theme.controlFill, in: fieldShape)
        .overlay {
            if isFieldFocused {
                fieldShape.strokeBorder(Tokens.Theme.accentFill, lineWidth: 1.5)
            }
        }
    }

    private var fieldShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Tokens.Dimension.radius12, style: .continuous)
    }

    private var customUnit: Binding<String> {
        Binding { form.customUnit } set: { form.setCustomUnit($0) }
    }

    private var summary: HabitSummary {
        HabitSummary(locale: locale)
    }
}
