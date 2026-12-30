import SwiftUI

/// A numeric text field flanked by −/+ stepper buttons, with an optional
/// caption above it. Shared by the active-workout set row's current-set
/// inputs, drop-set entries, and the inline edit form for logged sets so
/// every quick-entry field looks and behaves the same (GH #524).
///
/// The controls row carries a `.textFieldCenter` alignment guide so a parent
/// `HStack(alignment: .textFieldCenter)` lines its other children up with the
/// field itself rather than with the caption.
struct StepperTextField: View {
    var title: String?
    @Binding var text: String
    var placeholder: String = "--"
    #if os(iOS)
    var keyboardType: UIKeyboardType = .decimalPad
    #endif
    var fieldWidth: CGFloat
    var inputFont: Font
    var buttonFont: Font
    /// Accessibility label for the minus button (e.g. "Decrease weight by 2.5").
    var decrementLabel: String
    /// Accessibility label for the plus button (e.g. "Increase weight by 2.5").
    var incrementLabel: String
    var onDecrement: () -> Void
    var onIncrement: () -> Void
    /// Called with the new text whenever the field changes, whether typed or stepped.
    var onTextChange: ((String) -> Void)?
    /// Accessibility identifier for the text field itself (E2E hook).
    var fieldIdentifier: String?
    /// Quick-adjust chips shown in a bar above the keyboard while this field
    /// is focused, followed by a Done button that dismisses the keyboard.
    var accessory: [KeyboardAdjustment] = []

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .center, spacing: 2) {
            if let title {
                Text(title)
                    .font(.lmCaption2)
                    .foregroundStyle(LiftMarkTheme.secondaryLabel)
            }
            controls
                .alignmentGuide(.textFieldCenter) { dims in dims[VerticalAlignment.center] }
        }
    }

    /// Chips + Done. Chips use the same step helpers as the −/+ buttons, so a
    /// jump never produces a value the steppers couldn't.
    private var keyboardAccessoryBar: some View {
        HStack(spacing: LiftMarkTheme.spacingSM) {
            ForEach(accessory) { chip in
                Button(action: chip.action) {
                    Text(chip.label)
                        .font(.lmSubheadline.monospacedDigit().weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(LiftMarkTheme.primary.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(LiftMarkTheme.primary)
                .accessibilityIdentifier("keyboard-adjust-\(chip.label)")
            }
            Spacer()
            Button("Done") { isFocused = false }
                .font(.lmBody.weight(.semibold))
                .accessibilityIdentifier("keyboard-done-button")
        }
    }

    private var controls: some View {
        HStack(spacing: 2) {
            Button(action: onDecrement) {
                Image(systemName: "minus.circle")
                    .font(buttonFont)
                    .foregroundStyle(LiftMarkTheme.secondaryLabel)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(decrementLabel)

            TextField(placeholder, text: $text)
                #if os(iOS)
                .keyboardType(keyboardType)
                #endif
                .font(inputFont.monospacedDigit())
                .multilineTextAlignment(.center)
                .textFieldStyle(.roundedBorder)
                .frame(width: fieldWidth)
                .onChange(of: text) { _, newValue in
                    onTextChange?(newValue)
                }
                .focused($isFocused)
                .accessibilityIdentifier(fieldIdentifier ?? "")
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        // Only the focused field contributes, so bars don't stack.
                        if isFocused {
                            keyboardAccessoryBar
                        }
                    }
                }

            Button(action: onIncrement) {
                Image(systemName: "plus.circle")
                    .font(buttonFont)
                    .foregroundStyle(LiftMarkTheme.secondaryLabel)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(incrementLabel)
        }
    }
}
