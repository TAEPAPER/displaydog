import Foundation

/// Abstracts the friend store so the UI can run against either an in-memory
/// Mock (for development / when offline) or the future Firestore-backed
/// implementation.
protocol FriendsService: AnyObject {
    /// Returns the local user's identity, creating one on first call.
    func ensureIdentity(preferredDisplayName: String) async throws -> MyIdentity

    /// Update the local user's display name (visible to friends who add me).
    func updateDisplayName(_ name: String) async throws

    func listFriends() async throws -> [Friend]

    /// Adds a friend by their 6-character code. Throws if the code is malformed,
    /// matches the caller's own code, or refers to an unknown user (Firebase only).
    @discardableResult
    func addFriend(byCode code: String) async throws -> Friend

    func removeFriend(uid: String) async throws
}

enum FriendsServiceError: LocalizedError {
    case invalidCode
    case ownCode
    case alreadyFriend
    case notFound

    var errorDescription: String? {
        switch self {
        case .invalidCode: return "친구 코드 형식이 올바르지 않습니다 (6자리)."
        case .ownCode:     return "본인 코드는 추가할 수 없습니다."
        case .alreadyFriend: return "이미 친구 목록에 있습니다."
        case .notFound:    return "해당 코드의 사용자를 찾을 수 없습니다."
        }
    }
}

/// Local-only friends service. Persists to UserDefaults. Since there is no
/// server-side directory in Mock mode, adding a friend by code simply creates
/// a placeholder friend record so the UI can be exercised end-to-end.
final class MockFriendsService: FriendsService {
    private let identityKey = "social.mock.identity"
    private let friendsKey  = "social.mock.friends"

    func ensureIdentity(preferredDisplayName: String) async throws -> MyIdentity {
        if let data = UserDefaults.standard.data(forKey: identityKey),
           let id = try? JSONDecoder().decode(MyIdentity.self, from: data) {
            return id
        }
        let id = MyIdentity(
            uid: UUID().uuidString,
            friendCode: FriendCode.generate(),
            displayName: preferredDisplayName
        )
        if let data = try? JSONEncoder().encode(id) {
            UserDefaults.standard.set(data, forKey: identityKey)
        }
        return id
    }

    func updateDisplayName(_ name: String) async throws {
        guard let data = UserDefaults.standard.data(forKey: identityKey),
              var id = try? JSONDecoder().decode(MyIdentity.self, from: data) else { return }
        id.displayName = name
        if let encoded = try? JSONEncoder().encode(id) {
            UserDefaults.standard.set(encoded, forKey: identityKey)
        }
    }

    func listFriends() async throws -> [Friend] {
        guard let data = UserDefaults.standard.data(forKey: friendsKey),
              let arr = try? JSONDecoder().decode([Friend].self, from: data) else { return [] }
        return arr
    }

    @discardableResult
    func addFriend(byCode code: String) async throws -> Friend {
        let trimmed = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard FriendCode.isValid(trimmed) else { throw FriendsServiceError.invalidCode }

        let me = try await ensureIdentity(preferredDisplayName: NSFullUserName())
        guard trimmed != me.friendCode else { throw FriendsServiceError.ownCode }

        var current = try await listFriends()
        if current.contains(where: { $0.friendCode == trimmed }) {
            throw FriendsServiceError.alreadyFriend
        }
        let friend = Friend(
            uid: "mock-\(trimmed)",
            friendCode: trimmed,
            displayName: "친구 \(trimmed)",
            addedAt: Date()
        )
        current.append(friend)
        if let data = try? JSONEncoder().encode(current) {
            UserDefaults.standard.set(data, forKey: friendsKey)
        }
        return friend
    }

    func removeFriend(uid: String) async throws {
        var current = try await listFriends()
        current.removeAll(where: { $0.uid == uid })
        if let data = try? JSONEncoder().encode(current) {
            UserDefaults.standard.set(data, forKey: friendsKey)
        }
    }
}
