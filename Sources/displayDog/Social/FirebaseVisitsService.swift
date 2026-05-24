import FirebaseAuth
import FirebaseFirestore
import Foundation

/// Real Firestore-backed visits service.
///
/// Schema: `visits/{visitId}` documents with `fromUid` / `toUid` / status fields.
/// Two streams listen on `whereField("fromUid", isEqualTo: me)` and
/// `whereField("toUid", isEqualTo: me)` respectively and push decoded `[Visit]`
/// snapshots on every server change.
final class FirebaseVisitsService: VisitsService {
    private let db = Firestore.firestore()

    func listOutgoing() async throws -> [Visit] {
        guard let uid = Auth.auth().currentUser?.uid else { return [] }
        let snap = try await db.collection("visits")
            .whereField("fromUid", isEqualTo: uid).getDocuments()
        return snap.documents.compactMap(Self.decode)
    }

    func listIncoming() async throws -> [Visit] {
        guard let uid = Auth.auth().currentUser?.uid else { return [] }
        let snap = try await db.collection("visits")
            .whereField("toUid", isEqualTo: uid).getDocuments()
        return snap.documents.compactMap(Self.decode)
    }

    func outgoingStream() -> AsyncStream<[Visit]> {
        stream(field: "fromUid")
    }

    func incomingStream() -> AsyncStream<[Visit]> {
        stream(field: "toUid")
    }

    private func stream(field: String) -> AsyncStream<[Visit]> {
        AsyncStream { continuation in
            guard let uid = Auth.auth().currentUser?.uid else {
                continuation.yield([])
                continuation.finish()
                return
            }
            let listener = db.collection("visits")
                .whereField(field, isEqualTo: uid)
                .addSnapshotListener { snap, error in
                    if let error = error {
                        print("[Social] visits listener error (\(field)): \(error)")
                        return
                    }
                    let visits = snap?.documents.compactMap(Self.decode) ?? []
                    continuation.yield(visits)
                }
            continuation.onTermination = { _ in
                listener.remove()
            }
        }
    }

    @discardableResult
    func sendDog(toFriend friend: Friend, dog: DogSnapshot, fromDisplayName: String) async throws -> Visit {
        guard let me = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "FirebaseVisits", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "로그인되어 있지 않습니다."])
        }
        let visit = Visit(
            id: UUID(),
            fromUid: me,
            fromDisplayName: fromDisplayName,
            toUid: friend.uid,
            dog: dog,
            status: .pending,
            sentAt: Date(),
            respondedAt: nil
        )
        try await db.collection("visits").document(visit.id.uuidString)
            .setData(Self.encode(visit))
        return visit
    }

    func recall(visitId: UUID) async throws {
        try await updateStatus(visitId: visitId, to: .recalled)
    }
    func acceptIncoming(visitId: UUID) async throws {
        try await updateStatus(visitId: visitId, to: .visiting)
    }
    func declineIncoming(visitId: UUID) async throws {
        try await updateStatus(visitId: visitId, to: .declined)
    }
    func sendBack(visitId: UUID) async throws {
        try await updateStatus(visitId: visitId, to: .recalled)
    }

    private func updateStatus(visitId: UUID, to status: VisitStatus) async throws {
        try await db.collection("visits").document(visitId.uuidString).updateData([
            "status": status.rawValue,
            "respondedAt": FieldValue.serverTimestamp(),
        ])
    }

    // MARK: - Codec

    private static func encode(_ visit: Visit) -> [String: Any] {
        let dog: [String: Any] = [
            "dogId": visit.dog.dogId.uuidString,
            "breedId": visit.dog.breedId,
            "name": visit.dog.name,
            "personalSeconds": visit.dog.personalSeconds,
            "adoptedAt": Timestamp(date: visit.dog.adoptedAt),
        ]
        var data: [String: Any] = [
            "fromUid": visit.fromUid,
            "fromDisplayName": visit.fromDisplayName,
            "toUid": visit.toUid,
            "dog": dog,
            "status": visit.status.rawValue,
            "sentAt": Timestamp(date: visit.sentAt),
        ]
        if let r = visit.respondedAt {
            data["respondedAt"] = Timestamp(date: r)
        }
        return data
    }

    private static func decode(_ doc: QueryDocumentSnapshot) -> Visit? {
        let data = doc.data()
        guard let fromUid = data["fromUid"] as? String,
              let fromDisplayName = data["fromDisplayName"] as? String,
              let toUid = data["toUid"] as? String,
              let dogMap = data["dog"] as? [String: Any],
              let dogIdStr = dogMap["dogId"] as? String,
              let dogId = UUID(uuidString: dogIdStr),
              let breedId = dogMap["breedId"] as? String,
              let name = dogMap["name"] as? String,
              let statusStr = data["status"] as? String,
              let status = VisitStatus(rawValue: statusStr),
              let visitId = UUID(uuidString: doc.documentID)
        else { return nil }
        let personalSeconds = (dogMap["personalSeconds"] as? Double)
            ?? Double(dogMap["personalSeconds"] as? Int ?? 0)
        let adoptedAt = (dogMap["adoptedAt"] as? Timestamp)?.dateValue() ?? Date()
        let sentAt = (data["sentAt"] as? Timestamp)?.dateValue() ?? Date()
        let respondedAt = (data["respondedAt"] as? Timestamp)?.dateValue()

        return Visit(
            id: visitId,
            fromUid: fromUid,
            fromDisplayName: fromDisplayName,
            toUid: toUid,
            dog: DogSnapshot(dogId: dogId, breedId: breedId, name: name,
                             personalSeconds: personalSeconds, adoptedAt: adoptedAt),
            status: status,
            sentAt: sentAt,
            respondedAt: respondedAt
        )
    }
}
