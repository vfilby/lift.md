import SwiftUI

/// Editor for workout-level (session) notes.
///
/// Used in three places, all with the same contract:
/// - Active workout (mid-session) — accessible via a persistent header button.
/// - Workout summary (finish screen) — prompted after finish, pre-filled with
///   any in-progress notes.
/// - History detail — edit later, as many times as the user wants.
///
/// Plain free text, no tags or structured fields, per issue #91.
struct SessionNotesSheet: View {
    static let workoutPrompt = "Capture how this workout felt — energy, form cues, soreness, "
        + "anything worth remembering. Plain text."
    static let setPrompt = "A quick note about this set — a form cue, how it felt, the equipment. Plain text."

    let initialNotes: String?
    let onSave: (String?) -> Void
    let title: String
    /// Helper copy shown above the editor.
    let prompt: String
    /// Accessibility identifier prefix (`{prefix}-editor`, `-save-button`,
    /// `-cancel-button`) so the same sheet can back workout notes and per-set
    /// notes (GH #524) without the E2E runner confusing them.
    let identifierPrefix: String

    @State private var text: String
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool

    init(
        initialNotes: String?,
        title: String = "Workout Notes",
        prompt: String = SessionNotesSheet.workoutPrompt,
        identifierPrefix: String = "session-notes",
        onSave: @escaping (String?) -> Void
    ) {
        self.initialNotes = initialNotes
        self.title = title
        self.prompt = prompt
        self.identifierPrefix = identifierPrefix
        self.onSave = onSave
        self._text = State(initialValue: initialNotes ?? "")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: LiftMarkTheme.spacingSM) {
                Text(prompt)
                    .font(.lmCaption)
                    .foregroundStyle(LiftMarkTheme.secondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)

                TextEditor(text: $text)
                    .focused($isFocused)
                    .font(.lmBody)
                    .frame(minHeight: 180)
                    .overlay(
                        RoundedRectangle(cornerRadius: LiftMarkTheme.cornerRadiusSM)
                            .stroke(LiftMarkTheme.tertiaryLabel, lineWidth: 1)
                    )
                    .accessibilityIdentifier("\(identifierPrefix)-editor")

                Spacer()
            }
            .padding()
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .accessibilityIdentifier("\(identifierPrefix)-cancel-button")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(trimmed.isEmpty ? nil : trimmed)
                        dismiss()
                    }
                    .accessibilityIdentifier("\(identifierPrefix)-save-button")
                }
            }
            .onAppear { isFocused = true }
        }
    }
}
