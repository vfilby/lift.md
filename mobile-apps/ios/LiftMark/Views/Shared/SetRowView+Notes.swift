import SwiftUI

/// Per-set notes for `SetRowView` (GH #524): the note line shown under a
/// set's values in every state, the button that opens the editor, and the
/// editor sheet itself. Split out so the main view stays within SwiftLint's
/// file/type-length limits.
extension SetRowView {
    /// Whether this set carries a note. `self.` qualifies `set` so the body
    /// isn't parsed as a `set` accessor.
    var hasNote: Bool {
        !(self.set.notes?.isEmpty ?? true)
    }

    /// Whether the row offers note editing at all (the card wired a save handler).
    var supportsNotes: Bool { onSaveNote != nil }

    /// Italic caption with the set's note, indented to the value column.
    /// Tapping it opens the editor. Rendered in every row state.
    @ViewBuilder
    var setNoteLine: some View {
        if let notes = self.set.notes, !notes.isEmpty {
            Button {
                isEditingNote = true
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: "note.text")
                        .font(.lmCaption2)
                        .accessibilityHidden(true)
                    Text(notes)
                        .font(.lmCaption)
                        .italic()
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(LiftMarkTheme.secondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!supportsNotes)
            // Indicator width + spacing, so the note sits under the values.
            .padding(.leading, 28 + LiftMarkTheme.spacingSM)
            .accessibilityIdentifier("set-note-text")
            .accessibilityHint(supportsNotes ? "Edits the note for this set" : "")
        }
    }

    /// The current set's single reserved hint line: "Target: …" when the
    /// values differ from the plan, the note (italic) when one exists, both
    /// joined with a dot when both apply. Always laid out when a target
    /// exists so the Complete Set button never jumps (see spec: Target hint).
    @ViewBuilder
    var currentSetHintLine: some View {
        if targetHint != nil || hasNote {
            let showTarget = targetHint != nil && valuesChangedFromTarget
            hintText(showTarget: showTarget)
                .font(.lmCaption)
                .foregroundStyle(LiftMarkTheme.tertiaryLabel)
                .multilineTextAlignment(.center)
                .opacity(showTarget || hasNote ? 1 : 0)
                .accessibilityIdentifier(hasNote ? "set-note-text" : "")
        }
    }

    private func hintText(showTarget: Bool) -> Text {
        var parts: [Text] = []
        if showTarget, let target = targetHint {
            parts.append(Text(target))
        } else if let target = targetHint, !hasNote {
            // Invisible placeholder that reserves the line's height.
            parts.append(Text(target))
        }
        if let notes = self.set.notes, hasNote {
            parts.append(Text(notes).italic().foregroundColor(LiftMarkTheme.secondaryLabel))
        }
        return parts.dropFirst().reduce(parts.first ?? Text("")) { $0 + Text(" \u{00B7} ") + $1 }
    }

    /// Compact note button for the current set's action row and the inline
    /// edit form: `note.text.badge.plus` until a note exists, then `note.text`
    /// in the primary color.
    @ViewBuilder
    var setNoteButton: some View {
        if supportsNotes {
            Button {
                isEditingNote = true
            } label: {
                Image(systemName: hasNote ? "note.text" : "note.text.badge.plus")
                    .font(.lmBody)
                    .foregroundStyle(hasNote ? LiftMarkTheme.primary : LiftMarkTheme.secondaryLabel)
                    .frame(width: 44, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("set-note-button")
            .accessibilityLabel(hasNote ? "Edit note for set \(setNumber)" : "Add note to set \(setNumber)")
            .accessibilityHint("Opens a text editor for a note on this set")
        }
    }

    /// Editor sheet, reusing the workout-notes sheet with set-specific copy.
    func setNoteSheet() -> some View {
        SessionNotesSheet(
            initialNotes: self.set.notes,
            title: "Set \(setNumber) Note",
            prompt: SessionNotesSheet.setPrompt,
            identifierPrefix: "set-notes"
        ) { newNotes in
            onSaveNote?(newNotes)
        }
    }
}
