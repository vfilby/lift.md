# Active Workout Screen

## Purpose
Primary workout execution screen. Displays all exercises and sets for the active session, allows completing/skipping sets with weight/rep input, manages rest timers and exercise timers, and supports editing exercises and adding new ones mid-workout.

## Route
`/workout/active` — Navigated to after starting or resuming a workout.

## Layout
- **Header**: Custom header with Pause button (left), workout name (center), Notes button + Finish button (right). The Notes button is persistently reachable at all times during the session — the user should never lose a thought because they can't find the field. Add Exercise is intentionally NOT in the header; it lives in the bottom action bar so the top cluster stays readable on iPhone (GH #98).
- **Progress bar**: Below header. Two-tone fill — blue (`LiftMarkTheme.primary`) for the completed proportion, orange (`LiftMarkTheme.warning`) for the skipped proportion, and grey for the remainder. The label reads `"<completed + skipped> / <total> sets done"` so a session in which most pending sets were intentionally skipped does not visually read as "you missed something." When `skipped == 0` and `completed == total`, the completed segment uses `LiftMarkTheme.success` for the full-success affordance.
- **Body**: ScrollView of exercise sections, each containing SetRow components
- **Bottom action bar** (`active-workout-footer`): Pinned to the bottom safe-area inset. Houses the primary **Add Exercise** button (filled, `active-workout-add-exercise-button`) and a secondary **End Workout** button (bordered, `active-workout-footer-finish-button`). The bottom End-Workout button exists in addition to the top-bar Finish so the user does not have to reach the top-right corner on large iPhones (GH #99). Both buttons trigger the same finish confirmation flow. The bottom button is deliberately labelled "End Workout" rather than "Finish" so text-based UI test matchers (which target `Finish` / `Finish Anyway` / `Log Anyway` in the confirm alert) cannot accidentally match the bottom button when the alert is what should be hit.
- **Modals**: EditExerciseModal, AddExerciseModal (overlaid)

## UI Elements

| Element | testID | Type |
|---------|--------|------|
| Screen container | `active-workout-screen` | View |
| Header | `active-workout-header` | View |
| Pause button | `active-workout-pause-button` | TouchableOpacity |
| Notes button | `active-workout-notes-button` | Button |
| Finish button (top) | `active-workout-finish-button` | Button |
| Footer | `active-workout-footer` | View |
| Add exercise button (bottom) | `active-workout-add-exercise-button` | Button |
| Finish button (bottom) | `active-workout-footer-finish-button` | Button |
| Progress section | `active-workout-progress` | View |
| Scroll content | `active-workout-scroll` | ScrollView |
| Exercise card | `exercise-card-{index}` | View |
| Exercise notes (long-press to enlarge) | `exercise-notes-{index}` | Text |
| Enlarged notes view (full-screen cover) | `enlarged-view` | View |
| Enlarged notes view close button | `enlarged-view-close` | Button |
| Exercise timer start | `exercise-timer-start-button` | Button |
| Exercise timer done | `exercise-timer-done-button` | Button |
| YouTube link | `youtube-link-{exerciseName}` | Link |
| Add weight button (reps-only set) | `set-add-weight-button` | Button |
| Set row (inside an exercise/superset card) | `set-row-{exerciseIndex}-{setIndex}` | View |
| Add Set row (expanded exercise card; one per member on a superset card) | `add-set-button-{exerciseIndex}` | Button |
| Set note button (current set / inline edit form) | `set-note-button` | Button |
| Set note text (tap to edit) | `set-note-text` | Button |
| Set note editor | `set-notes-editor` / `set-notes-save-button` / `set-notes-cancel-button` | TextEditor / Button |
| Current-set input fields | `set-weight-field` / `set-reps-field` / `set-time-field` | TextField |
| Keyboard accessory chips / Done | `keyboard-adjust-{label}` / `keyboard-done-button` | Button |

## User Interactions

### Workout Notes (GH #91)
- **Tap Notes button in header** → opens `SessionNotesSheet` pre-filled with the current session's notes.
- Notes are plain free text — no tags, structured fields, or auto-summarization.
- Notes belong to the *completed session record* and never mutate the source plan.
- Saving persists immediately via `SessionStore.updateActiveSessionNotes`, so notes survive app backgrounding or termination mid-session.
- The notes button icon changes to indicate whether notes already exist (`note.text` when present, `square.and.pencil` when empty).
- Empty / whitespace-only input is normalized to `nil` at the repository layer.

### Enlarged Exercise Notes (GH #432)
Exercise notes (form cues, e.g. "Step into a deep lunge… 5 reps per side.") render in small grey caption text under the exercise name so the card stays compact. They must be readable at the gym without glasses, **without** making the regular layout bigger.

- **Trigger**: press and hold (system default long-press duration, 0.5s) on the notes text of an expanded exercise card. On a superset card, each member's notes block (member name + notes) is its own target. Only the notes text is the target — the collapse toggle, edit button, set rows and scrolling are unaffected, and a short tap on the notes does nothing.
- **Presentation**: medium impact haptic, then a full-screen cover on the standard `background` color showing the exercise name as a heading (`lmTitle`) and the notes as body text (`lmBody`), both in the primary label color. Content scrolls if it is taller than the screen. The card's own layout and text sizes do not change.
- **Size — respects Dynamic Type**: the cover renders at `EnlargedTypeSize.size(for:)` of the user's current Dynamic Type size: three steps larger, never below `.accessibility2` (≈2× default body), never above `.accessibility5`. Default `.large` → `.accessibility2`; `.accessibility1` → `.accessibility4`; `.accessibility3`+ → `.accessibility5`. It is never smaller than the user's own setting.
- **Dismissal**: tap anywhere, the ✕ button (`enlarged-view-close`, top trailing), or the VoiceOver escape gesture. A "Tap anywhere to close" hint sits at the bottom at the regular text size.
- **VoiceOver**: the notes element carries the button trait and a "Double-tap to show larger" hint; its default action opens the cover.
- **Implementation**: reusable `.enlargeOnLongPress(accessibilityIdentifier:enlarged:)` / `.enlargeNotesOnLongPress(title:notes:accessibilityIdentifier:)` modifiers in `Views/Shared/EnlargeOnLongPress.swift`.

#### Tests
- Unit (`EnlargedTypeSizeTests`): the size mapping above — `.large` → `.accessibility2`; every input maps within `.accessibility2`…`.accessibility5` and ≥ the input; `.accessibility1` → `.accessibility4`; `.accessibility3`/`.accessibility5` → `.accessibility5`; monotonic across all sizes.
- E2E (`e2e-spec/scenarios/active-workout-focused.yaml`, "long-press on exercise notes shows enlarged view"): the fixture's Bench Press (the current, expanded exercise) has notes; long-press `exercise-notes-0`, expect `enlarged-view` and `enlarged-view-close` visible, tap `enlarged-view-close`, expect `enlarged-view` gone and `active-workout-screen` visible.

### Set Completion
- **Tap current set** → no-op (already expanded)
- **Edit weight/reps fields** → updates edit values; weight propagates to remaining pending sets in same exercise that share the edited set's target weight (see Weight Propagation below)
- **Inline weight on reps-only sets (GH #194)**: a set logged as reps-only / bodyweight (no target weight) shows a compact **"add weight"** affordance (`set-add-weight-button`) in place of the weight field. Tapping it reveals the weight stepper/field inline so a weight can be logged without editing the exercise definition. The entered weight is saved against the user's default weight unit (`UserSettings.defaultWeightUnit`) since the set started unitless. Leaving the field blank logs no weight (the set stays reps-only) — adding weight is opt-in per set. The same affordance appears in the inline edit form for an already-logged reps-only set.
- **Complete button visibility**: The checkmark complete button is hidden when `targetTime != nil` (timed sets). Timed sets are completed exclusively via the ExerciseTimerView Done button. The Skip button remains visible for all set types.
- **Tap "Complete"** → records actual values from input fields, advances to next set
  - **Critical**: The actual values saved MUST be whatever the user has entered in the input fields at the time of tapping "Complete". If the user edited weight from 225 to 230, save 230. If the user edited reps from 5 to 6, save 6. The input fields are the source of truth, not the original target values.
  - If rest seconds defined and auto-start enabled: starts rest timer automatically
  - If rest seconds defined and auto-start disabled: shows Start/Skip rest suggestion
  - If all sets complete: triggers Finish flow
- **Tap "Skip"** → marks set as skipped, advances

### Weight Propagation (GH #5, regression GH #489)
Changing a set's weight carries over to the remaining sets of that exercise that were planned at the same weight, so the user doesn't re-enter it on every set (e.g. 3 × 92.5 → bump set 1 to 95 → sets 2 and 3 show 95).

- **Scope**: only *pending* sets that come **after** the edited set in the **same exercise** and whose **target weight equals** the edited set's target weight (same value and unit). Sets planned at a different weight (pyramids, ramps, back-off sets) keep their own target. Completed and skipped sets never change. Sets with no target weight are not affected.
- **Live while editing**: as the user changes the current set's weight (typing or the +/− stepper), those pending rows display the new weight immediately.
- **Carried by completion**: once a set is completed, each later pending set with the same target weight is *suggested* the actual weight of the most recent completed set before it with that target weight. The suggestion is shown on the pending row and pre-fills the weight field when the set becomes current. It is derived from the session's logged sets, so it survives app relaunch and resuming the session; editing that completed set's weight re-derives the suggestion. Skipped sets don't contribute.
- **Targets are untouched**: propagation never rewrites the session's (or plan's) target weight — "Target: …" still shows the planned weight, and the summary/history keep the plan. The value logged is whatever is in the field when the set is completed (see Set Completion).
- Superset cards apply the same rule per member exercise (sets of other exercises in the superset are never affected).
- **Implementation**: pure function `ActiveWorkoutViewModel.suggestedWeight(forSetAt:in:currentSetIndex:currentWeight:)`; `SetRowView.suggestedWeight` renders it on pending rows and seeds the weight field when the row becomes current.

#### Tests
- Unit (`ActiveWorkoutWeightPropagationTests`):
  - editing the current set (index 0, target 92.5) to 95 → later pending sets with target 92.5 suggest 95; a later set with target 100 suggests nil; the current set itself suggests nil.
  - live weight is ignored when the current set comes after the queried set, or its target weight differs, or the live value is nil.
  - after set 0 (target 92.5) completes at 95 with no live edit → sets 1 and 2 suggest 95; a set whose most recent same-target completed set was logged at target → suggests that value (92.5).
  - the most recent completed same-target set wins (set 0 @95, set 1 @97.5 → set 2 suggests 97.5); skipped sets are ignored.
  - target weights in different units don't match (92.5 lbs vs 92.5 kg); completed/skipped queried sets and sets with no target weight suggest nil.
- E2E (`e2e-spec/scenarios/weight-propagation.yaml`, fixture `weight-propagation-workout.md`: Machine Row 3 × 92.5 then 100 × 3): tap "Increase weight by 2.5" on set 1 → "95 lbs" shown (pending sets 2–3) and "100 lbs" still shown; complete set 1, tap increase on set 2 → "97.5 lbs" shown (set 2 started at the carried-over 95; set 3 follows live) and "100 lbs" still shown.

### Drop Set Recording
- Drop sets (`isDropset == true`) display a full-width **"Add Drop"** button below the current entry inputs. The button is 44pt tall with a bordered outline style (`destructive` color with 0.3 opacity stroke) to provide a clear, distinct tap target that won't be confused with the "Complete Set" button below it.
- **Tap "+ Drop"** → adds a new entry row (next groupIndex) with weight/reps input fields. The weight field pre-fills with the previous entry's weight minus one coarse step — 5 lbs or 2.5 kg by the set's unit (`SetRowView.dropWeightDecrement(for:)`) — since the user typically reduces weight. Reps pre-fill with the remaining count toward the target.
- Multiple drops can be added before completing the set.
- **Tap "Complete"** → records all entries (each at its own groupIndex) as actual values on the single SessionSet.
- **Remove a drop** → swipe left or tap the minus button on a drop entry to remove it before completing.
- Completed drop sets display all entries in a compact format: "225×10 → 185×6 → 135×4" with a "Drop" badge.
- Drop sets with no added drops behave identically to normal sets (single entry at groupIndex=0).

### Set Editing (completed/skipped sets)
- **Tap completed/skipped set** → opens inline edit form with editable fields for weight, reps, and/or time (matching the set type). Time fields are editable TextFields for timed sets (not read-only).
- **Steppers (GH #524)**: every field in the form is flanked by the same −/+ stepper buttons as the current set (weight step from Settings, ±1 rep, the time step rule below), so a logged set can be corrected without the keyboard. The form is two rows: inputs on the first; actions on the second — the set note button (`set-note-button`) leading, then trailing: overflow menu (Mark as Skipped / Clear Log), cancel, save.
- **Tap save (checkmark)** → saves changes to completed set (including edited time for timed sets)
- **Tap cancel / tap the row again** → closes edit form

### Quick Add Set (GH #524)
Adding a set mid-workout must not require the Edit Exercise sheet.
- Every expanded exercise card ends its set list with an **"Add Set"** row (`add-set-button-{exerciseIndex}`, shared `AddSetRow` view) styled as a **ghost set row**: a `plus` glyph in the 28pt set-number column, "Add set" at `lmSubheadline` in the primary color where the values go, the same `spacingXS`/`spacingSM` insets as `SetRowView`, and a 32pt minimum height — so it reads as the next line of the set list, not a button bar, rendered after the last set row (and any inline timers) and before the YouTube link. It is shown whether or not the exercise still has pending sets — it is most useful once every planned set is done.
- **Tap "Add Set"** → appends one pending set to the exercise, cloned from the exercise's last set: same target reps, target time and weight unit. The new set's target weight is the last set's *logged* weight when that set was completed, otherwise its target weight — the same "weight follows what you actually lifted" rule as Weight Propagation. Notes and drop / AMRAP / per-side flags are not cloned. The clone is computed by the pure function `ActiveWorkoutViewModel.addSetTemplate(cloning:)`; it returns nil for an exercise with no sets, in which case the row is not shown (the Edit Exercise sheet still covers that case).
- **Rest carries forward**: the rest *between* the exercise's sets is preserved. The new set's rest is the last set's rest when it has one, otherwise the rest of the set before it (plans normally put `@rest` on every set but the last). When the last set had no rest, that same rest is written onto it (`SessionStore.updateSetRest` → `SessionRepository.updateSessionSetRest`, a rest-only update that leaves measurements and unit untouched) so the formerly-last set and the new set are not run back to back; the "Rest m:ss" placeholder then appears between them. No rest anywhere in the exercise → the new set has none.
- Persisted through `SessionStore.addSetToExercise` — the same path as the Edit Exercise sheet's Add Set — so it syncs and survives relaunch. The Live Activity set count refreshes.
- If the exercise had no pending set left, the new set becomes the current set immediately and the card stays expanded.
- **Superset cards** show one "Add Set" row per member exercise at the bottom of the expanded card (`add-set-button-{exerciseIndex}`, label "Add Set · {exercise name}"), since superset members have no pencil button of their own.

#### Tests
- Unit (`QuickAddSetTests`): template clones target weight / unit / reps / rest of the last set; uses the last set's actual weight (and unit) when it is completed; keeps target reps even when actual reps differ; a timed set clones target time (not the elapsed time) with nil reps; a skipped last set clones targets; an exercise with no sets → nil; rest falls back to the previous set's rest and `previousSetRest` is set only when the last set had none; no rest anywhere stays nil. `QuickAddSetRepositoryTests`: the rest-only update preserves status, targets and the kg unit.
- E2E (`active-workout-focused.yaml`, "add set appends a cloned set"): on the active-workout screen tap `add-set-button-0` (Bench Press, 3 planned sets) → `set-row-0-3` appears.

### Set Notes (GH #524)
Each set can carry a short free-text note ("felt heavy", "grip slipped", "slow eccentric"). Plan set notes — trailing text on an LMWF set line — surface here too.
- **Source**: `SessionSet.notes`. When a session is created from a plan, each set's `PlannedSet.notes` is copied into the session set (previously dropped). Sets added mid-workout start with no note.
- **Display (pending / completed / skipped rows)**: an italic caption line (`set-note-text`, secondaryLabel, `note.text` glyph) directly under the set's values, indented to the value column. Tapping it opens the editor. Hidden while the row's inline edit form is open (the form's note button takes over). Notes are not truncated on the active workout.
- **Display (current set)**: the note must not add a row. It shares the current set's reserved hint line with the target hint: that line shows "Target: …" when the values differ from the plan, the note (italic, secondaryLabel) when one exists, and `Target: … · note` when both apply; the line is still laid out (invisible) when neither applies so the Complete Set button never jumps.
- **Entry point**: the current set's bottom row is [note button][Complete Set]: a 44pt `set-note-button` to the left of the Complete Set button (timed sets have no Complete button, so the note button sits alone in that row). The same button leads the inline edit form's action row for completed / skipped sets. Icon: `note.text.badge.plus` (secondaryLabel) when the set has no note, `note.text` (primary) when it does. Pending, not-yet-current sets have no button; an existing note is still shown and tappable.
- **Editor**: `SessionNotesSheet` reused with title "Set {n} Note", prompt "A quick note about this set — a form cue, how it felt, the equipment. Plain text.", identifiers `set-notes-editor`, `set-notes-save-button`, `set-notes-cancel-button`. Saving calls `SessionStore.updateSetNotes(setId:notes:)` → `SessionRepository.updateSessionSetNotes`; whitespace-only input is normalized to nil (clears the note), `updated_at` is bumped and a `SessionSet` sync change is emitted. The note persists immediately — it is independent of set status and of completing the set.
- **History**: `HistoryDetailView` set rows show the note as an italic caption under the set values (see `history-detail.md`). The JSON export already carried per-set `notes`; the session LMWF export now emits them too (see `data-model.md` → SessionSet).

#### Tests
- Unit (`SessionSetNotesTests`): `createFromPlan` copies planned set notes and leaves nil when absent; `updateSessionSetNotes` persists, trims, normalizes empty → nil and returns a `SessionSet` save change; a set added mid-workout has nil notes.
- Unit (`SessionLMWFEncoderTests`): a set with a note encodes as `- 185 lbs x 8 @rest: 90s slow eccentric` and round-trips through `MarkdownParser` with `notes == "slow eccentric"`; a note without modifiers round-trips; newlines in a note collapse to spaces; `@` characters are dropped so the note cannot be read as a modifier.
- E2E (`active-workout-focused.yaml`, "set note can be added to the current set"): tap `set-note-button`, type "Felt heavy" into `set-notes-editor`, tap `set-notes-save-button`, expect text "Felt heavy" on screen.

### Rest Timer
- After set completion with rest seconds: rest timer or suggestion appears inline after the completed set
- **Single visible instance**: At most one rest timer is rendered at a time, regardless of how many exercises have pending sets. The timer is scoped to the specific set whose completion started it (the *triggering set*), identified by `RestTimerState.triggeringSetId`. When the user completes sets out of order — leaving multiple exercise cards with pending sets — the timer appears only on the card that owns the triggering set, immediately below that set row. Other in-progress cards must not echo the same timer.
- **Survives card collapse**: Completing the last set of an exercise collapses its card (see Exercise Collapse Behavior), and the user can also collapse a card manually. The rest timer must remain visible through this — it is exactly when rest has just started. While the owning card is expanded the timer renders inline below the triggering set; while that card is collapsed the same timer renders under the card's header instead, so it is never hidden inside the collapsed content. The timer is still owned by exactly one card, so collapsing does not duplicate it (GH #212). This applies equally to single-exercise cards and superset cards.
- **Stays on screen after completion (GH #444)**: Completing a set must never auto-scroll the rest timer it just started off-screen. While a rest timer is running after a completion, post-completion auto-scroll (see Exercise Timer → Auto-scroll to the timer) treats the rest timer as the anchor:
  - Focus moved to a different card (e.g. the last set of an exercise was completed, so its card collapsed with the timer under its header) → scroll the rest timer to the **top** of the viewport instead of scrolling the next card's top there. The next card renders directly below, so as much of it as fits (including its exercise timer) stays visible too.
  - Focus stayed in the same card and its current set is timed → center that set's exercise timer as before; the rest timer sits directly above it (triggering set row → rest timer → current set row → exercise timer).
  - Otherwise (same card, untimed current set, or nothing left pending) → scroll the **minimal** amount needed to make the rest timer visible (no movement when it already is), so a timer inserted at the bottom edge of the screen is revealed without disturbing the user's place.
  - The rest timer carries its own scroll identity `rest-timer-{generation}` (`ActiveWorkoutViewModel.restTimerScrollId(generation:)`), which also resets its state for each new timer instance. Its Stop button has accessibility identifier `rest-timer-stop-button`.
  - Unit tests (`ActiveWorkoutAutoScrollTests`): rest running + focus moves to a rep card → `.restTimer(pinToTop: true)`; + focus moves to a timed card → `.restTimer(pinToTop: true)`; + same card untimed → `.restTimer(pinToTop: false)`; + same card timed → `.exerciseTimer`; + all sets done → `.restTimer(pinToTop: false)`; + superset sibling still pending → `.restTimer(pinToTop: false)`; a rest timer whose triggering set is not in the session is ignored; rest scroll id differs per generation.
  - E2E (`e2e-spec/scenarios/rest-timer-auto-scroll.yaml`): finishing the last set (with `@rest`) of an exercise that is followed by a long exercise leaves the rest timer's Stop button on screen without any manual scroll.
- **Tap "Start"** → starts countdown timer with audio ticks at 5/4/3/2/1s and completion tone at 0 (when Countdown Sounds setting is enabled). Audio ticks must fire at whole-second boundaries — the timer display tick must be aligned to second boundaries (not offset by the fractional time at which the timer was started).
- **Tap "Skip"** → dismisses rest suggestion
- **Tap "Stop"** → stops running timer (including overrun)
- Timer completion plays completion sound, clears "Up Next" preview
- **Continue past zero (overrun)**: When the countdown reaches zero the timer does NOT auto-dismiss. It fires the zero-crossing alert (completion sound + haptic, gated by the Countdown Sounds setting), switches the timer color to amber (`LiftMarkTheme.warning`) and begins **counting up from zero** as an overrun indicator. The overrun display is formatted as `+M:SS` (e.g. `+0:23`, `+1:05`). The zero-crossing alert fires exactly once per timer instance — it does NOT re-fire on subsequent overrun ticks. Countdown audio ticks (5/4/3/2/1) only fire while in the counting-down phase; no ticks fire during overrun. The timer keeps ticking in overrun until the user taps **Stop** or the next set implicitly dismisses it (see Auto-dismiss below).
- **Auto-dismiss on next set**: If a rest timer is currently running (countdown OR overrun) and the user completes or skips the next set, the running rest timer is dismissed. If the newly completed set also has `restSeconds` defined, a new rest timer starts for that set's rest duration. The user's action of completing the next set implicitly signals they are done resting. A freshly-started timer always begins in the counting-down phase with a new `startDate` — overrun state does not carry across timer instances.
- **Auto-dismiss on timed-set start (GH #435)**: If a rest timer is running (countdown OR overrun) and the user taps **Start** (or **Resume**) on a timed set's ExerciseTimerView — on any card — the rest timer is dismissed exactly as if **Stop** had been tapped: it is removed from the view hierarchy, its display tick stops, and the Live Activity rest countdown is cleared. Starting the hold signals the rest is over. The policy is the pure function `ActiveWorkoutViewModel.restTimer(_:afterStartingTimedSet:)`, which always returns `nil`.
- **Single audio driver (GH #435/#436)**: At most one timer drives countdown audio at any moment. Because a running hold always dismisses the rest timer (above), and at most one rest timer exists (Single visible instance), the rest timer and a timed-set timer never both emit ticks/completion tones. Otherwise the rest timer's 5/4/3/2/1 ticks and completion tone play mid-hold and sound like the hold ended early (the reported "Child's Pose 1:00 hold beeps out at 0:45").
- **Countdown cue computation**: Both the rest timer and the exercise timer derive their audio cues from the shared pure `CountdownCueTracker`, keyed only to **that timer's own** `targetSeconds` and elapsed seconds (computed from that timer's own `startDate`). `advance(toElapsed:)` returns `.tick(remaining:)` exactly once for each remaining second in 5...1 while counting down, and `.complete` exactly once when elapsed first reaches `targetSeconds` (never earlier). A jump that skips past zero (e.g. foreground return) yields only `.complete`; no cues fire after completion.
  - Tests (`CountdownCueTrackerTests`): a 60s target emits no cue before elapsed 55, ticks 5..1 at elapsed 55..59, and `.complete` exactly at 60 and never again; each tick fires once even when the same elapsed is observed repeatedly; a rest timer started at t=0 and dismissed when a 60s hold starts at t=15 produces no cues during the hold, so the only cues heard are the hold's own (at hold-elapsed 55..60); `restTimer(_:afterStartingTimedSet:)` returns nil for a rest timer owned by the same exercise or a different card.
- **State machine**: The timer's runtime display state is derived by a pure, testable state machine (`RestTimerTick`) from three inputs — `totalSeconds`, `startDate`, and the current `Date()`. It exposes `phase` (`.counting` | `.overrun`), `remainingSeconds`, `overrunSeconds`, `isOverrun`, and a formatted `displayString`. The SwiftUI view renders from this tick and fires side effects (sound/haptic) based on observed phase transitions.
- **Background resilience**: Rest timer uses wall-clock `Date()` timestamps internally (not counter-based). A `startDate` is recorded on timer start, and the current tick is computed as `RestTimerTick.compute(totalSeconds:, startDate:, now:)`. The 1-second Timer is kept only for UI updates and must keep ticking during overrun. The timer responds to `scenePhase` changes to recalculate on foreground return. On return to foreground, the timer must restart its display update tick if it was running before backgrounding (the system may invalidate the Timer during extended background periods) — this applies equally in the counting-down and overrun phases.

### Exercise Timer (timed sets)
- ExerciseTimer component appears **inline directly below the current set row** (not at the bottom of the exercise card). This keeps the timer visually associated with the active set when multiple timed sets exist.
- ExerciseTimer component appears for sets with `targetTime`
- **Auto-scroll to the timer (GH #433)**: When completing a set makes a timed set the current set — the next set in the same card, or the first pending set of the card that focus advances to — the list scrolls so that set's ExerciseTimerView is centered on screen. The user must never have to scroll to find the timer for the set they are about to start. The timer carries its own scroll identity (`exercise-timer-{setId}`), distinct from the set row's id. For supersets the current set is the first pending set in round-robin order, matching the card's own timer placement.
  - The scroll decision is a pure function `ActiveWorkoutViewModel.autoScrollTarget(exercises:lastInteractedExerciseId:restTimer:)` returning `.exerciseTimer(setId:)`, `.card(id:)`, `.restTimer(pinToTop:)`, or nil, and all post-completion scrolling goes through it. The *focus card* is the card containing the last-interacted exercise while it still has pending sets (for a superset, any child counts), otherwise the next card with pending sets after it, wrapping around. When a rest timer is running the rules in Rest Timer → Stays on screen after completion (GH #444) apply. Otherwise: if the focus card's current set is timed → `.exerciseTimer`; else if focus moved to a different card → `.card` (scroll that card's top into view; superset cards are identified by the parent exercise id); else nil (stay put).
  - Unit tests (`ActiveWorkoutAutoScrollTests`) cover: timed next set in the same card, rep next set in the same card (no scroll), timed and rep next exercise, skipped/completed sets passed over, zero `targetTime` treated as untimed, no prior interaction, wrap-around, all done, round-robin superset timer, finished child with a pending sibling (no scroll), and superset card targeting via the parent id.
  - E2E (`e2e-spec/scenarios/timer-auto-scroll.yaml`): finishing the last set of an exercise that is followed by a timed exercise whose timer would sit below the fold leaves that timer's Start button visible without any manual scroll.
- This applies equally to timed sets inside a superset: when the current pending set in the interleaved superset list has a `targetTime`, the same `ExerciseTimerView` renders directly below that set row. Re-pending a previously skipped timed set (via "Clear Log" in the edit menu) restores the timer.
- **Tap Start / Resume** → begins counting up toward target, and dismisses any running rest timer (see Rest Timer → Auto-dismiss on timed-set start). Countdown ticks (5/4/3/2/1 before target) and the completion tone are computed from this set's own `targetSeconds` via `CountdownCueTracker` (gated by the Countdown Sounds setting).
- **Tap Pause** → pauses timer; elapsed time is frozen
- **Tap timer display** → toggles between count-up and count-down display modes:
  - **Count-up**: Shows elapsed time counting from 0 toward target (e.g., "0:00 → target")
  - **Count-down**: Shows remaining time counting from target toward 0 (e.g., "target → 0:00"). Displayed as `max(0, targetSeconds - elapsed)` while still counting down.
  - **Count-down overrun**: When the count-down reaches zero the timer does NOT auto-dismiss. It fires the zero-crossing completion cue (completion sound, gated by the Countdown Sounds setting — fires exactly once per timer instance, not on every overrun tick) and transitions to an overrun display. The timer color switches to amber (`LiftMarkTheme.warning`) and the display format becomes `+M:SS` (e.g. `+0:23`) counting up from zero, indicating how far past the target the user has gone. Overrun continues until the user taps **Done** (which logs `actualTime = elapsed`, including the overrun portion), **Pause**, or the set is otherwise completed. Toggling to count-up mode while in overrun simply shows the full elapsed time (which is > target) in the count-up success color. Overrun applies only to count-down mode; count-up mode has no overrun concept.
  - The **initial mode** for each new timed set is determined by the `defaultTimerCountdown` user setting (see [Settings → Default Timer Countdown Behavior](./settings.md)). Default is count-up (setting off). Users who prefer count-down can enable the setting to skip the per-set toggle.
  - Count-down mode is only available when `targetSeconds` is not nil. When no target exists, the timer always shows count-up regardless of the setting.
  - A small arrow icon (up or down) appears next to the timer text to indicate the current mode.
  - The toggle state is local to the timer instance and resets to the setting-defined default when a new timed set begins.
- **Done button** → visible immediately once the timer is started (including at 0:00 elapsed), whether the timer is running or paused. Always uses success (green) styling to be visually consistent with the "Complete Set" button. Logs the current elapsed time as `actualTime`.
- **Background resilience**: Exercise timer uses wall-clock `Date()` timestamps. A `startDate` is set on start/resume. On pause, elapsed time is accumulated into `pausedElapsed` and `startDate` is cleared. Total elapsed = `pausedElapsed + (startDate != nil ? Date().timeIntervalSince(startDate!) : 0)`. The timer responds to `scenePhase` changes to recalculate on foreground return. On return to foreground, the timer must restart its display update tick if it was running before backgrounding (the system may invalidate the Timer during extended background periods). The `onDisappear` handler must only invalidate the Timer scheduling object — it must NOT reset timer state (`startDate`, `pausedElapsed`, `isRunning`, `displayElapsed`), because SwiftUI may call `onDisappear` during app backgrounding while the timer should continue tracking time. Full state reset only happens in the explicit `stopTimer()` path (Done button or set completion).
- **Timer tick alignment**: Both rest timers and exercise timers must align their 1-second display ticks to whole-second boundaries. On start, compute the delay to the next whole second, fire the first tick at that boundary, then schedule repeating 1-second ticks. This ensures countdown sounds at 5/4/3/2/1s fire precisely when the displayed time transitions, not at arbitrary offsets.
- **On set completion (timed sets)**:
  - If the exercise timer was started (elapsed > 0): log `actualTime` as the elapsed seconds from the timer at the moment of completion. If the timer is running, capture the current elapsed time. If the timer is paused, capture the paused elapsed time.
  - If the exercise timer was NOT started (completed via the set checkmark without starting the timer): log `actualTime` as the `targetTime` value from the plan.
  - **After logging**: the timer is dismissed and reset to 0. If there is a next timed set, a fresh timer appears ready for the next set.

### Per-Side Timed Sets
- During session creation, each timed set (`targetTime != nil`) with `isPerSide == true` is **expanded** into two separate session sets: one with `side = "left"` and one with `side = "right"`.
- Both sets are visible upfront in the exercise card — they are not hidden or sequential within a single timer.
- Example: An exercise with `- 30s per side` × 2 sets produces 4 session sets: Set 1 Left, Set 1 Right, Set 2 Left, Set 2 Right.
- Each expanded set has its own independent ExerciseTimerView — no sequential left/right logic within the timer.
- The set row displays a side label badge ("Left" or "Right") next to the set number.
- Target label shows "/side" suffix to clarify the target is per-side (e.g., "Target: 1:00/side").
- `actualTime` is recorded independently per side (each set stores its own elapsed time).
- The `is_per_side` flag is preserved on both expanded sets for display purposes.
- **Non-timed** per-side sets (rep-based, e.g., `25 x 12 @perside`) are NOT expanded — they remain a single set with the `/side` badge, as they have no timer.
- **Order indexing**: Expanded sets use fractional-style ordering to maintain correct position. For a per-side set at `order_index` N, the left set gets `order_index` 2*N and the right set gets `order_index` 2*N+1 (all sets in the exercise are re-indexed during expansion).

### Plate Calculator
- For barbell exercises (detected by `PlateCalculator.isBarbellExercise`): shows plate breakdown in a blue info box **above** the weight × reps input row
- Font size: `.callout` for text, `.caption` for icon — sized for easy readability during a workout
- Format: "45lb bar + Xlbs per side" (via `PlateCalculator.formatCompletePlateSetup`)
- Updates live as the user edits the weight field
- Hidden when weight is less than bar weight or exercise is not a barbell exercise
- See `spec/services/plate-calculator.md` for full service specification

### Header Actions
- **Tap "Pause"** → confirmation alert → saves progress → navigates back
- **Tap "+" (Add Exercise)** → opens AddExerciseModal
- **Tap "Finish"** → behavior depends on workout state:
  - All complete → directly completes → navigates to `/workout/summary`
  - Incomplete (pending) sets remain → "Finish Workout?" alert. The incomplete count considers only **pending** sets (not skipped sets — those are intentional). Button text: "Finish Anyway" when pending > 0, "Finish" when 0. Message: "You have N incomplete sets. They will be marked as skipped." when pending > 0, or "Great job completing all your sets!" when 0.
    - Finish Anyway → completes workout → navigates to `/workout/summary`
    - Cancel → returns to active workout
  - **Majority skipped** → if >50% of total sets are skipped and <50% are completed, show a "Discard Workout?" confirmation with options:
    - "Discard" (destructive) → cancels session without logging, navigates back
    - "Log Anyway" → completes workout normally → navigates to `/workout/summary`
    - "Cancel" → returns to active workout

### YouTube Links
- Displayed at the **bottom of the expanded exercise card** (below all sets), not in the header
- Shown as a centered descriptive link: `Search "Exercise Name" on YouTube` with play.rectangle icon
- Hidden when the exercise card is collapsed
- Tapping opens YouTube search for the exercise

### Exercise Editing
- **Tap pencil icon** (top-right of exercise card header, 36x36 tap target, `.body` font) on exercise → opens Edit Exercise sheet with two tabs:
  - **Form tab** (default): structured fields for name, equipment, notes, and an editable list of sets (weight/reps/time/rest fields, add set, delete set, reorder). Each set row exposes a per-set rest input (seconds, `edit-set-rest-{index}`). Empty rest input means "no rest" (stored as NULL).
  - **Removing / reordering sets must be discoverable**: the Sets section header carries a standard **Edit** button (`edit-exercise-sets-edit-button`). Tapping it puts the list in edit mode, showing a delete handle and a drag handle on every set row; Done leaves edit mode. Swipe-to-delete and long-press drag keep working as shortcuts, but they are not the only way. Deleting a row removes that set on Save (a `.delete` change), including a logged set.
  - **Markdown tab**: TextEditor with exercise in LMWF format (`## Name`, `@type: equipment`, notes, `- weight x reps @rest: Ns`); parsed on save via MarkdownParser. Rest is round-tripped via the `@rest:` modifier on each set line, so switching between Form and Markdown preserves user-entered rest values.
- **Sheet must display exercise data**: The edit sheet must always be pre-populated with the tapped exercise's current data (name, equipment, notes, sets). A blank or empty sheet is a bug — the sheet presentation must be bound directly to the exercise being edited.
- **Segmented picker** (`edit-exercise-mode-picker`) toggles between Form and Markdown tabs
- Switching tabs syncs data: Form→Markdown regenerates LMWF, Markdown→Form parses the text
- **Save** (`edit-exercise-save`) → updates exercise name/notes/equipment + applies set changes (add/update/delete)
- **Set completeness (TC-E14)**: a set with a weight but no reps **and** no time is incomplete — the LMWF spec and validator reject it (`liftmark-workout-format/examples/errors/tc-weight-no-reps.md`), so the Edit Exercise sheet must too. **Both** tabs enforce this:
  - **Markdown tab** already rejects it via `MarkdownParser.parseWorkout` (the parse fails and the error is shown).
  - **Form tab** must apply the same rule: on Save, if any set has a positive weight but neither reps nor time, the save is blocked and an inline error is shown (`edit-exercise-form-error`) naming the offending set, e.g. *Set 2 — Incomplete set: "26 lbs". Weight with unit requires reps (x 5) or time (x 60s)*. A weighted carry must be entered as weight + time (`26 lbs x 30s`), not weight alone.
  - A bodyweight/reps-only set (no weight) is unaffected; weight is optional, reps/time are what a weight requires.
- **Cancel** (`edit-exercise-cancel`) → dismisses without saving

| Element | testID | Type |
|---------|--------|------|
| Mode picker | `edit-exercise-mode-picker` | Picker |
| Name field | `edit-exercise-name` | TextField |
| Equipment field | `edit-exercise-equipment` | TextField |
| Notes field | `edit-exercise-notes` | TextEditor |
| Form container | `edit-exercise-form` | Form |
| Markdown editor | `edit-exercise-markdown` | TextEditor |
| Markdown view | `edit-exercise-markdown-view` | View |
| Form validation error | `edit-exercise-form-error` | Text |
| Add Set button | `edit-exercise-add-set` | Button |
| Sets Edit/Done button (section header) | `edit-exercise-sets-edit-button` | Button |
| Save button | `edit-exercise-save` | Button |
| Cancel button | `edit-exercise-cancel` | Button |
| Set weight field | `edit-set-weight-{index}` | TextField |
| Set reps field | `edit-set-reps-{index}` | TextField |
| Set time field | `edit-set-time-{index}` | TextField |
| Set rest field | `edit-set-rest-{index}` | TextField |

### Add Exercise
- **Tap "+" in header** → opens AddExerciseModal with markdown template
- Enter exercise markdown → **Save** → parses and adds exercise to session
- **Accepted input**: The sheet accepts either a full workout markdown (`# Title` + `## Exercise` + sets) or a standalone exercise block (`## Exercise` + sets with no workout header). When no `# Workout` header is present the parser is invoked with a synthetic header prepended — users should not have to type a workout title just to add a single exercise mid-session. The example hint text shows the standalone form.

### Section Display
- Workouts may contain organizational sections (e.g., Warmup, Main Workout, Cool Down) defined by section headers in the LMWF format.
- Section header dividers give priority horizontal space to the section name text (`layoutPriority(1)`, `fixedSize`), with divider lines flexing to fill remaining width. When text wraps, it is centered.
- Section headers (`groupType == .section`, empty sets) are **not** rendered as exercise cards — they are purely organizational.
- Exercises within a section (`parentExerciseId` pointing to the section header) are rendered as **individual standalone exercise cards**, identical to top-level exercises.
- Section children must not be skipped or treated as orphans — they are the primary content of the workout.
- A workout can freely mix sections, supersets within sections, and top-level exercises.

### Superset Display
- Superset exercises are grouped into a **single combined card** showing all children together
- The superset parent (`groupType == .superset`, empty sets) provides the card header with a purple circular icon (arrow.triangle.2.circlepath), a solid purple "SUPERSET" capsule tag, and the superset title
- Children (`parentExerciseId` pointing to parent) are grouped under the parent card
- The card subtitle lists children with their display numbers (e.g., "3. Tricep Pushdown + 4. Overhead Extension")
- Sets are displayed **interleaved round-robin**: child A set 1, child B set 1, child A set 2, child B set 2, etc.
- Each set row shows the exercise name label to identify which exercise it belongs to
- The superset parent and its children are NOT rendered as separate standalone cards
- **Single-member supersets**: a superset parent with only one child is not a real superset (nothing to alternate with). The lone child is rendered as a standalone exercise card, not a grouped superset card. A superset is grouped only when it has 2 or more members (`SupersetGrouping.isRealSuperset`). The plan (pre-start) view applies the same rule, so both views render single-member supersets identically.
- **Exercise numbering**: Superset parents and section headers are excluded from the numbered badge index. Only exercises with sets (regular exercises and superset children) receive a sequential number. A superset with 2 children counts as 2 exercises in the numbering sequence.
- **Session creation**: When creating a session from a plan, `parentExerciseId` must be mapped from plan exercise IDs to the corresponding session exercise IDs so superset grouping is preserved

### Exercise Card Tinting
- Each exercise card on the active workout screen is tinted by its *aggregate set status*, providing an at-a-glance signal of how the exercise was resolved. The rule applies only to **finalized** exercises — every set must have a terminal status (`.completed` or `.skipped`). A single `.pending` (or `.failed`) set keeps the card neutral.
- Tint states map from `[SessionSet.status]` as follows:

| Aggregate state | Treatment | Background |
|-----------------|-----------|------------|
| All sets completed | Green tint | `secondaryBackground` + Success overlay at 18% opacity |
| All sets skipped | Amber tint | `secondaryBackground` + Warning overlay at 18% opacity |
| Mixed (some completed, some skipped; all finalized) | Diagonal split (green → amber) | `secondaryBackground` + `LinearGradient(Success 22%, Warning 22%)` from top-leading to bottom-trailing |
| Any pending set (not started or in progress) | Neutral | `secondaryBackground` |

- The `.failed` status is not one of the two finalized terminal states for this rule and keeps the card neutral so the user notices the failure.
- Tint overlays are layered on top of the existing `secondaryBackground` so that text contrast is preserved in both light and dark mode. The existing 60% opacity fade applied when an exercise is fully finalized is retained and composes with the tint.
- **Supersets** use the same rule, aggregating statuses across all child exercises' sets so the superset card reflects the combined state.
- The mapping is implemented as a pure function `ExerciseCardTint.from(statuses:)` in `Views/Workout/ExerciseCardTint.swift`; all tint decisions MUST go through it so behavior remains centrally testable.
- **Accessibility**: when non-neutral, the card exposes an `accessibilityValue` of "All sets completed", "All sets skipped", or "Mixed completed and skipped sets".

### Exercise Collapse Behavior
- Completed exercises (all sets completed or skipped) automatically collapse to a compact summary showing: exercise name, completion status badge, and a brief summary (e.g., "3/3 sets completed")
- Collapsed exercises can be tapped to expand and view full set detail
- When an exercise's last set is completed, it collapses and scroll focus moves to the next exercise (or to its exercise timer when the next set is timed — see Exercise Timer → Auto-scroll to the timer). If that completion started a rest timer, the rest timer is scrolled to the top instead so it stays visible with the next exercise below it (see Rest Timer → Stays on screen after completion)
- The currently active exercise (containing the current pending set) is always expanded
- User can manually expand/collapse any exercise
- **Tap target**: The entire exercise header row (number badge, exercise name, spacer area, set count) must be tappable to toggle collapse. The button label HStack must use `.contentShape(Rectangle())` so that transparent spacer areas forward taps. Additional `.padding(.vertical, 4)` ensures a comfortable vertical tap target.
- **Exercise timer persistence**: When a timed exercise has a running (or paused) ExerciseTimerView and the user collapses the exercise card, the timer state must be preserved. The ExerciseTimerView must remain in the SwiftUI view hierarchy (hidden visually when collapsed) so that its `@State` variables (`startDate`, `pausedElapsed`, `isRunning`, `displayElapsed`) survive collapse/expand cycles. The timer is rendered outside the collapsed content block with `.opacity(0)`, `.frame(height: 0)`, and `.clipped()` when collapsed, ensuring it is invisible and takes no space but remains alive in the view tree.

| Element | testID | Type |
|---------|--------|------|
| Collapsed exercise summary | `exercise-collapsed-{exerciseId}` | TouchableOpacity |
| Collapse/expand toggle | `exercise-toggle-{exerciseId}` | TouchableOpacity |

### Live Activities (iOS)
- **On appear**: If `liveActivitiesEnabled` setting is true and Live Activities are available, starts a Live Activity showing the current workout state (exercise name, set progress, overall progress). This handles both initial workout start and resume-after-pause.
- **On set completion**: Updates the Live Activity with the new current exercise/set and progress. If a rest timer starts, includes rest timer countdown in the Live Activity.
- **On set skip**: Updates the Live Activity with the new current exercise/set and progress.
- **On pause (dismiss)**: Ends the Live Activity before dismissing the view. The Live Activity must not persist after the active workout screen is dismissed via the Pause button.
- **On disappear (any navigation away)**: Ends the Live Activity. This is a safety net — if the view disappears for any reason (back navigation, swipe, tab switch), the Live Activity must be cleaned up.
- **On finish**: Ends the Live Activity with a "Workout Complete" message.
- **On discard**: Ends the Live Activity with a "Workout Discarded" message.
- **No duplicates**: At no point during the workout lifecycle should more than one Live Activity banner exist. The `startWorkoutLiveActivity()` call on appear must await cleanup of any existing activity before creating a new one (see Live Activities service spec).
- All Live Activity calls are guarded behind `settingsStore.settings?.liveActivitiesEnabled == true` and `LiveActivityService.shared.isAvailable()`.

### YouTube Links
- See "YouTube Links" section above — displayed at bottom of expanded exercise card, not in the header

## Navigation
- Back (via Pause) → previous screen
- `/workout/summary` — after finishing workout

## Data Integrity

- All exercises from the workout plan MUST persist throughout the entire workout session — no exercise may be removed except by explicit user action
- Workout data MUST survive app backgrounding, foreground transitions, and sync operations
- On crash recovery (app kill/restart), the active session MUST be restored from the database with all exercises and sets intact, including their completion status

## Error/Empty States
- **No active session**: LoadingView with "Loading workout..."
- **Store error**: Alert dialog with error message

## SetRow Component
Renders individual sets with multiple visual states:
- **Pending**: Shows target weight/reps (e.g., "135 lbs x 5"), neutral styling
- **Current (active form)**: Blue highlight, weight/reps input fields pre-filled with target values, Skip and Complete buttons. Uses consistent padding (spacingXS vertical, spacingSM horizontal) matching other set rows. Larger fonts (.title3.monospacedDigit() for inputs) and 44pt minimum tap targets. Layout is two rows: top row has inputs + skip button, bottom row has a full-width "Complete Set" button to separate it from skip and provide a large tap target. For per-side sets, a side label badge ("Left" or "Right") is displayed next to the set indicator, before the input fields.
  - **Stepper buttons**: Input fields are flanked by minus/plus stepper buttons (`minus.circle` / `plus.circle` icons) for quick adjustment during workouts. All values are clamped to a minimum of 0. Stepper buttons use `.secondaryLabel` color and `.callout` font size for reps/time, `.body` for weight.
    - **Weight**: the user's Weight Step setting — 2.5 or 5 lbs, mapped to 1.25 or 2.5 kg for kg sets (see `settings.md`). Applied to the main weight field, the inline edit form, and drop set weight fields.
    - **Reps**: +/-1 per tap. Applied to the main reps field, the inline edit form, and drop set reps fields.
    - **Time**: +/-5 seconds per tap for targets under 90 seconds; +/-30 seconds per tap for targets of 90 seconds or more (coarser steps so long holds don't need a dozen taps). Applied to timed exercise input fields and the inline edit form.
    - The stepper + field unit is the shared `StepperTextField` view (`Views/Shared/StepperTextField.swift`).
  - **Keyboard accessory bar (GH #524)**: while any stepper field has the keyboard up, a bar above the keyboard offers quick-adjust chips plus a trailing **Done** that dismisses the keyboard. Chips apply the same adjust helpers as the −/+ buttons (clamped at 0). Presets (`KeyboardAccessoryPresets`): weight −10 / −5 / +5 / +10 lbs or −5 / −2.5 / +2.5 / +5 kg by the set's unit; reps −1 / +1; time −0:30 / −0:15 / +0:15 / +0:30. Labels use a true minus sign and the field's own notation (`formattedWeight`, m:ss). Only the focused field's bar is shown. Applies to the current set, the inline edit form and drop-set entries. Unit (`SetRowStepperTests`): weight presets by unit, time/reps presets, label formatting.
  - **Target hint**: When a target exists, a "Target: 185 lbs x 5" hint line is always present in the layout to reserve its vertical space. It is only visible (opacity 1) when the user has changed weight or reps from the target values; otherwise it is hidden (opacity 0). This prevents the "Complete Set" button from jumping when the hint appears or disappears. The set note (GH #524) shares this line — see "Set Notes".
- **Up Next preview**: Compact single-line with "UP NEXT" label
- **Completed**: Green background, shows actual values (weight + reps), "Tap to edit"
- **Skipped**: Yellow/warning background, "Skipped", "Tap to edit"
- **Editing (completed/skipped)**: Expanded two-row form (stepped inputs; note / menu / cancel / save actions)
- **Set note line** (any state): italic caption under the values when `set.notes` is non-empty; see "Set Notes" above

### Set Data Display Requirements

**Critical**: Every set row MUST display the weight when it exists in the set data (`targetWeight` for pending/current sets, `actualWeight` for completed sets). A set row that shows only reps (e.g., "x 5") when weight data exists (e.g., 135 lbs) is a bug. The weight is the primary data point for strength training and must always be visible.

Set rows must display contextually appropriate fields based on exercise type:
- **Weighted sets** (`targetWeight` exists, `targetTime` nil): show weight field with unit (lbs/kg) and reps field
- **Timed sets** (`targetTime` exists, no `targetWeight`): show editable time input field labeled "Time (m:ss)", not "weight". The field value is displayed in `M:SS` (e.g. "1:15" for 75 seconds); typed input accepts either `M:SS` ("1:15") or raw seconds ("75" — normalized back to "1:15" on the next stepper tap or edit). The user can adjust the target time before starting the timer.
- **Weighted timed sets** (`targetWeight` AND `targetTime` exist, no `targetReps`): show weight input field with unit AND editable time input field. No reps field. Complete button hidden — timer Done button completes the set. The user-edited weight from the input field must be saved as `actualWeight` when the timer completes. The user-edited time is used as the new target for the timer.
- **Bodyweight rep sets** (no `targetWeight`, `targetReps` exists): show reps only, no weight field

| Set State | Weight Display | Reps Display | Time Display |
|-----------|---------------|-------------|-------------|
| Pending | Target weight + unit (e.g., "135 lbs") | Target reps (e.g., "x 5") | Target time in M:SS (e.g., "1:00") |
| Current | Pre-filled in weight input field | Pre-filled in reps input field | Pre-filled in editable time input field |
| Current (weighted-timed) | Pre-filled weight input field + unit | — (no reps) | Pre-filled in editable time input field (completed via timer) |
| Completed | Actual weight + unit | Actual reps | Actual time in M:SS |
| Skipped | "Skipped" label (no weight/reps) | — | — |

### Duration Display Consistency

All user-facing durations MUST render as `M:SS` (e.g. "0:45", "1:15") via the shared `DurationFormat.mmss` helper, matching the exercise and rest timers. This covers: the timed-set input field, pending/completed set rows, exercise card set summaries, rest placeholders, workout detail plan rows, inbox preview, history views and charts, and Live Activity set details. Raw-seconds display (e.g. "75", "60s") in any of these surfaces is a bug.

Exception — LMWF source syntax is not display: previews of LMWF lines (e.g. `- 30s @rest: 60s` in the exercise edit sheets), LMWF serialization, and parser warnings keep the format's `Ns` notation. The edit-sheet Form-tab time/rest inputs stay in raw seconds because they author LMWF values and sit directly above the `Ns` source preview.

`DurationFormat` MUST have unit tests covering formatting (including zero, sub-minute, minute boundary, and negative clamping) and input parsing (`M:SS` and raw seconds, rejecting malformed input).

### Rest Timer inline
- Shows after the last completed set when rest is needed
- Running timer: circular countdown display with Stop button
- Suggestion: "Rest: Xs" with Start/Skip buttons

### Rest Placeholder
- Between pending sets that have rest seconds: faint "--- Rest M:SS ---" divider (e.g. "Rest 1:30")
