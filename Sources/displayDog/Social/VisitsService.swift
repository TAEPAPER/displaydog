import Foundation

/// Abstracts visit persistence + delivery between the local user and friends.
/// `incomingStream` and `outgoingStream` push the current visit set whenever
/// it changes so the UI can render live state.
protocol VisitsService: AnyObject {
    /// Outgoing visits (my dogs at friends' screens) for the local user.
    func listOutgoing() async throws -> [Visit]
    /// Incoming visits (friends' dogs at my screen) for the local user.
    func listIncoming() async throws -> [Visit]

    /// Continuous stream of outgoing visit snapshots. New element emitted on
    /// every change.
    func outgoingStream() -> AsyncStream<[Visit]>
    /// Continuous stream of incoming visit snapshots.
    func incomingStream() -> AsyncStream<[Visit]>

    /// Initiates a visit. Recipient receives it in `.pending` state.
    @discardableResult
    func sendDog(toFriend friend: Friend, dog: DogSnapshot, fromDisplayName: String) async throws -> Visit

    /// Sender pulls the dog back, regardless of current status.
    func recall(visitId: UUID) async throws

    /// Recipient accepts a pending visit — status becomes `.visiting`.
    func acceptIncoming(visitId: UUID) async throws

    /// Recipient declines a pending visit.
    func declineIncoming(visitId: UUID) async throws

    /// Recipient sends a visiting dog back to its owner.
    func sendBack(visitId: UUID) async throws
}

/// Local-only visits service. Stores visits in UserDefaults and emits change
/// notifications via two AsyncStreams.
///
/// In Mock mode the "remote side" does not exist, so this service models only
/// the local user's perspective. To exercise the incoming flow without a real
/// peer, call `simulateIncomingVisit(...)`.
final class MockVisitsService: VisitsService {
    private let outgoingKey = "social.mock.visits.outgoing"
    private let incomingKey = "social.mock.visits.incoming"

    private var outgoingContinuations: [UUID: AsyncStream<[Visit]>.Continuation] = [:]
    private var incomingContinuations: [UUID: AsyncStream<[Visit]>.Continuation] = [:]

    func listOutgoing() async throws -> [Visit] { load(outgoingKey) }
    func listIncoming() async throws -> [Visit] { load(incomingKey) }

    func outgoingStream() -> AsyncStream<[Visit]> {
        AsyncStream { continuation in
            let token = UUID()
            self.outgoingContinuations[token] = continuation
            continuation.onTermination = { [weak self] _ in
                self?.outgoingContinuations.removeValue(forKey: token)
            }
            continuation.yield(self.load(self.outgoingKey))
        }
    }

    func incomingStream() -> AsyncStream<[Visit]> {
        AsyncStream { continuation in
            let token = UUID()
            self.incomingContinuations[token] = continuation
            continuation.onTermination = { [weak self] _ in
                self?.incomingContinuations.removeValue(forKey: token)
            }
            continuation.yield(self.load(self.incomingKey))
        }
    }

    @discardableResult
    func sendDog(toFriend friend: Friend, dog: DogSnapshot, fromDisplayName: String) async throws -> Visit {
        let visit = Visit(
            id: UUID(),
            fromUid: "self",
            fromDisplayName: fromDisplayName,
            toUid: friend.uid,
            dog: dog,
            status: .pending,
            sentAt: Date(),
            respondedAt: nil
        )
        var current = load(outgoingKey)
        current.append(visit)
        save(outgoingKey, current)
        return visit
    }

    func recall(visitId: UUID) async throws {
        mutateOutgoing { list in
            if let i = list.firstIndex(where: { $0.id == visitId }) {
                list[i].status = .recalled
                list[i].respondedAt = Date()
            }
        }
    }

    func acceptIncoming(visitId: UUID) async throws {
        mutateIncoming { list in
            if let i = list.firstIndex(where: { $0.id == visitId }) {
                list[i].status = .visiting
                list[i].respondedAt = Date()
            }
        }
    }

    func declineIncoming(visitId: UUID) async throws {
        mutateIncoming { list in
            if let i = list.firstIndex(where: { $0.id == visitId }) {
                list[i].status = .declined
                list[i].respondedAt = Date()
            }
        }
    }

    func sendBack(visitId: UUID) async throws {
        mutateIncoming { list in
            if let i = list.firstIndex(where: { $0.id == visitId }) {
                list[i].status = .recalled
                list[i].respondedAt = Date()
            }
        }
    }

    /// Test hook: drop a fake pending visit into the incoming list so UI flows
    /// can be exercised without a real peer.
    func simulateIncomingVisit(_ visit: Visit) {
        var current = load(incomingKey)
        current.append(visit)
        save(incomingKey, current)
    }

    // MARK: - Storage

    private func load(_ key: String) -> [Visit] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let arr = try? JSONDecoder().decode([Visit].self, from: data) else { return [] }
        return arr
    }

    private func save(_ key: String, _ visits: [Visit]) {
        if let data = try? JSONEncoder().encode(visits) {
            UserDefaults.standard.set(data, forKey: key)
        }
        if key == outgoingKey {
            for c in outgoingContinuations.values { c.yield(visits) }
        } else {
            for c in incomingContinuations.values { c.yield(visits) }
        }
    }

    private func mutateOutgoing(_ block: (inout [Visit]) -> Void) {
        var list = load(outgoingKey)
        block(&list)
        save(outgoingKey, list)
    }

    private func mutateIncoming(_ block: (inout [Visit]) -> Void) {
        var list = load(incomingKey)
        block(&list)
        save(incomingKey, list)
    }
}
