import AppKit

enum WizardArt {
    // Each cell is one pixel. Rows run from the bent hood down to the robe hem.
    private static let robe = [
        "       dd       ",
        "      dpdd      ",
        "     dpppd      ",
        "    dplppdd     ",
        "   dplpppppd    ",
        "   dppdddpppd   ",
        "  ddddsssdppd   ",
        "   ddseseddd    ",
        "    dssssdd     ",
        "   dpdssdpdd    ",
        "  dplpgpppppd   ",
        "  dplpgpppdpss  ",
        "  dpppgppdd ss  ",
        "   dppgggpd     ",
        "   dplpgppd     ",
        "  dplppgpppd    ",
        "  dplppgpppd    ",
        " dplpppgppppd   ",
        " dpppppgppppd   ",
        "dddddddddddddd  "
    ]
    private static let palette: [Character: CGColor] = [
        "d": NSColor(srgbRed: 0.14, green: 0.09, blue: 0.22, alpha: 1).cgColor,
        "p": NSColor(srgbRed: 0.37, green: 0.22, blue: 0.56, alpha: 1).cgColor,
        "l": NSColor(srgbRed: 0.60, green: 0.43, blue: 0.78, alpha: 1).cgColor,
        "s": NSColor(srgbRed: 0.94, green: 0.71, blue: 0.52, alpha: 1).cgColor,
        "e": NSColor.black.cgColor, "g": NSColor.systemYellow.cgColor
    ]

    static func draw(in ctx: CGContext, frame: FishingFrame) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setShouldAntialias(false)
        var step = 0
        if case .walking(let stride, _) = frame.pose { step = stride }
        let feet = frame.feet
        ctx.translateBy(x: feet.x.rounded(), y: feet.y.rounded())
        ctx.scaleBy(x: frame.facingLeft ? -1 : 1, y: 1)
        ctx.setFillColor(NSColor.darkGray.cgColor)
        for side in [-1, 1] {
            ctx.fill(CGRect(x: CGFloat(side * (12 + step)), y: 0, width: 10, height: 7))
        }
        let bob = CGFloat(abs(step))
        for (row, cells) in robe.enumerated() {
            for (column, cell) in cells.enumerated() {
                guard let color = palette[cell] else { continue }
                ctx.setFillColor(color)
                ctx.fill(CGRect(x: CGFloat(column * 4 - 28), y: CGFloat((19 - row) * 4 + 8) + bob,
                                width: 4, height: 4))
            }
        }
        let hand = CGPoint(x: 24, y: 44 + bob)
        var tip = CGPoint(x: 49, y: 58 + bob)
        if let cast = frame.spell {
            tip = CGPoint(x: cast.tip.x - feet.x, y: cast.tip.y - feet.y)
        }
        ctx.setStrokeColor(NSColor.brown.cgColor)
        ctx.setLineWidth(4)
        ctx.strokeLineSegments(between: [hand, tip])
        ctx.setFillColor(NSColor.systemYellow.cgColor)
        ctx.fill(CGRect(x: tip.x - 2, y: tip.y - 2, width: 4, height: 4))
    }

    static func flash(in ctx: CGContext, frame: WizardSpell.Frame) {
        let r = frame.radius
        guard r > 0 else { return }
        let p = frame.spark
        ctx.setFillColor(NSColor.systemRed.cgColor)
        ctx.fill(CGRect(x: p.x - r, y: p.y - r / 3, width: 2 * r, height: 2 * r / 3))
        ctx.fill(CGRect(x: p.x - r / 3, y: p.y - r, width: 2 * r / 3, height: 2 * r))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: p.x - r / 4, y: p.y - r / 4, width: r / 2, height: r / 2))
    }
}
