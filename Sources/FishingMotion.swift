import CoreGraphics
import Foundation

enum GrandpaPose {
    case idle, fishing, carry, throwFile
    case walking(step: Int, carryingBin: Bool)
    case placingBin(lean: Double)
}

struct FishingFrame {
    var feet: CGPoint
    var pose: GrandpaPose = .idle
    var facingLeft = false
    var line: Line?
    var file: CarriedIcon?
    var binPosition: CGPoint?
    var spell: WizardSpell.Frame?
    var lidOpen = false

    struct Line {
        let grip: CGPoint
        let middle: CGPoint
        let tip: CGPoint
        let hook: CGPoint
        let sag: CGFloat
    }

    struct CarriedIcon {
        let center: CGPoint
        let size: CGFloat
    }
}

struct EntranceAndExitMotion {
    let home: CGPoint
    let leftEdge: CGFloat

    private let walkEnd: TimeInterval = 1.25
    private let placeEnd: TimeInterval = 1.77
    private let standEnd: TimeInterval = 2.01
    let duration: TimeInterval = 2.37

    func arrivalFrame(at time: TimeInterval) -> FishingFrame {
        let stop = CGPoint(x: home.x - 24, y: home.y)
        let ground = FishingMotion.bin(at: home)
        let held = CGPoint(x: stop.x - 69, y: stop.y + 9)

        if time < walkEnd {
            let progress = ease(time / walkEnd)
            let start = leftEdge - 52
            let feet = CGPoint(x: start + (stop.x - start) * progress, y: home.y)
            let step = walkStep(progress, strides: 3)
            let bin = CGPoint(x: held.x + feet.x - stop.x, y: held.y + CGFloat(abs(step) * 2))
            return FishingFrame(feet: feet, pose: .walking(step: step, carryingBin: true), binPosition: bin)
        }
        if time < placeEnd {
            let progress = ease((time - walkEnd) / (placeEnd - walkEnd))
            let bin = CGPoint(x: held.x + (ground.x - held.x) * progress,
                              y: held.y + (ground.y - held.y) * progress)
            return FishingFrame(feet: stop, pose: .placingBin(lean: progress), facingLeft: true, binPosition: bin)
        }
        if time < standEnd {
            let progress = ease((time - placeEnd) / (standEnd - placeEnd))
            return FishingFrame(feet: stop, pose: .placingBin(lean: 1 - progress), facingLeft: true)
        }
        if time < duration {
            let progress = ease((time - standEnd) / (duration - standEnd))
            let feet = CGPoint(x: stop.x + (home.x - stop.x) * progress, y: home.y)
            return FishingFrame(feet: feet, pose: .walking(step: walkStep(progress, strides: 1), carryingBin: false))
        }
        return FishingFrame(feet: home)
    }

    func departureFrame(at time: TimeInterval) -> FishingFrame {
        var frame = arrivalFrame(at: duration - time)
        frame.facingLeft = true
        return frame
    }

    private func ease(_ progress: Double) -> Double {
        let fraction = min(1, max(0, progress))
        return fraction * fraction * (3 - 2 * fraction)
    }

    private func walkStep(_ progress: Double, strides: Double) -> Int {
        Int((2 * sin(progress * strides * 2 * .pi)).rounded())
    }
}

struct FishingMotion {
    let home: CGPoint
    let icon: CGPoint
    private let iconSize: CGFloat
    private let distance: CGFloat
    private let facesLeft: Bool
    let cast: TimeInterval = 0.41
    var bite: TimeInterval { cast + max(0.38, distance / 620) }
    var lift: TimeInterval { bite + 0.23 }
    var throwFile: TimeInterval { lift + max(0.44, distance / 470) }
    var land: TimeInterval { throwFile + 0.51 }
    var end: TimeInterval { land + 0.31 }

    static func home(in area: CGRect) -> CGPoint {
        CGPoint(x: area.minX + 124, y: area.minY + 14)
    }

    static func bin(at home: CGPoint) -> CGPoint {
        CGPoint(x: home.x - 109, y: home.y)
    }

    init(home: CGPoint, icon: CGPoint, iconSize: CGFloat = 52) {
        self.home = home
        self.icon = icon
        self.iconSize = iconSize
        distance = hypot(icon.x - home.x, icon.y - home.y)
        facesLeft = icon.x < home.x
    }

    func frame(at time: TimeInterval) -> FishingFrame {
        if time < cast {
            let progress = time / cast
            let angle = 57 + 42 * sin(.pi * progress / 2)
            return fishing(angle: angle, dangling: 13, sag: 4)
        }
        if time < bite {
            let progress = (time - cast) / (bite - cast)
            let start = rodTip(angle: 99)
            var hook = between(start, icon, progress)
            hook.y += 50 * sin(.pi * progress) * (1 - progress)
            let angle = 99 - 60 * min(1, progress * 3)
            return fishing(angle: angle, hook: hook, sag: 14 * sin(.pi * progress))
        }
        if time < lift {
            return fishing(angle: 39 - 6 * sin(.pi * (time - bite) / (lift - bite)), hook: icon, sag: 3)
        }
        let hand = CGPoint(x: home.x + (facesLeft ? -33 : 33), y: home.y + 41)
        if time < throwFile {
            let progress = (time - lift) / (throwFile - lift)
            var hook = between(icon, hand, progress)
            hook.y += 33 * sin(.pi * progress)
            var frame = fishing(angle: 39 + 31 * progress, hook: hook, sag: 1)
            frame.file = .init(center: hook, size: iconSize + (35 - iconSize) * progress)
            return frame
        }
        if time < land {
            let progress = (time - throwFile) / (land - throwFile)
            let bin = Self.bin(at: home)
            var center = between(hand, CGPoint(x: bin.x + 27, y: bin.y + 36), progress)
            center.y += 64 * sin(.pi * progress)
            return FishingFrame(feet: home, pose: .throwFile, facingLeft: true,
                                file: .init(center: center, size: 35), lidOpen: true)
        }
        return FishingFrame(feet: home, facingLeft: true, lidOpen: time < land + 0.15)
    }

    private var grip: CGPoint {
        CGPoint(x: home.x + (facesLeft ? -31 : 31), y: home.y + 38)
    }

    private func rodTip(angle: Double) -> CGPoint {
        let radians = angle * .pi / 180
        return CGPoint(x: grip.x + (facesLeft ? -78 : 78) * cos(radians),
                       y: grip.y + 78 * sin(radians))
    }

    private func fishing(angle: Double, hook: CGPoint? = nil, dangling: CGFloat = 0, sag: CGFloat) -> FishingFrame {
        let tip = rodTip(angle: angle)
        var middle = between(grip, tip, 0.55)
        middle.x += facesLeft ? -7 : 7
        let line = FishingFrame.Line(grip: grip, middle: middle, tip: tip,
                                     hook: hook ?? CGPoint(x: tip.x, y: tip.y - dangling), sag: sag)
        return FishingFrame(feet: home, pose: .fishing, facingLeft: facesLeft, line: line)
    }

    private func between(_ from: CGPoint, _ to: CGPoint, _ fraction: Double) -> CGPoint {
        CGPoint(x: from.x + (to.x - from.x) * fraction, y: from.y + (to.y - from.y) * fraction)
    }
}
