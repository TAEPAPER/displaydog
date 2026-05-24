import FirebaseAuth
import FirebaseFirestore
import Foundation

/// Real Firestore-backed friends service. Anonymous sign-in is performed on
/// first `ensureIdentity` call. The friend code is generated once and indexed
/// in `friendCodes/{code}` so adding by code is a single lookup.
final class FirebaseFriendsService: FriendsService {
    private let db = Firestore.firestore()
    private var cachedIdentity: MyIdentity?

    func ensureIdentity(preferredDisplayName: String) async throws -> MyIdentity {
        if let cached = cachedIdentity { return cached }

        let user: User
        if let current = Auth.auth().currentUser {
            user = current
        } else {
            let result = try await Auth.auth().signInAnonymously()
            user = result.user
        }

        let userRef = db.collection("users").document(user.uid)
        let snapshot = try await userRef.getDocument()

        if let data = snapshot.data(),
           let code = data["friendCode"] as? String,
           let name = data["displayName"] as? String {
            let id = MyIdentity(uid: user.uid, friendCode: code, displayName: name)
            cachedIdentity = id
            return id
        }

        // First run for this auth uid — allocate a unique code.
        var code = FriendCode.generate()
        for _ in 0..<8 {
            let codeSnap = try await db.collection("friendCodes").document(code).getDocument()
            if !codeSnap.exists { break }
            code = FriendCode.generate()
        }

        try await db.collection("friendCodes").document(code).setData([
            "uid": user.uid,
        ])
        try await userRef.setData([
            "displayName": preferredDisplayName,
            "friendCode": code,
            "createdAt": FieldValue.serverTimestamp(),
            "lastSeen": FieldValue.serverTimestamp(),
        ])

        let id = MyIdentity(uid: user.uid, friendCode: code, displayName: preferredDisplayName)
        cachedIdentity = id
        return id
    }

    func updateDisplayName(_ name: String) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        try await db.collection("users").document(uid).updateData([
            "displayName": name,
            "lastSeen": FieldValue.serverTimestamp(),
        ])
        cachedIdentity?.displayName = name
    }

    func listFriends() async throws -> [Friend] {
        guard let uid = Auth.auth().currentUser?.uid else { return [] }
        let snap = try await db.collection("users").document(uid)
            .collection("friends").getDocuments()
        return snap.documents.compactMap(Self.decode)
    }

    @discardableResult
    func addFriend(byCode rawCode: String) async throws -> Friend {
        let code = rawCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard FriendCode.isValid(code) else { throw FriendsServiceError.invalidCode }

        let me = try await ensureIdentity(preferredDisplayName: NSFullUserName())
        guard code != me.friendCode else { throw FriendsServiceError.ownCode }

        let codeSnap = try await db.collection("friendCodes").document(code).getDocument()
        guard let friendUid = codeSnap.data()?["uid"] as? String else {
            throw FriendsServiceError.notFound
        }

        let friendName = try await loadDisplayName(uid: friendUid) ?? "친구 \(code)"

        let myFriendsRef = db.collection("users").document(me.uid)
            .collection("friends").document(friendUid)
        let existing = try await myFriendsRef.getDocument()
        if existing.exists { throw FriendsServiceError.alreadyFriend }

        try await myFriendsRef.setData([
            "friendCode": code,
            "displayName": friendName,
            "addedAt": FieldValue.serverTimestamp(),
        ])
        return Friend(uid: friendUid, friendCode: code, displayName: friendName, addedAt: Date())
    }

    func removeFriend(uid: String) async throws {
        guard let me = Auth.auth().currentUser?.uid else { return }
        try await db.collection("users").document(me)
            .collection("friends").document(uid).delete()
    }

    private func loadDisplayName(uid: String) async throws -> String? {
        let snap = try await db.collection("users").document(uid).getDocument()
        return snap.data()?["displayName"] as? String
    }

    private static func decode(_ doc: QueryDocumentSnapshot) -> Friend? {
        let data = doc.data()
        guard let code = data["friendCode"] as? String,
              let name = data["displayName"] as? String else { return nil }
        let addedAt = (data["addedAt"] as? Timestamp)?.dateValue() ?? Date()
        return Friend(uid: doc.documentID, friendCode: code, displayName: name, addedAt: addedAt)
    }
}
