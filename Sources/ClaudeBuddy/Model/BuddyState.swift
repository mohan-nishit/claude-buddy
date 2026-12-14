/// What a session (and the buddy as a whole) is doing. Raw values are urgency: higher wins.
enum BuddyState: Int, Comparable, CaseIterable, Codable {
    case idle = 0
    case working
    case finished
    case attention

    static func < (lhs: BuddyState, rhs: BuddyState) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Finished and attention both mean "waiting on you".
    var isWaiting: Bool { self >= .finished }
}
