import CoreGraphics
import Foundation

struct WizardSpell {
    let feet: CGPoint
    let target: CGPoint

    var hand: CGPoint { CGPoint(x: feet.x + 24, y: feet.y + 44) }
    var tip: CGPoint {
        let dx = target.x - hand.x
        let dy = target.y - hand.y
        let length = max(1, hypot(dx, dy))
        return CGPoint(x: hand.x + 32 * dx / length, y: hand.y + 32 * dy / length)
    }

    let release = 0.35
    var impact: TimeInterval { release + max(0.35, hypot(target.x - tip.x, target.y - tip.y) / 950) }
    var end: TimeInterval { impact + 0.4 }

    struct Frame {
        let hand: CGPoint
        let tip: CGPoint
        let spark: CGPoint
        let hit: Bool
        let radius: CGFloat
    }

    func frame(at time: TimeInterval) -> Frame {
        let hit = time >= impact
        let fraction = max(0, min(1, (time - release) / (impact - release)))
        let spark = hit ? target : CGPoint(x: tip.x + (target.x - tip.x) * fraction,
                                          y: tip.y + (target.y - tip.y) * fraction)
        let radius = hit ? 20 * max(0, 1 - (time - impact) / (end - impact))
                         : 3 + 6 * min(1, max(0, time / release))
        return Frame(hand: hand, tip: tip, spark: spark, hit: hit, radius: radius)
    }
}
