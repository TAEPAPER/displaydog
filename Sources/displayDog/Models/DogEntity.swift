import Foundation
import SwiftUI

struct DogState: Codable {
    var id: UUID
    var breedId: String
    var name: String
    var adoptedAt: Date
    var personalSeconds: Double
    var visible: Bool
}

final class DogEntity: Identifiable, ObservableObject {
    let id: UUID
    let breedId: String
    let adoptedAt: Date
    @Published var name: String
    @Published var personalSeconds: Double
    @Published var visible: Bool

    @Published var position: CGPoint
    @Published var facingRight: Bool
    var velocity: CGFloat
    private var pauseUntil: TimeInterval = 0

    init(breed: Breed, name: String, bounds: CGRect) {
        self.id = UUID()
        self.breedId = breed.id
        self.name = name
        self.adoptedAt = Date()
        self.personalSeconds = 0
        self.visible = true
        let dir: CGFloat = Bool.random() ? 1 : -1
        let speed = CGFloat.random(in: 22...45)
        self.velocity = dir * speed
        self.facingRight = dir > 0
        let baseline = bounds.height - dockBottomInset() - DOG_DISPLAY_SIZE * 0.453 - BASELINE_PADDING
        self.position = CGPoint(
            x: CGFloat.random(in: 100..<max(101, bounds.width - 100)),
            y: baseline
        )
    }

    init(state: DogState, bounds: CGRect) {
        self.id = state.id
        self.breedId = state.breedId
        self.name = state.name
        self.adoptedAt = state.adoptedAt
        self.personalSeconds = state.personalSeconds
        self.visible = state.visible
        let dir: CGFloat = Bool.random() ? 1 : -1
        let speed = CGFloat.random(in: 22...45)
        self.velocity = dir * speed
        self.facingRight = dir > 0
        let baseline = bounds.height - dockBottomInset() - DOG_DISPLAY_SIZE * 0.453 - BASELINE_PADDING
        self.position = CGPoint(
            x: CGFloat.random(in: 100..<max(101, bounds.width - 100)),
            y: baseline
        )
    }

    func toState() -> DogState {
        DogState(id: id, breedId: breedId, name: name,
                 adoptedAt: adoptedAt, personalSeconds: personalSeconds, visible: visible)
    }

    func currentStage() -> GrowthStage {
        DogResources.stage(forSeconds: personalSeconds)
    }

    func update(dt: Double, now: TimeInterval, bounds: CGRect,
                isPlaying: Bool, isSelected: Bool) {
        if isPlaying && isSelected {
            personalSeconds += dt
        }

        let baseline = bounds.height - dockBottomInset() - DOG_DISPLAY_SIZE * 0.453 - BASELINE_PADDING

        if now < pauseUntil {
            position.y = baseline
            return
        }
        if Double.random(in: 0..<1) < 0.0025 {
            pauseUntil = now + Double.random(in: 0.6...2.2)
            return
        }

        var newX = position.x + velocity * CGFloat(dt)
        let margin: CGFloat = 60
        if newX < margin {
            newX = margin
            velocity = abs(velocity)
        }
        if newX > bounds.width - margin {
            newX = bounds.width - margin
            velocity = -abs(velocity)
        }
        if Double.random(in: 0..<1) < 0.0015 {
            velocity = -velocity
        }
        facingRight = velocity > 0
        position = CGPoint(x: newX, y: baseline)
    }
}
