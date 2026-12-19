import XCTest
@testable import LiftMark

/// GH #524 — per-set notes: seeded from the plan at session creation and
/// editable mid-workout. See spec/screens/active-workout.md → "Set Notes".
final class SessionSetNotesTests: XCTestCase {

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

    // MARK: - Fixtures

    private func makeSession(setNotes: [String?]) throws -> WorkoutSession {
        let sets = setNotes.enumerated().map { index, notes in
            PlannedSet(
                plannedExerciseId: "ex-1",
                orderIndex: index,
                targetWeight: 185,
                targetWeightUnit: .lbs,
                targetReps: 8,
                notes: notes
            )
        }
        let exercise = PlannedExercise(
            workoutPlanId: "plan-1",
            exerciseName: "Bench Press",
            orderIndex: 0,
            sets: sets
        )
        let plan = WorkoutPlan(name: "Push Day", exercises: [exercise])
        try planRepo.create(plan)
        let (session, _) = try repo.createFromPlan(plan)
        return session
    }

    private func sets(of sessionId: String) throws -> [SessionSet] {
        try XCTUnwrap(repo.getById(sessionId)).exercises[0].sets
    }

    // MARK: - Session creation

    func testCreateFromPlanCopiesPlannedSetNotes() throws {
        let session = try makeSession(setNotes: ["slow eccentric", nil, "   "])
        let sets = try sets(of: session.id)
        XCTAssertEqual(sets.count, 3)
        XCTAssertEqual(sets[0].notes, "slow eccentric")
        XCTAssertNil(sets[1].notes)
        XCTAssertNil(sets[2].notes, "whitespace-only plan notes normalize to nil")
    }

    func testSetAddedMidWorkoutHasNoNotes() throws {
        let session = try makeSession(setNotes: ["slow eccentric"])
        let exerciseId = try XCTUnwrap(repo.getById(session.id)).exercises[0].id
        try repo.insertSessionSet(
            exerciseId: exerciseId, orderIndex: 1,
            targetWeight: 185, targetWeightUnit: .lbs, targetReps: 8)
        let sets = try sets(of: session.id)
        XCTAssertEqual(sets.count, 2)
        XCTAssertNil(sets[1].notes)
    }

    // MARK: - Updating

    func testUpdateSessionSetNotesPersists() throws {
        let session = try makeSession(setNotes: [nil])
        let setId = try sets(of: session.id)[0].id
        let changes = try repo.updateSessionSetNotes(setId, notes: "  Felt heavy \n")
        XCTAssertEqual(try sets(of: session.id)[0].notes, "Felt heavy")
        XCTAssertEqual(changes.count, 1)
        guard case .save(let recordType, let recordID)? = changes.first else {
            return XCTFail("expected a save change, got \(changes)")
        }
        XCTAssertEqual(recordType, "SessionSet")
        XCTAssertEqual(recordID, setId)
    }

    func testUpdateSessionSetNotesWithEmptyClearsNote() throws {
        let session = try makeSession(setNotes: ["slow eccentric"])
        let setId = try sets(of: session.id)[0].id
        try repo.updateSessionSetNotes(setId, notes: "   ")
        XCTAssertNil(try sets(of: session.id)[0].notes)
        try repo.updateSessionSetNotes(setId, notes: "again")
        try repo.updateSessionSetNotes(setId, notes: nil)
        XCTAssertNil(try sets(of: session.id)[0].notes)
    }

    func testUpdateSessionSetNotesLeavesMeasurementsAndStatusAlone() throws {
        let session = try makeSession(setNotes: [nil])
        let setId = try sets(of: session.id)[0].id
        try repo.updateSessionSet(
            setId, actualWeight: 190, actualWeightUnit: .lbs, actualReps: 7, actualTime: nil,
            actualRpe: nil, status: .completed)
        try repo.updateSessionSetNotes(setId, notes: "grip slipped")
        let set = try sets(of: session.id)[0]
        XCTAssertEqual(set.status, .completed)
        XCTAssertEqual(set.entries.first?.actual?.weight?.value, 190)
        XCTAssertEqual(set.entries.first?.actual?.reps, 7)
        XCTAssertEqual(set.notes, "grip slipped")
    }

    // MARK: - Store

    @MainActor
    func testStoreUpdateSetNotesReloadsActiveSession() throws {
        let session = try makeSession(setNotes: [nil])
        let store = SessionStore()
        store.loadSessions()
        let setId = try XCTUnwrap(store.activeSession?.exercises[0].sets[0].id)
        XCTAssertEqual(store.activeSession?.id, session.id)
        store.updateSetNotes(setId: setId, notes: "Felt heavy")
        XCTAssertEqual(store.activeSession?.exercises[0].sets[0].notes, "Felt heavy")
        XCTAssertNil(store.lastError)
    }
}
