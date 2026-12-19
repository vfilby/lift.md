import XCTest
@testable import LiftMark

/// GH #524 — stepper helpers on the set row. The "Add Drop" pre-fill steps
/// the previous entry's weight down one coarse, unit-aware step.
final class SetRowStepperTests: XCTestCase {
    func testDropWeightDecrementIsUnitAware() {
        XCTAssertEqual(SetRowView.dropWeightDecrement(for: .lbs), 5)
        XCTAssertEqual(SetRowView.dropWeightDecrement(for: .kg), 2.5)
    }
}

/// Keyboard accessory presets (GH #524).
final class KeyboardAccessoryPresetsTests: XCTestCase {
    func testWeightDeltasByUnit() {
        XCTAssertEqual(KeyboardAccessoryPresets.weightDeltas(for: .lbs), [-10, -5, 5, 10])
        XCTAssertEqual(KeyboardAccessoryPresets.weightDeltas(for: .kg), [-5, -2.5, 2.5, 5])
    }

    func testRepsAndTimeDeltas() {
        XCTAssertEqual(KeyboardAccessoryPresets.repsDeltas, [-1, 1])
        XCTAssertEqual(KeyboardAccessoryPresets.timeDeltas, [-30, -15, 15, 30])
    }

    func testLabels() {
        XCTAssertEqual(KeyboardAccessoryPresets.label(forWeight: 5), "+5")
        XCTAssertEqual(KeyboardAccessoryPresets.label(forWeight: -2.5), "\u{2212}2.5")
        XCTAssertEqual(KeyboardAccessoryPresets.label(forReps: -1), "\u{2212}1")
        XCTAssertEqual(KeyboardAccessoryPresets.label(forTime: 15), "+0:15")
        XCTAssertEqual(KeyboardAccessoryPresets.label(forTime: -30), "\u{2212}0:30")
    }
}
