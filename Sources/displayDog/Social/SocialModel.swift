import AppKit
import Combine
import Foundation
import SwiftUI

/// Top-level model coordinating identity, friends, and visits. Created once at
/// launch and shared via @EnvironmentObject (or passed to views directly).
@MainActor
final class SocialModel: ObservableObject {
    @Published private(set) var identity: MyIdentity?
    @Published private(set) var friends: [Friend] = []
    @Published private(set) var incomingVisits: [Visit] = []
    @Published private(set) var outgoingVisits: [Visit] = []

    /// Drawable visitors (one per accepted incoming visit).
    @Published private(set) var visitorEntities: [VisitorEntity] = []

    /// Friends panel visibility. Mirrored to the window by AppDelegate.
    @Published var friendsVisible: Bool = false

    /// User-facing error from the last social operation, if any. Cleared on
    /// successful operations and when `dismissError()` is called from the UI.
    @Published var lastError: String?

    private let friendsService: FriendsService
    let visitsService: VisitsService

    private var streamTasks: [Task<Void, Never>] = []
    private var visitorTimer: Timer?
    private var visitorAnimTime: TimeInterval = 0
    private var visitorLastTick: Date = Date()

    init(friendsService: FriendsService = MockFriendsService(),
         visitsService: VisitsService = MockVisitsService()) {
        self.friendsService = friendsService
        self.visitsService = visitsService

        Task { await bootstrap() }
        startVisitorTicker()
    }

    /// Picks Firebase services if `GoogleService-Info.plist` is bundled, else
    /// returns a Mock-backed model.
    static func createDefault() -> SocialModel {
        if FirebaseConfig.configureIfPresent() {
            return SocialModel(
                friendsService: FirebaseFriendsService(),
                visitsService: FirebaseVisitsService()
            )
        } else {
            print("[Social] No GoogleService-Info.plist found, falling back to Mock mode.")
            return SocialModel()
        }
    }

    deinit {
        for task in streamTasks { task.cancel() }
        visitorTimer?.invalidate()
    }

    private func startVisitorTicker() {
        visitorLastTick = Date()
        visitorTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tickVisitors()
            }
        }
    }

    private func tickVisitors() {
        let now = Date()
        let dt = min(0.1, now.timeIntervalSince(visitorLastTick))
        visitorLastTick = now
        visitorAnimTime += dt
        let bounds = NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        for v in visitorEntities {
            v.update(dt: dt, now: visitorAnimTime, bounds: bounds)
        }
    }

    private func syncVisitorEntities() {
        let visiting = incomingVisits.filter { $0.status == .visiting }
        let liveIds = Set(visiting.map { $0.id })
        visitorEntities.removeAll(where: { !liveIds.contains($0.id) })
        let existing = Set(visitorEntities.map { $0.id })
        let bounds = NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        for v in visiting where !existing.contains(v.id) {
            visitorEntities.append(VisitorEntity(visit: v, bounds: bounds))
        }
    }

    private func bootstrap() async {
        do {
            self.identity = try await friendsService.ensureIdentity(
                preferredDisplayName: NSFullUserName()
            )
            self.friends = try await friendsService.listFriends()
        } catch {
            lastError = error.localizedDescription
        }

        let outgoing = visitsService.outgoingStream()
        let incoming = visitsService.incomingStream()
        streamTasks.append(Task { [weak self] in
            for await snap in outgoing {
                await MainActor.run { self?.outgoingVisits = snap }
            }
        })
        streamTasks.append(Task { [weak self] in
            for await snap in incoming {
                await MainActor.run {
                    self?.incomingVisits = snap
                    self?.syncVisitorEntities()
                }
            }
        })
    }

    // MARK: - Friends

    func addFriend(byCode rawCode: String) async {
        do {
            _ = try await friendsService.addFriend(byCode: rawCode)
            friends = try await friendsService.listFriends()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    func removeFriend(uid: String) async {
        do {
            try await friendsService.removeFriend(uid: uid)
            friends = try await friendsService.listFriends()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func updateDisplayName(_ name: String) async {
        do {
            try await friendsService.updateDisplayName(name)
            if var id = identity { id.displayName = name; identity = id }
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Visits

    /// Sends `dog` to `friend`. Recipient sees it as a pending visit.
    func sendDog(_ dog: DogEntity, toFriend friend: Friend) async {
        guard let id = identity else { return }
        let snapshot = DogSnapshot(
            dogId: dog.id,
            breedId: dog.breedId,
            name: dog.name,
            personalSeconds: dog.personalSeconds,
            adoptedAt: dog.adoptedAt
        )
        do {
            _ = try await visitsService.sendDog(
                toFriend: friend,
                dog: snapshot,
                fromDisplayName: id.displayName
            )
        } catch {
            lastError = error.localizedDescription
        }
    }

    func recall(visit: Visit) async {
        do { try await visitsService.recall(visitId: visit.id) }
        catch { lastError = error.localizedDescription }
    }

    func accept(visit: Visit) async {
        do { try await visitsService.acceptIncoming(visitId: visit.id) }
        catch { lastError = error.localizedDescription }
    }

    func decline(visit: Visit) async {
        do { try await visitsService.declineIncoming(visitId: visit.id) }
        catch { lastError = error.localizedDescription }
    }

    func sendBack(visit: Visit) async {
        do { try await visitsService.sendBack(visitId: visit.id) }
        catch { lastError = error.localizedDescription }
    }

    func dismissError() { lastError = nil }

    // MARK: - Debug / Mock helpers

    /// True when running against the in-memory Mock implementation. Used by
    /// the Friends panel to surface a "simulate incoming" button for QA.
    var isMockMode: Bool { visitsService is MockVisitsService }

    /// Inject a fake pending incoming visit so the receive/accept/recall flow
    /// can be exercised without a real peer. No-op when not in Mock mode.
    func debugSimulateIncomingVisit() {
        guard let mock = visitsService as? MockVisitsService else { return }
        guard let breed = DogResources.manifest.breeds.randomElement() else { return }
        let snapshot = DogSnapshot(
            dogId: UUID(),
            breedId: breed.id,
            name: DOG_NAMES.randomElement() ?? "테스트",
            personalSeconds: Double.random(in: 0...3600),
            adoptedAt: Date()
        )
        let visit = Visit(
            id: UUID(),
            fromUid: "mock-friend",
            fromDisplayName: "테스트친구",
            toUid: identity?.uid ?? "self",
            dog: snapshot,
            status: .pending,
            sentAt: Date(),
            respondedAt: nil
        )
        mock.simulateIncomingVisit(visit)
    }

    // MARK: - Convenience views over state

    /// Visits originating from me that are still alive (pending or visiting).
    var activeOutgoing: [Visit] {
        outgoingVisits.filter { $0.status == .pending || $0.status == .visiting }
    }

    /// Incoming visits awaiting my acceptance.
    var pendingIncoming: [Visit] {
        incomingVisits.filter { $0.status == .pending }
    }

    /// Incoming visits I've accepted — these animate on my screen.
    var visitingIncoming: [Visit] {
        incomingVisits.filter { $0.status == .visiting }
    }

    /// The active outgoing visit for `dogId`, if any. Used by the dex to mark
    /// the dog as away.
    func activeVisit(forDogId dogId: UUID) -> Visit? {
        activeOutgoing.first(where: { $0.dog.dogId == dogId })
    }
}
