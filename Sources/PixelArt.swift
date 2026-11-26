import AppKit

enum PixelArt {
    static func grandpa(in context: CGContext, at point: CGPoint, scale: CGFloat,
                        facingLeft: Bool = false, pose: GrandpaPose = .idle) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setShouldAntialias(false)
        context.translateBy(x: point.x + (facingLeft ? 24 * scale : 0), y: point.y)
        context.scaleBy(x: facingLeft ? -scale : scale, y: scale)

        let ink: UInt32 = 0x1b2132
        let shadow: UInt32 = 0x293850
        let teal: UInt32 = 0x437e78
        let lightTeal: UInt32 = 0x76aba0
        let skin: UInt32 = 0xe8a47f
        let lightSkin: UInt32 = 0xffc798
        let wool: UInt32 = 0xaf5245
        let lightWool: UInt32 = 0xdc774d
        let hair: UInt32 = 0xe0d9cf

        func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: UInt32) {
            pixel(context, x, 25 - y - h, w, h, color)
        }

        var step = 0
        if case .walking(let stride, _) = pose { step = stride }
        let frontFoot = 10 - step
        let backFoot = 5 + step
        let backLift = max(step, 0)
        let frontLift = max(-step, 0)
        fill(backFoot, 20 - backLift, 5, 4, shadow)
        fill(frontFoot, 20 - frontLift, 5, 4, teal)
        fill(backFoot, 23 - backLift, 7, 2, ink)
        fill(frontFoot, 23 - frontLift, 7, 2, ink)
        fill(frontFoot + 4, 23 - frontLift, 2, 1, 0x856057)

        switch pose {
        case .walking(_, let carryingBin):
            context.translateBy(x: 0, y: CGFloat(abs(step)) / 2)
            if carryingBin && !facingLeft {
                fill(2, 10, 4, 4, ink)
                fill(4, 12, 5, 5, ink)
                fill(4, 13, 3, 2, lightWool)
                fill(2, 11, 2, 2, lightSkin)
            }
        case .placingBin(let lean):
            context.translateBy(x: (4 * lean).rounded(), y: -(3 * lean).rounded())
        default:
            break
        }

        fill(6, 12, 10, 10, ink)
        fill(5, 14, 12, 6, ink)
        fill(7, 13, 8, 8, wool)
        fill(6, 15, 10, 4, wool)
        fill(8, 14, 5, 1, lightWool)
        fill(7, 17, 2, 1, lightWool)
        fill(10, 17, 2, 1, lightWool)
        fill(13, 17, 2, 1, lightWool)
        fill(8, 19, 2, 1, lightWool)
        fill(12, 19, 2, 1, lightWool)
        fill(7, 21, 8, 1, shadow)

        fill(5, 4, 13, 8, ink)
        fill(7, 3, 10, 10, ink)
        fill(6, 5, 11, 6, skin)
        fill(10, 5, 7, 5, lightSkin)
        fill(6, 6, 3, 4, hair)
        fill(5, 8, 2, 3, skin)
        fill(7, 10, 3, 2, hair)
        fill(10, 10, 7, 2, hair)
        fill(11, 12, 5, 1, hair)
        fill(13, 11, 3, 1, 0x98736c)
        fill(11, 6, 7, 1, ink)
        fill(12, 7, 2, 2, ink)
        fill(16, 7, 1, 2, ink)
        fill(12, 7, 1, 1, 0xffefcf)
        fill(17, 8, 2, 2, ink)
        fill(16, 8, 2, 2, skin)
        fill(17, 8, 1, 1, lightSkin)

        fill(5, 2, 13, 3, ink)
        fill(7, 0, 9, 3, ink)
        fill(8, 1, 7, 2, lightTeal)
        fill(6, 3, 12, 2, teal)
        fill(12, 4, 8, 1, ink)
        fill(8, 2, 2, 1, teal)
        fill(7, 13, 9, 1, 0xe2a354)
        fill(9, 14, 2, 3, 0xe2a354)

        switch pose {
        case .fishing, .carry:
            fill(13, 15, 8, 4, ink)
            fill(13, 16, 5, 2, lightWool)
            fill(18, 16, 2, 2, lightSkin)
        case .throwFile:
            fill(14, 13, 7, 4, ink)
            fill(15, 14, 4, 2, lightWool)
            fill(19, 13, 3, 3, lightSkin)
        case .walking(_, true) where !facingLeft:
            break
        case .placingBin, .walking(_, true):
            fill(14, 13, 6, 4, ink)
            fill(17, 11, 6, 4, ink)
            fill(15, 14, 4, 2, lightWool)
            fill(19, 12, 3, 2, lightWool)
            fill(21, 11, 2, 2, lightSkin)
        case .idle, .walking(_, false):
            fill(12, 15, 5, 5, ink)
            fill(13, 15, 3, 3, lightWool)
            fill(13, 18, 3, 1, skin)
        }
    }

    static func trashCan(in context: CGContext, at point: CGPoint, scale: CGFloat, open: Bool) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setShouldAntialias(false)
        context.translateBy(x: point.x, y: point.y)
        context.scaleBy(x: scale, y: scale)
        let ink: UInt32 = 0x1b2132
        pixel(context, 3, 0, 12, 2, ink)
        pixel(context, 2, 1, 14, 12, ink)
        pixel(context, 3, 2, 12, 11, 0x496a73)
        pixel(context, 4, 3, 9, 9, 0x7b9a9c)
        pixel(context, 6, 4, 1, 7, 0x496a73)
        pixel(context, 9, 4, 1, 7, 0x496a73)
        pixel(context, 12, 4, 1, 7, 0x496a73)
        let lid = open ? 18 : 12
        pixel(context, 0, lid, 18, 3, ink)
        pixel(context, 1, lid + 1, 16, 1, 0x9ebbb5)
        pixel(context, 6, lid + 3, 6, 2, ink)
        pixel(context, 7, lid + 3, 4, 1, 0x7b9a9c)
    }

    static func file(in context: CGContext, at point: CGPoint, scale: CGFloat) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setShouldAntialias(false)
        context.translateBy(x: point.x, y: point.y)
        context.scaleBy(x: scale, y: scale)
        pixel(context, 0, 0, 12, 13, 0x1b2132)
        pixel(context, 0, 13, 9, 3, 0x1b2132)
        pixel(context, 1, 1, 10, 12, 0xffedcf)
        pixel(context, 1, 13, 7, 2, 0xffedcf)
        pixel(context, 8, 12, 3, 1, 0xc9aa91)
        pixel(context, 2, 3, 8, 7, 0x79b9bf)
        pixel(context, 3, 7, 2, 2, 0xffdb86)
        pixel(context, 2, 3, 8, 2, 0x437e78)
        pixel(context, 5, 5, 4, 1, 0x437e78)
        pixel(context, 6, 6, 2, 1, 0x437e78)
    }

    static func menuIcon() -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.translateBy(x: 0, y: -7)
            grandpa(in: context, at: .zero, scale: 1)
            return true
        }
    }

    static func writeIcon(to url: URL) throws {
        let size = 1024
        guard let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { throw CocoaError(.fileWriteUnknown) }

        let tile = CGPath(roundedRect: CGRect(x: 70, y: 70, width: 884, height: 884),
                          cornerWidth: 194, cornerHeight: 194, transform: nil)
        context.addPath(tile)
        context.setFillColor(color(0x213740))
        context.fillPath()
        context.setFillColor(color(0x36545b))
        context.fillEllipse(in: CGRect(x: 199, y: 205, width: 626, height: 608))
        grandpa(in: context, at: CGPoint(x: 155, y: 192), scale: 26, pose: .carry)
        file(in: context, at: CGPoint(x: 650, y: 403), scale: 14)

        guard let image = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: url)
    }

    private static func pixel(_ context: CGContext, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ hex: UInt32) {
        context.setFillColor(color(hex))
        context.fill(CGRect(x: x, y: y, width: w, height: h))
    }

    private static func color(_ hex: UInt32) -> CGColor {
        CGColor(red: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}
