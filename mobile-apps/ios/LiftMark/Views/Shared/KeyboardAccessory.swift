import Foundation

/// One quick-adjust chip in the keyboard accessory bar above a numeric
/// field (GH #524): "+5", "−0:30", … Tapping it applies `action` without
/// leaving the keyboard.
struct KeyboardAdjustment: Identifiable {
    let label: String
    let action: () -> Void
    var id: String { label }
}

/// Preset deltas for the accessory bar. Pure values so they are unit-tested;
/// `SetRowView` turns them into `KeyboardAdjustment`s bound to its fields.
enum KeyboardAccessoryPresets {
    /// Weight chips: two plate-sized jumps either side of zero, by unit.
    static func weightDeltas(for unit: WeightUnit) -> [Double] {
        unit == .kg ? [-5, -2.5, 2.5, 5] : [-10, -5, 5, 10]
    }

    /// Rep chips: single-rep nudges, matching the steppers.
    static let repsDeltas: [Int] = [-1, 1]

    /// Time chips in seconds: quarter- and half-minute jumps.
    static let timeDeltas: [Int] = [-30, -15, 15, 30]

    /// Signed label with a true minus sign, e.g. "+5", "−2.5".
    static func label(forWeight delta: Double) -> String {
        sign(delta) + delta.magnitude.formattedWeight
    }

    static func label(forReps delta: Int) -> String {
        sign(Double(delta)) + "\(abs(delta))"
    }

    /// "+0:15" / "−0:30" — same m:ss notation as the time field itself.
    static func label(forTime delta: Int) -> String {
        sign(Double(delta)) + DurationFormat.mmss(abs(delta))
    }

    private static func sign(_ value: Double) -> String {
        value < 0 ? "\u{2212}" : "+"
    }
}
