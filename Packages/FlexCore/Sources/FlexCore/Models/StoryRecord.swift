import Foundation

/// The picture of a workout that the user shared, kept for the month in Logs (C16).
/// Each workout has one: a new picture takes the place of the old one.
public struct StoryRecord: Codable, Equatable, Identifiable, Sendable {
    /// The workout it belongs to.
    public var id: UUID
    public var date: Date
    /// A small JPEG for the calendar.
    public var thumbnail: Data
    public var picture: Data

    public init(id: UUID, date: Date, thumbnail: Data, picture: Data) {
        self.id = id
        self.date = date
        self.thumbnail = thumbnail
        self.picture = picture
    }
}
