import Foundation

/// Who made an exercise, workout, routine or program.
public enum Creator: String, Codable, CaseIterable, Sendable {
    case flex, user
}

/// FLEX has no server, so sharing means sending a file to someone.
public enum Visibility: String, Codable, CaseIterable, Sendable {
    case onlyMe = "private"
    case shareable
}
