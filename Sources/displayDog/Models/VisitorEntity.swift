import Foundation
import SwiftUI

/// A friend's dog visiting the local screen. Mirrors DogEntity's wandering
/// motion but holds no owner-side state — `visit.dog` carries everything we
/// need for rendering.
final class VisitorEntity: Identifiable, ObservableObject {
    let id: UUID
    let visit: Visit

    @Published var position: CGPoint
    @Published var facingRight: Bool
    var velocity: CGFloat
    private var pauseUntil: TimeInterval = 0

    init(visit: Visit, bounds: CGRect) {
        self.id = visit.id
        self.visit = visit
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

    func currentStage() -> GrowthStage {
        DogResources.stage(forSeconds: visit.dog.personalSeconds)
    }

    func update(dt: Double, now: TimeInterval, bounds: CGRect) {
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
