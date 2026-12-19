import SwiftUI

/// The editable "current set" row content for `SetRowView`, split out so the
/// main view stays within SwiftLint's file/type-length limits.
extension SetRowView {
    // MARK: - Current Set (Editable)

    @ViewBuilder
    var currentSetContent: some View {
        VStack(spacing: LiftMarkTheme.spacingSM) {
            // Plate math info — barbell exercises only (above weight × reps)
            if let plateMathText = plateMathText {
                HStack(spacing: 6) {
                    Image(systemName: "scalemass")
                        .font(.lmCaption)
                        .accessibilityHidden(true)
                    Text(plateMathText)
                        .font(.lmCallout)
                }
                .foregroundStyle(Color.blue)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.blue.opacity(0.08))
                .overlay(
                    Rectangle()
                        .frame(width: 3)
                        .foregroundStyle(Color.blue.opacity(0.4)),
                    alignment: .leading
                )
                .clipShape(RoundedRectangle(cornerRadius: LiftMarkTheme.cornerRadiusXS))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Plate loading: \(plateMathText)")
            }

            // Top row: indicator + inputs + skip
            HStack(alignment: .textFieldCenter, spacing: LiftMarkTheme.spacingSM) {
                setIndicator
                    .alignmentGuide(.textFieldCenter) { dims in dims[VerticalAlignment.center] }

                // Side label for per-side sets (Left/Right)
                if let side = set.side {
                    Text(side.capitalized)
                        .font(.lmCaption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(LiftMarkTheme.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(LiftMarkTheme.primary.opacity(0.1))
                        .clipShape(Capsule())
                        .alignmentGuide(.textFieldCenter) { dims in dims[VerticalAlignment.center] }
                }

                // Weight input — shown for weighted exercises, or when the user
                // taps "add weight" on a reps-only/bodyweight set (GH #194).
                if showsWeightField {
                    StepperTextField(
                        title: "Weight\(weightUnitLabel)",
                        text: $weightText,
                        keyboardType: .decimalPad,
                        fieldWidth: 72,
                        inputFont: .lmTitle3,
                        buttonFont: .lmBody,
                        decrementLabel: "Decrease weight by \(formatWeight(weightStepIncrement))",
                        incrementLabel: "Increase weight by \(formatWeight(weightStepIncrement))",
                        onDecrement: { adjustWeight(by: -weightStepIncrement) },
                        onIncrement: { adjustWeight(by: weightStepIncrement) },
                        onTextChange: { onWeightChanged?($0) },
                        fieldIdentifier: "set-weight-field",
                        accessory: weightKeyboardAccessory { adjustWeight(by: $0) }
                    )

                    // Show × separator only when reps follow (not for weighted-timed sets)
                    if set.entries.first?.target?.time == nil {
                        Text("×")
                            .font(.lmCallout)
                            .foregroundStyle(LiftMarkTheme.secondaryLabel)
                            .alignmentGuide(.textFieldCenter) { dims in dims[VerticalAlignment.center] }
                    }
                } else {
                    // Reps-only / bodyweight set: offer to add a weight inline.
                    addWeightButton
                        .alignmentGuide(.textFieldCenter) { dims in dims[VerticalAlignment.center] }
                }

                // Time input — for all timed exercises (including weighted-timed)
                if set.entries.first?.target?.time != nil {
                    StepperTextField(
                        title: "Time (m:ss)",
                        text: $timeText,
                        keyboardType: .numbersAndPunctuation,
                        fieldWidth: 88,
                        inputFont: .lmTitle3,
                        buttonFont: .lmCallout,
                        decrementLabel: "Decrease time by \(timeStepSeconds) seconds",
                        incrementLabel: "Increase time by \(timeStepSeconds) seconds",
                        onDecrement: { adjustTime(by: -timeStepSeconds) },
                        onIncrement: { adjustTime(by: timeStepSeconds) },
                        fieldIdentifier: "set-time-field",
                        accessory: timeKeyboardAccessory { adjustTime(by: $0) }
                    )
                }

                // Reps input — only for non-timed exercises
                if set.entries.first?.target?.time == nil {
                    StepperTextField(
                        title: "Reps",
                        text: $repsText,
                        keyboardType: .numberPad,
                        fieldWidth: 50,
                        inputFont: .lmTitle3,
                        buttonFont: .lmCallout,
                        decrementLabel: "Decrease reps by 1",
                        incrementLabel: "Increase reps by 1",
                        onDecrement: { adjustReps(by: -1) },
                        onIncrement: { adjustReps(by: 1) },
                        fieldIdentifier: "set-reps-field",
                        accessory: repsKeyboardAccessory { adjustReps(by: $0) }
                    )
                }

                Spacer()

                // Skip button
                Button {
                    onSkip()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.lmBody)
                        .foregroundStyle(LiftMarkTheme.warning)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("set-skip-button")
                .accessibilityLabel("Skip set \(setNumber)")
                .accessibilityHint("Marks this set as skipped")
                .alignmentGuide(.textFieldCenter) { dims in dims[VerticalAlignment.center] }
            }

            // Drop set entries (additional drops, groupIndex > 0)
            if set.isDropset && !dropEntries.isEmpty {
                ForEach(Array(dropEntries.enumerated()), id: \.offset) { index, _ in
                    dropEntryRow(index: index)
                }
            }

            // "+ Drop" button for drop sets
            if set.isDropset {
                Button {
                    // Pre-fill weight one coarse step below the previous entry (5 lbs / 2.5 kg)
                    let prevWeightStr = dropEntries.last?.weight ?? weightText
                    let prevWeight = Double(prevWeightStr) ?? 0
                    let newWeight = formatWeight(max(0, prevWeight - dropWeightDecrement))

                    // Pre-fill reps with remaining count (target - sum of entered reps)
                    let targetReps = set.entries.first?.target?.reps ?? 0
                    let primaryReps = Int(repsText) ?? 0
                    let dropRepsSum = dropEntries.compactMap { Int($0.reps) }.reduce(0, +)
                    let remaining = max(0, targetReps - primaryReps - dropRepsSum)
                    let newReps = remaining > 0 ? "\(remaining)" : ""

                    dropEntries.append((weight: newWeight, reps: newReps))
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.lmSubheadline.bold())
                        Text("Add Drop")
                            .font(.lmSubheadline.bold())
                    }
                    .foregroundStyle(LiftMarkTheme.destructive)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(LiftMarkTheme.destructive.opacity(0.1))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(LiftMarkTheme.destructive.opacity(0.3), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("add-drop-button")
                .accessibilityLabel("Add drop")
                .accessibilityHint("Adds another weight reduction entry to this drop set")
            }

            // Middle row: target hint (shown when values differ from target)
            // and the set note (GH #524) share one reserved line, so a note
            // never costs the row extra height.
            currentSetHintLine

            // Bottom row: [note button][Complete Set]. The complete button is
            // hidden for timed sets (completed via ExerciseTimerView Done), so
            // there the note button sits alone, leading.
            HStack(spacing: LiftMarkTheme.spacingSM) {
                setNoteButton
                if set.entries.first?.target?.time == nil {
                    completeSetButton
                } else {
                    Spacer()
                }
            }
        }
    }

    private var completeSetButton: some View {
        Button {
            if set.isDropset && !dropEntries.isEmpty, let callback = onCompleteDropSet {
                // Build all entries: primary + drops
                let weightUnit = set.entries.first?.target?.weight?.unit
                var allEntries: [(weight: Double?, weightUnit: WeightUnit?, reps: Int?)] = [
                    (weight: Double(weightText), weightUnit: weightUnit, reps: Int(repsText))
                ]
                for drop in dropEntries {
                    allEntries.append(
                        (weight: Double(drop.weight), weightUnit: weightUnit, reps: Int(drop.reps)))
                }
                callback(allEntries)
            } else {
                onComplete(Double(weightText), Int(repsText), DurationFormat.parse(timeText))
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                    .font(.lmFootnote.bold())
                Text("Complete Set")
                    .font(.lmFootnote.bold())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Capsule())
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(LiftMarkTheme.success)
        .accessibilityIdentifier("set-complete-button")
        .accessibilityLabel("Complete set \(setNumber)")
        .accessibilityHint("Records this set with the entered weight and reps")
    }

}
