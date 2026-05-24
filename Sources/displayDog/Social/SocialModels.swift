import Foundation

/// The local user's identity in the Social system. Allocated once on first launch
/// (Firebase will assign `uid` on anonymous sign-in; in the Mock implementation
/// it is generated locally).
struct MyIdentity: Codable, Equatable {
    let uid: String
    let friendCode: String
    var displayName: String
}

/// An accepted friendship — the other side has the symmetric record.
struct Friend: Codable, Identifiable, Hashable {
    let uid: String
    let friendCode: String
    var displayName: String
    let addedAt: Date

    var id: String { uid }
}

/// Lifecycle of a single visit.
enum VisitStatus: String, Codable {
    /// Sent to the recipient, awaiting their acceptance.
    case pending
    /// Recipient accepted — the dog is currently at their screen.
    case visiting
    /// Recipient declined the visit.
    case declined
    /// Sender pulled the dog back, or recipient sent it home.
    case recalled
}

/// A denormalized snapshot of the dog at the moment the visit was initiated.
/// Carries everything the recipient needs to render the dog without having to
/// look up the sender's collection.
struct DogSnapshot: Codable, Hashable {
    /// The dog's stable ID in the sender's collection. Used by the sender to
    /// re-attach state when the visit ends.
    let dogId: UUID
    let breedId: String
    let name: String
    let personalSeconds: Double
    let adoptedAt: Date
}

/// A single dog visit (mine → friend's screen, or friend's → my screen).
struct Visit: Codable, Identifiable, Hashable {
    let id: UUID
    let fromUid: String
    let fromDisplayName: String
    let toUid: String
    let dog: DogSnapshot
    var status: VisitStatus
    let sentAt: Date
    var respondedAt: Date?
}

/// Helper for generating the 6-character friend code shown to other users.
enum FriendCode {
    private static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    /// 6-character code from an unambiguous alphabet (no 0/O/1/I).
    static func generate() -> String {
        String((0..<6).map { _ in alphabet.randomElement()! })
    }

    /// True if `s` looks like a valid friend code (case-insensitive).
    static func isValid(_ s: String) -> Bool {
        let normalized = s.uppercased()
        guard normalized.count == 6 else { return false }
        return normalized.allSatisfy { alphabet.contains($0) }
    }
}
