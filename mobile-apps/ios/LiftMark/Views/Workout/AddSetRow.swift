import SwiftUI

/// "Add set" row at the bottom of an expanded exercise card (GH #524),
/// styled as a ghost set row — a plus where the set number goes, "Add set"
/// where the values go, same padding as `SetRowView` — so it reads as the
/// next line of the list rather than a button. One tap appends a set cloned
/// from the exercise's last set (`ActiveWorkoutViewModel.addSetTemplate`).
struct AddSetRow: View {
    /// Shown as "Add set" alone, or "Add set · {exercise}" on superset cards
    /// where the row must say which member it extends.
    var exerciseName: String?
    let exerciseIndex: Int
    let action: () -> Void

    private var title: String {
        if let exerciseName, !exerciseName.isEmpty {
            return "Add set · \(exerciseName)"
        }
        return "Add set"
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: LiftMarkTheme.spacingSM) {
                // Occupies the set-number column (28pt, like `setIndicator`).
                Image(systemName: "plus")
                    .font(.lmCaption.bold())
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.lmSubheadline)
                Spacer()
            }
            .foregroundStyle(LiftMarkTheme.primary)
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Same insets as SetRowView so the plus lines up with the set numbers.
        .padding(.vertical, LiftMarkTheme.spacingXS)
        .padding(.horizontal, LiftMarkTheme.spacingSM)
        .accessibilityIdentifier("add-set-button-\(exerciseIndex)")
        .accessibilityLabel(title)
        .accessibilityHint("Adds a set with the same weight, reps and rest as the last set")
    }
}
