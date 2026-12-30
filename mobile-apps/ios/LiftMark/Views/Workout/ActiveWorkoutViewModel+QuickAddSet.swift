import Foundation

/// Quick "Add Set" during an active workout (GH #524): one tap appends a set
/// cloned from the exercise's last set, without opening the Edit Exercise
/// sheet. Pure logic so the cloning rule is unit-tested.
extension ActiveWorkoutViewModel {

    /// Target values for a set appended to an exercise.
    struct AddSetTemplate: Equatable {
        var weight: Double?
        var weightUnit: WeightUnit?
        var reps: Int?
        var time: Int?
        var rest: Int?
        /// Rest to write onto the formerly-last set so a rest sits between
        /// it and the new set. Plans usually leave the last set without
        /// `@rest`, so without this the two sets would run back to back.
        /// Nil when the last set already has a rest of its own.
        var previousSetRest: Int?
    }

    /// Build the template for a new set by cloning the last set of `sets`.
    ///
    /// Reps, time, rest and unit come from the last set's targets. Weight
    /// follows what was actually lifted when the last set was completed
    /// (else its target) — the same rule as weight propagation (GH #489), so
    /// an added set continues from the load the user is really working at.
    /// Time deliberately clones the target, not the elapsed time of a hold.
    /// Rest is the rest *between* the exercise's sets: the last set's own rest
    /// when it has one, else the rest of the set before it (the last set of a
    /// plan normally has none). That rest is also applied to the formerly-last
    /// set via `previousSetRest`, so the gap before the new set matches.
    /// Returns nil when the exercise has no sets to clone.
    static func addSetTemplate(cloning sets: [SessionSet]) -> AddSetTemplate? {
        guard let last = sets.last else { return nil }
        let target = last.entries.first?.target
        let actual = last.status == .completed ? last.entries.first?.actual : nil
        let weight = actual?.weight ?? target?.weight
        let interSetRest = last.restSeconds ?? sets.dropLast().last?.restSeconds
        return AddSetTemplate(
            weight: weight?.value,
            weightUnit: weight?.unit,
            reps: target?.reps,
            time: target?.time,
            rest: interSetRest,
            previousSetRest: last.restSeconds == nil ? interSetRest : nil
        )
    }
}
