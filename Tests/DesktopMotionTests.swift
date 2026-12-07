import CoreGraphics

@main
struct DesktopMotionTests {
    static func main() {
        let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
        precondition(FinderDesktop.screenPoint(CGPoint(x: 910, y: 155), primaryFrame: main) == CGPoint(x: 910, y: 745))
        precondition(FinderDesktop.screenPoint(CGPoint(x: -220, y: -90), primaryFrame: main) == CGPoint(x: -220, y: 990))

        let area = CGRect(x: 0, y: 0, width: 1440, height: 860)
        let home = CGPoint(x: 200, y: 15)
        let icon = CGPoint(x: 1090, y: 690)
        let motion = FishingMotion(home: home, icon: icon)
        for frame in 0...90 {
            precondition(motion.frame(at: motion.end * Double(frame) / 90).feet == home)
        }
        precondition(motion.frame(at: motion.cast).line?.hook != icon)
        precondition(motion.frame(at: motion.bite).line?.hook == icon)
        precondition(motion.frame(at: motion.bite).file == nil)
        precondition(motion.frame(at: motion.lift).file?.center == icon)
        let pulling = motion.frame(at: (motion.lift + motion.throwFile) / 2)
        precondition(pulling.file?.center == pulling.line?.hook)
        precondition(pulling.file?.center != icon)
        precondition(motion.frame(at: motion.throwFile).line == nil)
        precondition(motion.frame(at: motion.land).file == nil)
        precondition(motion.frame(at: motion.land).lidOpen)
        precondition(!motion.frame(at: motion.end).lidOpen)

        let left = FishingMotion(home: home, icon: CGPoint(x: area.minX + 30, y: area.midY))
        precondition(left.frame(at: left.bite).facingLeft)
        precondition(left.frame(at: left.bite).line?.hook == left.icon)
        let spell = WizardSpell(feet: home, target: icon)
        precondition(spell.frame(at: spell.release).spark == spell.tip)
        let before = spell.frame(at: spell.impact - 0.001)
        precondition(!before.hit && before.spark != icon)
        let hit = spell.frame(at: spell.impact)
        precondition(hit.hit && hit.spark == icon)
        precondition(spell.frame(at: spell.end).radius == 0)
        checkArrival(home: FishingMotion.home(in: area), leftEdge: area.minX)
        let areaWithLeftDock = CGRect(x: 80, y: 0, width: area.width - 80, height: area.height)
        checkArrival(home: FishingMotion.home(in: areaWithLeftDock), leftEdge: area.minX)
        checkDeparture(home: FishingMotion.home(in: area), leftEdge: area.minX)
        checkDeparture(home: FishingMotion.home(in: areaWithLeftDock), leftEdge: area.minX)
        print("Desktop coordinates, arrival, fishing and departure checks passed")
    }

    private static func checkArrival(home: CGPoint, leftEdge: CGFloat) {
        let ground = FishingMotion.bin(at: home)
        let motion = EntranceAndExitMotion(home: home, leftEdge: leftEdge)
        let frames = (0...120).map { motion.arrivalFrame(at: motion.duration * Double($0) / 120) }
        func bin(in frame: FishingFrame) -> CGPoint { frame.binPosition ?? ground }

        let first = frames[0]
        precondition(first.feet.x + 48 <= leftEdge && bin(in: first).x + 54 <= leftEdge)
        precondition(frames.contains { $0.feet.x > leftEdge && bin(in: $0).y > ground.y })
        precondition(zip(frames, frames.dropFirst()).contains { previous, next in
            previous.feet == next.feet && bin(in: previous).y > bin(in: next).y
        })
        let placed = frames.firstIndex { bin(in: $0) == ground }!
        precondition(frames[placed].feet.x < home.x)
        precondition(frames[placed...].allSatisfy { bin(in: $0) == ground })
        precondition(frames.last?.feet == home)
    }

    private static func checkDeparture(home: CGPoint, leftEdge: CGFloat) {
        let ground = FishingMotion.bin(at: home)
        let motion = EntranceAndExitMotion(home: home, leftEdge: leftEdge)
        let frames = (0...120).map { motion.departureFrame(at: motion.duration * Double($0) / 120) }
        func bin(in frame: FishingFrame) -> CGPoint { frame.binPosition ?? ground }

        precondition(frames[0].feet == home && bin(in: frames[0]) == ground)
        precondition(frames.allSatisfy(\.facingLeft))
        precondition(zip(frames, frames.dropFirst()).contains { previous, next in
            previous.feet == next.feet && bin(in: previous).y < bin(in: next).y
        })
        precondition(frames.contains { frame in
            guard case .walking(_, true) = frame.pose else { return false }
            return frame.feet.x > leftEdge && bin(in: frame).y > ground.y
        })
        let last = frames[120]
        precondition(last.feet.x + 48 <= leftEdge && bin(in: last).x + 54 <= leftEdge)
    }
}
