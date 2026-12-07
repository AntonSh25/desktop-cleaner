import AppKit

final class DesktopScene: NSView {
    var home = CGPoint.zero {
        didSet { needsDisplay = true }
    }
    var message = "" {
        didSet { setNeedsDisplay(damage(artwork)) }
    }
    var demoIcons: [CGPoint] = [] {
        didSet {
            for center in oldValue + demoIcons {
                setNeedsDisplay(iconRect(center: center, size: 52))
            }
        }
    }
    var pack: CharacterPack?
    var wizard = false
    var fileImage: NSImage?
    private var artwork = FishingFrame(feet: .zero)

    func show(_ frame: FishingFrame) {
        setNeedsDisplay(damage(artwork))
        setNeedsDisplay(damage(frame))
        artwork = frame
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.clear(dirtyRect)
        let feet = artwork.feet
        let bin = binPosition(for: artwork)

        context.setFillColor(NSColor.black.withAlphaComponent(0.23).cgColor)
        if !wizard {
            context.fillEllipse(in: CGRect(x: bin.x - 4, y: home.y - 5, width: 62, height: 11))
        }
        context.fillEllipse(in: CGRect(x: feet.x - 31, y: feet.y - 5, width: 58, height: 12))

        if !wizard {
            PixelArt.trashCan(in: context, at: CGPoint(x: bin.x.rounded(), y: bin.y.rounded()), scale: 3,
                          open: artwork.lidOpen)
        }
        for center in demoIcons {
            drawPixelFile(in: context, center: center, size: 52)
        }
        if let line = artwork.line { drawRod(line, in: context) }
        if wizard {
            if let pack {
                let image = artwork.spell == nil ? pack.sprite : (pack.casting ?? pack.sprite)
                let scale = 96 / CGFloat(max(image.width, image.height))
                let width = CGFloat(image.width) * scale
                context.saveGState()
                context.translateBy(x: feet.x.rounded(), y: feet.y.rounded())
                context.scaleBy(x: artwork.facingLeft ? -1 : 1, y: 1)
                context.interpolationQuality = .none
                context.draw(image, in: CGRect(x: -width / 2, y: 0, width: width, height: CGFloat(image.height) * scale))
                context.restoreGState()
            } else {
                WizardArt.draw(in: context, frame: artwork)
            }
            if let spell = artwork.spell { WizardArt.flash(in: context, frame: spell) }
        } else {
            PixelArt.grandpa(in: context, at: CGPoint(x: feet.x.rounded() - 48, y: feet.y.rounded()), scale: 4,
                         facingLeft: artwork.facingLeft, pose: artwork.pose)
        }
        if let file = artwork.file {
            if let fileImage {
                fileImage.draw(in: iconRect(center: file.center, size: file.size))
            } else {
                drawPixelFile(in: context, center: file.center, size: file.size)
            }
        }

        if !message.isEmpty {
            drawMessage(at: feet)
        }
    }

    private func damage(_ frame: FishingFrame) -> CGRect {
        let feet = frame.feet
        let bin = binPosition(for: frame)
        let binArea = CGRect(x: bin.x - 4, y: home.y - 5, width: 62, height: bin.y - home.y + 75)
        var area = CGRect(x: feet.x - 415, y: feet.y - 58, width: 830, height: 224).union(binArea)
        if let file = frame.file {
            area = area.union(iconRect(center: file.center, size: file.size).insetBy(dx: -2, dy: -2))
        }
        if let line = frame.line {
            area = area.union(CGRect(x: line.hook.x - 6, y: line.hook.y - line.sag - 6,
                                     width: 12, height: line.sag + 12))
        }
        if let spell = frame.spell { area = area.union(iconRect(center: spell.spark, size: 44)) }
        return area
    }

    private func binPosition(for frame: FishingFrame) -> CGPoint {
        frame.binPosition ?? FishingMotion.bin(at: home)
    }

    private func iconRect(center: CGPoint, size: CGFloat) -> CGRect {
        CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
    }

    private func drawPixelFile(in context: CGContext, center: CGPoint, size: CGFloat) {
        let scale = (size / 16).rounded()
        PixelArt.file(in: context, at: CGPoint(x: (center.x - 6 * scale).rounded(),
                                                y: (center.y - 8 * scale).rounded()), scale: scale)
    }

    private func drawRod(_ line: FishingFrame.Line, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setLineCap(.round)
        let outline = NSColor(srgbRed: 0.12, green: 0.15, blue: 0.21, alpha: 1).cgColor

        func stroke(_ path: CGPath, width: CGFloat, color: CGColor) {
            context.addPath(path)
            context.setLineWidth(width)
            context.setStrokeColor(color)
            context.strokePath()
        }

        let rod = CGMutablePath()
        rod.move(to: line.grip)
        rod.addQuadCurve(to: line.tip, control: line.middle)
        stroke(rod, width: 5, color: outline)
        stroke(rod, width: 2.75, color: NSColor(srgbRed: 0.87, green: 0.61, blue: 0.31, alpha: 1).cgColor)

        let thread = CGMutablePath()
        thread.move(to: line.tip)
        let midpoint = CGPoint(x: (line.tip.x + line.hook.x) / 2, y: (line.tip.y + line.hook.y) / 2 - line.sag)
        thread.addQuadCurve(to: line.hook, control: midpoint)
        stroke(thread, width: 2.2, color: outline)
        stroke(thread, width: 1, color: NSColor(srgbRed: 0.99, green: 0.94, blue: 0.73, alpha: 1).cgColor)

        context.setFillColor(outline)
        context.fill(iconRect(center: line.hook, size: 8))
        context.setFillColor(NSColor(srgbRed: 0.96, green: 0.59, blue: 0.32, alpha: 1).cgColor)
        context.fill(iconRect(center: line.hook, size: 4))
    }

    private func drawMessage(at feet: CGPoint) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingMiddle
        let label = NSAttributedString(string: message, attributes: [
            .paragraphStyle: paragraph,
            .foregroundColor: NSColor(srgbRed: 0.15, green: 0.17, blue: 0.22, alpha: 1),
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .medium)
        ])
        let inset: CGFloat = 14
        let width = min(ceil(label.size().width) + 2 * inset, min(410, bounds.width - 24))
        let left = min(max(12, feet.x - width / 2), bounds.width - width - 12)
        let below = feet.y + 160 >= bounds.maxY
        let rect = CGRect(x: left, y: below ? feet.y - 43 : feet.y + 126, width: width, height: 30)
        let tailX = min(max(left + 12, feet.x), rect.maxX - 12)
        let tailBase = below ? rect.maxY - 1 : rect.minY + 1
        let tailTip = below ? rect.maxY + 5 : rect.minY - 5
        let bubble = NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8)
        bubble.move(to: CGPoint(x: tailX - 5, y: tailBase))
        bubble.line(to: CGPoint(x: tailX, y: tailTip))
        bubble.line(to: CGPoint(x: tailX + 5, y: tailBase))
        bubble.close()
        NSColor(srgbRed: 1, green: 0.94, blue: 0.82, alpha: 1).setFill()
        bubble.fill()
        label.draw(in: CGRect(x: left + inset, y: rect.minY + 7, width: width - 2 * inset, height: 17))
    }
}
