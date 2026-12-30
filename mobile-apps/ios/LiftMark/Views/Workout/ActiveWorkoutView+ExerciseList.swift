import SwiftUI

/// The scrolling exercise list for `ActiveWorkoutView`, split out so the main
/// view stays within SwiftLint's file/type-length limits.
extension ActiveWorkoutView {
    // MARK: - Exercise List

    /// The collapse state passed to the collapse-decision helpers.
    private var collapseContext: ActiveWorkoutViewModel.CollapseContext {
        .init(
            expandedExercises: expandedExercises,
            collapsedExercises: collapsedExercises,
            lastInteractedExerciseId: lastInteractedExerciseId,
            allExercises: session?.exercises)
    }

    var exerciseListView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: LiftMarkTheme.spacingMD) {
                    if let exercises = session?.exercises {
                        let displayItems = ActiveWorkoutViewModel.buildDisplayItems(from: exercises)
                        ForEach(displayItems) { item in
                            switch item {
                            case .single(let exercise, let exerciseIndex, let displayNumber):
                                singleExerciseCard(
                                    exercise: exercise, exerciseIndex: exerciseIndex,
                                    displayNumber: displayNumber)

                            case .section(let name):
                                sectionHeader(name: name)

                            case .superset(let parentExercise, let children):
                                supersetCard(parentExercise: parentExercise, children: children)
                            }
                        }
                    }
                }
                .padding()
            }
            .onChange(of: completedSets) { _, _ in
                autoScroll(proxy: proxy)
            }
        }
    }

    // MARK: - Single Exercise Card

    @ViewBuilder
    private func singleExerciseCard(
        exercise: SessionExercise, exerciseIndex: Int, displayNumber: Int
    ) -> some View {
        let collapsed = ActiveWorkoutViewModel.isExerciseCollapsed(exercise, context: collapseContext)
        // The rest timer renders only on the card that
        // owns the triggering set. When sets are
        // completed out of order, multiple cards have
        // pending sets — without this scoping every
        // card would echo the same timer (#123).
        let ownsRestTimer = ActiveWorkoutViewModel.ownsRestTimer(
            exercises: [exercise], restTimer: activeRestTimer)
        ActiveExerciseCard(
            exercise: exercise,
            exerciseIndex: exerciseIndex,
            displayNumber: displayNumber,
            settings: settingsStore.settings,
            isCollapsed: collapsed,
            activeRestTimer: ownsRestTimer ? activeRestTimer : nil,
            onToggleCollapse: {
                toggleCollapse(exerciseId: exercise.id, currentlyCollapsed: collapsed)
            },
            onCompleteSet: { setIndex, weight, reps, elapsedTime in
                completeSet(
                    exerciseIndex: exerciseIndex, setIndex: setIndex,
                    userWeight: weight, userReps: reps, elapsedTime: elapsedTime)
            },
            onCompleteDropSet: { setIndex, entries in
                completeDropSet(
                    exerciseIndex: exerciseIndex, setIndex: setIndex, entries: entries)
            },
            onSkipSet: { setIndex in
                skipSet(exerciseIndex: exerciseIndex, setIndex: setIndex)
            },
            onEditExercise: {
                editingExercise = exercise
            },
            onSaveSet: { setIndex, weight, reps, time in
                saveEditedSet(
                    exerciseIndex: exerciseIndex, setIndex: setIndex,
                    weight: weight, reps: reps, time: time)
            },
            onUnlogSet: { setIndex in
                unlogSet(exerciseIndex: exerciseIndex, setIndex: setIndex)
            },
            onDismissRest: dismissRestTimer,
            onStartTimedSet: timedSetTimerStarted(setId:),
            onAddSet: { addSet(exerciseIndex: exerciseIndex) },
            onSaveSetNote: { setIndex, notes in
                saveSetNote(exerciseIndex: exerciseIndex, setIndex: setIndex, notes: notes)
            },
            restTimerGeneration: restTimerGeneration
        )
        .id(exercise.id)
    }

    // MARK: - Superset Card

    @ViewBuilder
    private func supersetCard(
        parentExercise: SessionExercise,
        children: [(exercise: SessionExercise, exerciseIndex: Int, displayNumber: Int)]
    ) -> some View {
        let collapsed = ActiveWorkoutViewModel.isSupersetCollapsed(
            parentExercise, children: children, context: collapseContext)
        let ownsRestTimer = ActiveWorkoutViewModel.ownsRestTimer(
            exercises: children.map { $0.exercise },
            restTimer: activeRestTimer)
        SupersetCard(
            parentExercise: parentExercise,
            children: children,
            settings: settingsStore.settings,
            isCollapsed: collapsed,
            activeRestTimer: ownsRestTimer ? activeRestTimer : nil,
            onToggleCollapse: {
                toggleCollapse(exerciseId: parentExercise.id, currentlyCollapsed: collapsed)
            },
            onCompleteSet: { exerciseIndex, setIndex, weight, reps, elapsedTime in
                completeSet(
                    exerciseIndex: exerciseIndex, setIndex: setIndex,
                    userWeight: weight, userReps: reps, elapsedTime: elapsedTime)
            },
            onCompleteDropSet: { exerciseIndex, setIndex, entries in
                completeDropSet(
                    exerciseIndex: exerciseIndex, setIndex: setIndex, entries: entries)
            },
            onSkipSet: { exerciseIndex, setIndex in
                skipSet(exerciseIndex: exerciseIndex, setIndex: setIndex)
            },
            onSaveSet: { exerciseIndex, setIndex, weight, reps, time in
                saveEditedSet(
                    exerciseIndex: exerciseIndex, setIndex: setIndex,
                    weight: weight, reps: reps, time: time)
            },
            onUnlogSet: { exerciseIndex, setIndex in
                unlogSet(exerciseIndex: exerciseIndex, setIndex: setIndex)
            },
            onDismissRest: dismissRestTimer,
            onStartTimedSet: timedSetTimerStarted(setId:),
            onAddSet: { exerciseIndex in addSet(exerciseIndex: exerciseIndex) },
            onSaveSetNote: { exerciseIndex, setIndex, notes in
                saveSetNote(exerciseIndex: exerciseIndex, setIndex: setIndex, notes: notes)
            },
            restTimerGeneration: restTimerGeneration
        )
        .id(parentExercise.id)
    }

    // MARK: - Section Header

    @ViewBuilder
    private func sectionHeader(name: String) -> some View {
        HStack(spacing: LiftMarkTheme.spacingSM) {
            Rectangle()
                .fill(sectionColor(for: name))
                .frame(height: 1)
            Text(name.uppercased())
                .font(.lmSubheadline)
                .fontWeight(.semibold)
                .foregroundStyle(sectionColor(for: name))
                .tracking(1)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Rectangle()
                .fill(sectionColor(for: name))
                .frame(height: 1)
        }
        .padding(.vertical, LiftMarkTheme.spacingSM)
    }

    private func sectionColor(for name: String) -> Color {
        switch name.lowercased() {
        case "warmup", "warm-up", "warm up": return LiftMarkTheme.warmupAccent
        case "cooldown", "cool-down", "cool down": return LiftMarkTheme.cooldownAccent
        default: return LiftMarkTheme.primary
        }
    }

    // MARK: - Collapse Helpers

    private func toggleCollapse(exerciseId: String, currentlyCollapsed: Bool) {
        if currentlyCollapsed {
            expandedExercises.insert(exerciseId)
            collapsedExercises.remove(exerciseId)
        } else {
            collapsedExercises.insert(exerciseId)
            expandedExercises.remove(exerciseId)
        }
    }

    /// After a set is completed, scroll to the next card or — when the new
    /// current set is timed — center its exercise timer (#433), keeping a
    /// running rest timer on screen (#444). The decision
    /// lives in `ActiveWorkoutViewModel.autoScrollTarget` so it is unit-tested.
    /// Deferred one run-loop turn so a timer inserted by this same update is
    /// laid out before we scroll to it.
    private func autoScroll(proxy: ScrollViewProxy) {
        guard let exercises = session?.exercises,
              let target = ActiveWorkoutViewModel.autoScrollTarget(
                exercises: exercises, lastInteractedExerciseId: lastInteractedExerciseId,
                restTimer: activeRestTimer)
        else { return }
        let restTimerId = ActiveWorkoutViewModel.restTimerScrollId(generation: restTimerGeneration)
        DispatchQueue.main.async {
            withAnimation {
                switch target {
                case .card(let id):
                    proxy.scrollTo(id, anchor: .top)
                case .exerciseTimer(let setId):
                    proxy.scrollTo(ActiveWorkoutViewModel.exerciseTimerScrollId(setId: setId), anchor: .center)
                case .restTimer(let pinToTop):
                    // A nil anchor scrolls the minimal amount to reveal it.
                    proxy.scrollTo(restTimerId, anchor: pinToTop ? .top : nil)
                }
            }
        }
    }
}
