import Foundation

/// A note from a finished workout that holds the words the user looks for (M13).
public struct NoteMatch: Hashable, Identifiable, Sendable {
    /// The workout, exercise or set that has the note.
    public var id: UUID
    public var sessionId: UUID
    public var sessionName: String
    public var day: LocalDay
    /// Nil when the note is about the whole workout.
    public var exerciseName: String?
    /// The note, or the part around the first word found when it is long.
    public var text: String

    public init(id: UUID, sessionId: UUID, sessionName: String, day: LocalDay, exerciseName: String? = nil, note: String, search: String) {
        (self.id, self.sessionId, self.sessionName, self.day, self.exerciseName) = (id, sessionId, sessionName, day, exerciseName)
        text = Self.excerpt(of: note, around: search)
    }

    /// Up to 160 characters, starting shortly before the first word found.
    static func excerpt(of note: String, around search: String) -> String {
        let note = note.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard note.count > 160 else { return note }
        let found = search.split(whereSeparator: \.isWhitespace)
            .compactMap { note.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive])?.lowerBound }.min() ?? note.startIndex
        var start = note.index(found, offsetBy: -40, limitedBy: note.startIndex) ?? note.startIndex
        // Begin with a whole word.
        if start > note.startIndex, let space = note[start..<found].firstIndex(of: " ") { start = note.index(after: space) }
        let end = note.index(start, offsetBy: 160, limitedBy: note.endIndex) ?? note.endIndex
        return (start > note.startIndex ? "…" : "") + note[start..<end] + (end < note.endIndex ? "…" : "")
    }
}
