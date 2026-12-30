import SwiftUI

/// Keyboard accessory chips for `SetRowView`'s numeric fields (GH #524).
/// Each builder binds the shared presets to a field's adjust function so the
/// current set, the inline edit form and drop entries all get the same bar.
extension SetRowView {
    func weightKeyboardAccessory(adjust: @escaping (Double) -> Void) -> [KeyboardAdjustment] {
        KeyboardAccessoryPresets.weightDeltas(for: effectiveWeightUnit).map { delta in
            KeyboardAdjustment(label: KeyboardAccessoryPresets.label(forWeight: delta)) { adjust(delta) }
        }
    }

    func repsKeyboardAccessory(adjust: @escaping (Int) -> Void) -> [KeyboardAdjustment] {
        KeyboardAccessoryPresets.repsDeltas.map { delta in
            KeyboardAdjustment(label: KeyboardAccessoryPresets.label(forReps: delta)) { adjust(delta) }
        }
    }

    func timeKeyboardAccessory(adjust: @escaping (Int) -> Void) -> [KeyboardAdjustment] {
        KeyboardAccessoryPresets.timeDeltas.map { delta in
            KeyboardAdjustment(label: KeyboardAccessoryPresets.label(forTime: delta)) { adjust(delta) }
        }
    }
}
