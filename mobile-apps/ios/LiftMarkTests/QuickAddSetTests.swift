import XCTest
@testable import LiftMark

/// GH #524 — one-tap "Add Set" on the active workout clones the exercise's
/// last set. See spec/screens/active-workout.md → "Quick Add Set".
final class QuickAddSetTests: XCTestCase {

    private func set(
        weight: Double? = nil, unit: WeightUnit = .lbs, reps: Int? = nil, time: Int? = nil, rest: Int? = nil,
        actualWeight: Double? = nil, actualUnit: WeightUnit? = nil, actualReps: Int? = nil, actualTime: Int? = nil,
        status: SetStatus = .pending
    ) -> SessionSet {
        SessionSet(
            sessionExerciseId: "ex", orderIndex: 0,
            targetWeight: weight, targetWeightUnit: weight == nil ? nil : unit,
            targetReps: reps, targetTime: time, restSeconds: rest,
            actualWeight: actualWeight, actualWeightUnit: actualUnit,
            actualReps: actualReps, actualTime: actualTime,
            status: status
        )
    }

    func testClonesTargetsOfLastSet() {
        let sets = [
            set(weight: 135, reps: 5, rest: 90),
            set(weight: 185, reps: 3, rest: 120)
        ]
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: sets)
        XCTAssertEqual(
            template,
            .init(weight: 185, weightUnit: .lbs, reps: 3, time: nil, rest: 120, previousSetRest: nil))
    }

    func testRestCarriesForwardWhenLastSetHasNone() {
        // Plan convention: rest on every set but the last.
        let sets = [
            set(weight: 185, reps: 5, rest: 90),
            set(weight: 185, reps: 5, rest: 90),
            set(weight: 205, reps: 3, rest: nil)
        ]
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: sets)
        XCTAssertEqual(template?.rest, 90, "new set rests like the earlier sets did")
        XCTAssertEqual(template?.previousSetRest, 90, "formerly-last set gets the rest before the new set")
    }

    func testNoRestAnywhereStaysNoRest() {
        let sets = [set(weight: 185, reps: 5), set(weight: 185, reps: 5)]
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: sets)
        XCTAssertNil(template?.rest)
        XCTAssertNil(template?.previousSetRest)
    }

    func testSingleSetWithoutRestHasNothingToCarry() {
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: [set(weight: 185, reps: 5)])
        XCTAssertNil(template?.rest)
        XCTAssertNil(template?.previousSetRest)
    }

    func testCompletedLastSetUsesLoggedWeightAndUnit() {
        let sets = [
            set(weight: 185, reps: 5, rest: 90, actualWeight: 190, actualUnit: .lbs, actualReps: 4, status: .completed)
        ]
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: sets)
        // Weight follows what was lifted; reps stay on the plan.
        XCTAssertEqual(template?.weight, 190)
        XCTAssertEqual(template?.weightUnit, .lbs)
        XCTAssertEqual(template?.reps, 5)
        XCTAssertEqual(template?.rest, 90)
    }

    func testSkippedLastSetUsesTargets() {
        let sets = [set(weight: 185, reps: 5, actualWeight: 150, actualUnit: .lbs, status: .skipped)]
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: sets)
        XCTAssertEqual(template?.weight, 185)
    }

    func testTimedSetClonesTargetTimeNotElapsed() {
        let sets = [set(time: 60, rest: 30, actualTime: 58, status: .completed)]
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: sets)
        XCTAssertEqual(
            template,
            .init(weight: nil, weightUnit: nil, reps: nil, time: 60, rest: 30, previousSetRest: nil))
    }

    func testKilogramUnitIsPreserved() {
        let sets = [set(weight: 60, unit: .kg, reps: 8)]
        XCTAssertEqual(ActiveWorkoutViewModel.addSetTemplate(cloning: sets)?.weightUnit, .kg)
    }

    func testBodyweightSetHasNoWeight() {
        let template = ActiveWorkoutViewModel.addSetTemplate(cloning: [set(reps: 12)])
        XCTAssertNil(template?.weight)
        XCTAssertNil(template?.weightUnit)
        XCTAssertEqual(template?.reps, 12)
    }

    func testEmptyExerciseHasNoTemplate() {
        XCTAssertNil(ActiveWorkoutViewModel.addSetTemplate(cloning: []))
    }
}

/// Repository side of carrying rest forward: a rest-only update must leave
/// the set's measurements and status alone.
final class QuickAddSetRepositoryTests: XCTestCase {
    private var repo: SessionRepository!
    private var planRepo: WorkoutPlanRepository!

    override func setUp() {
        super.setUp()
        DatabaseManager.shared.deleteDatabase()
        repo = SessionRepository()
        planRepo = WorkoutPlanRepository()
    }

    override func tearDown() {
        DatabaseManager.shared.deleteDatabase()
        super.tearDown()
    }

    func testUpdateSessionSetRestOnlyTouchesRest() throws {
        let plannedSet = PlannedSet(
            plannedExerciseId: "ex-1", orderIndex: 0,
            targetWeight: 60, targetWeightUnit: .kg, targetReps: 8, restSeconds: nil)
        let exercise = PlannedExercise(
            workoutPlanId: "plan-1", exerciseName: "Squat", orderIndex: 0, sets: [plannedSet])
        let plan = WorkoutPlan(name: "Legs", exercises: [exercise])
        try planRepo.create(plan)
        let (session, _) = try repo.createFromPlan(plan)
        let setId = try XCTUnwrap(repo.getById(session.id)).exercises[0].sets[0].id

        try repo.updateSessionSetRest(setId, restSeconds: 90)

        let set = try XCTUnwrap(repo.getById(session.id)).exercises[0].sets[0]
        XCTAssertEqual(set.restSeconds, 90)
        XCTAssertEqual(set.status, .pending)
        XCTAssertEqual(set.entries.first?.target?.weight?.value, 60)
        XCTAssertEqual(set.entries.first?.target?.weight?.unit, .kg, "unit must survive, unlike the target rewrite")
        XCTAssertEqual(set.entries.first?.target?.reps, 8)
    }
}
