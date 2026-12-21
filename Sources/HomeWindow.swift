import AppKit

private func rgb(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

/// The lake and the sprite share a two-point pixel grid.
private final class FishingBank: NSView {
    override func draw(_ rect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.saveGState()
        defer { c.restoreGState() }
        c.setShouldAntialias(false)
        c.scaleBy(x: 2, y: 2)
        func block(_ hex: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
            c.setFillColor(rgb(hex).cgColor)
            c.fill(CGRect(x: x, y: y, width: w, height: h))
        }
        // Dusk light stays on the water, away from the text.
        let sky = [0x193143, 0x203e52, 0x285568, 0x42737f, 0x849993, 0xe5ae81, 0xffca87]
        for x in 0..<270 {
            let distance = Double(abs(x - 209))
            for y in 22..<82 {
                let shade = max(0, 6.6 - hypot(distance * 0.36, Double(y - 26)) / 10)
                block(sky[Int(shade)], x, y, 1, 1)
            }
        }
        for (x,y) in [(21,61),(62,72),(123,66),(149,52),(175,71),(215,61),(246,75),(239,55)] {
            block(0xffe8b2,x,y,1,1)
        }
        for (x,y) in [(144,68),(230,66),(196,56)] {
            block(0xffedbb,x-1,y,3,1)
            block(0xffedbb,x,y-1,1,3)
        }
        for y in -10...10 {
            let width = Int(sqrt(Double(106-y*y)))
            block(0xffe09b,209-width,39+y,width*2+1,1)
        }
        for x in 0..<270 {
            let hill = Int(6*sin(Double(x)/14)+3*cos(Double(x)/7))
            block(0x375f69,x,22,1,9+hill)
            block(0x234853,x,21,1,6+hill/2)
        }
        func pine(_ x: Int, _ base: Int, _ h: Int, _ color: Int) {
            block(color,x-1,base,2,h-2)
            for y in 0..<(h-3) {
                let w = (y + 1)/6 + (y % 7)/3
                block(color, x-w, base+h-y, w*2+1, 1)
            }
        }
        for x in stride(from: 4, to: 270, by: 7) {
            if x < 143 || x > 226 { pine(x, 21, 5+(x*9)%10, 0x193b46) }
        }
        for (x,h) in [(1,25),(9,16),(244,18),(252,29),(265,41)] { pine(x,20,h,0x102c39) }
        block(0x24616a,0,0,270,22)
        block(0x498b8b,0,20,270,2)
        for i in 1...72 {
            block(i%3 == 0 ? 0x488b8b : 0x1c505c, (i*43)%270, (i*i+7*i)%19, 3+i%13, 1)
        }
        for y in stride(from: 18, through: 0, by: -3) {
            block(0xd9b279,206-y/2+y%5,y,3+y,1)
        }
        for x in [141, 181] {
            block(0x102938,x,0,5,16)
            block(0x824339,x,7,2,9)
        }
        block(0x102938,131,11,61,5)
        block(0xa65f45,131,13,61,3)
        block(0xffbf76,131,16,61,1)
        for x in stride(from: 136, to: 192, by: 9) { block(0x71443a,x,13,1,3) }
        PixelArt.grandpa(in: c, at: CGPoint(x: 143, y: 17), scale: 2, pose: .fishing)
        // Cast toward a screenshot, with a tiny float on the line.
        c.setShouldAntialias(true)
        c.setLineCap(.round)
        c.setStrokeColor(rgb(0xffd18d).cgColor)
        c.setLineWidth(1.4)
        c.move(to: CGPoint(x: 181, y: 35))
        c.addQuadCurve(to: CGPoint(x: 222, y: 54), control: CGPoint(x: 209, y: 57))
        c.strokePath()
        c.setStrokeColor(rgb(0xffefc8).cgColor)
        c.setLineWidth(0.6)
        c.move(to: CGPoint(x: 222, y: 54))
        c.addQuadCurve(to: CGPoint(x: 231, y: 29), control: CGPoint(x: 231, y: 48))
        c.strokePath()
        block(0xfe7451,230,33,3,3)
        PixelArt.file(in: c, at: CGPoint(x: 225, y: 13), scale: 1)
    }
}

private final class HomeContent: NSView {
    override func draw(_ dirtyRect: NSRect) {
        (effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
         ? rgb(0x17252c) : rgb(0xf7faf9)).setFill()
        dirtyRect.fill()
    }
}

/// Keep native keyboard, focus and accessibility behaviour on the main action.
private final class LakeButton: NSButton {
    override func draw(_ dirtyRect: NSRect) {
        let fill = identifier?.rawValue == "stop" ? 0xa43a35 : 0x097266
        (isHighlighted ? rgb(0x153f45) : rgb(fill)).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 11, yRadius: 11).fill()
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .semibold),
                                                    .foregroundColor: NSColor.white]
        let size = title.size(withAttributes: attrs)
        let x = ((bounds.width - size.width - 28) / 2).rounded()
        title.draw(at: NSPoint(x: x + 28, y: ((bounds.height - size.height) / 2).rounded()), withAttributes: attrs)
        image?.draw(in: NSRect(x: x, y: bounds.midY - 9, width: 19, height: 18))
    }
}

@MainActor
final class HomeWindow: NSWindow {
    let picker = NSPopUpButton()
    let summary = NSTextField(wrappingLabelWithString: "")
    let next = NSTextField(labelWithString: "")
    let history = NSTextField(wrappingLabelWithString: "")
    private var actions = [NSButton]()
    private let progress = NSProgressIndicator()
    private let cleanup = LakeButton()
    private let stop = LakeButton()
    var packs = [CharacterPack]()

    init(language: AppLanguage, owner: CleanerApp) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 540, height: 542),
                   styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        title = DesktopCleaner.name
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        let body = HomeContent(frame: contentView!.bounds)
        contentView = body
        let text = language.text
        func put(_ view: NSView, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
            view.frame = NSRect(x: x, y: y, width: w, height: h)
            body.addSubview(view)
        }
        func label(_ title: String, _ size: CGFloat, _ color: NSColor, _ x: Int, _ y: Int, _ width: Int) {
            let field = NSTextField(labelWithString: title)
            let base = NSFont.systemFont(ofSize: size, weight: size > 20 ? .bold : .semibold)
            field.font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
            field.textColor = color
            put(field, x, y, width, Int(size * 1.5))
        }
        func symbol(_ name: String, _ color: NSColor) -> NSImage? {
            NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(paletteColors: [color]))
        }
        func section(_ title: String, _ icon: String, _ y: Int) {
            let view = NSImageView()
            view.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
            view.contentTintColor = NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rgb(0x6cd5bf) : rgb(0x087365)
            }
            view.imageScaling = .scaleProportionallyUpOrDown
            put(view, 26, y, 22, 22)
            label(title, 16, .labelColor, 60, y-2, 299)
        }
        func action(_ id: String, _ name: String, _ handler: Selector, _ x: Int, _ y: Int, _ w: Int,
                    icon: String? = nil) {
            let button = NSButton(title: name, target: owner, action: handler)
            button.identifier = .init(id)
            if let icon {
                button.isBordered = false
                button.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
                button.imageHugsTitle = true
                button.imagePosition = .imageLeading
                button.font = .systemFont(ofSize: 13, weight: .medium)
            } else {
                button.controlSize = .large
            }
            put(button, x, y, w, 36)
            actions.append(button)
        }
        put(FishingBank(), 0, 378, 540, 164)
        label(DesktopCleaner.name, 27, .white, 24, 451, 274)
        label(text("Screenshots on your desktop", "Снимки с рабочего стола"), 14, rgb(0xc9f2e8), 25, 433, 270)
        for y in [53, 145, 262] {
            let line = NSBox()
            line.boxType = .separator
            put(line, 26, y, 488, 1)
        }
        for button in [cleanup, stop] {
            let cancel = button === stop
            button.identifier = .init(cancel ? "stop" : "cleanup")
            button.title = cancel ? text("Stop", "Остановить") : text("Review screenshots…", "Проверить снимки…")
            button.target = owner
            button.action = cancel ? #selector(CleanerApp.stop) : #selector(CleanerApp.cleanUp)
            button.image = symbol(cancel ? "stop.fill" : "magnifyingglass", .white)
            button.keyEquivalent = cancel ? "\u{1b}" : "\r"
            button.isBordered = false
            button.setAccessibilityLabel(button.title)
            put(button, 26, 312, 488, 44)
        }
        summary.font = .systemFont(ofSize: 13)
        summary.textColor = .secondaryLabelColor
        summary.alignment = .center
        summary.maximumNumberOfLines = 2
        put(summary, 22, 269, 496, 34)
        section(text("Try a character", "Знакомство с героями"), "play.rectangle", 224)
        let hint = NSTextField(labelWithString: text("The demo leaves your files untouched.", "Демо не трогает ваши файлы."))
        hint.textColor = .secondaryLabelColor
        put(hint, 60, 202, 445, 19)
        picker.setAccessibilityLabel(text("Demo character", "Персонаж для демо"))
        picker.controlSize = .large
        put(picker, 54, 160, 276, 36)
        reloadPacks(language)
        action("demo", text("Play demo", "Запустить демо"), #selector(CleanerApp.playDemo), 335, 160, 185)
        section(text("Daily cleanup", "Ежедневная уборка"), "clock", 110)
        next.textColor = .secondaryLabelColor
        next.lineBreakMode = .byTruncatingTail
        put(next, 60, 88, 306, 20)
        action("schedule", text("Schedule…", "Расписание…"), #selector(CleanerApp.editSchedule), 367, 94, 153)
        history.font = .systemFont(ofSize: 12)
        history.textColor = .secondaryLabelColor
        history.maximumNumberOfLines = 2
        history.lineBreakMode = .byTruncatingTail
        put(history, 60, 55, 454, 33)
        action("access", text("Permissions…", "Доступы…"), #selector(CleanerApp.checkAccess), 5, 9, 133, icon: "key")
        action("folder", text("Characters…", "Герои…"), #selector(CleanerApp.openCharacters), 138, 9, 121, icon: "folder")
        action("updates", text("Updates…", "Обновления…"), #selector(CleanerApp.checkUpdates), 259, 9, 149, icon: "arrow.triangle.2.circlepath")
        action("language", language == .ru ? "English" : "Русский", #selector(CleanerApp.switchLanguage), 408, 9, 121, icon: "globe")
        progress.style = .bar
        progress.isIndeterminate = true
        progress.isHidden = true
        put(progress, 26, 326, 488, 12)
        setBusy(false)
        center()
    }

    func reloadPacks(_ language: AppLanguage) {
        let previous = picker.indexOfSelectedItem
        packs = CharacterPack.load(from: CharacterPack.directory)
        picker.removeAllItems()
        picker.addItems(withTitles: [language.text("Grandpa", "Дед"), language.text("Wizard", "Маг")])
        for pack in packs {
            picker.menu?.addItem(NSMenuItem(title: language.text(pack.en, pack.ru), action: nil, keyEquivalent: ""))
        }
        picker.selectItem(at: previous >= 0 && previous < picker.numberOfItems ? previous : 0)
    }

    var canOfferUpdate: Bool { cleanup.isEnabled && !isMiniaturized }

    func setUpdating(_ active: Bool) {
        setBusy(active)
        stop.isHidden = true
        stop.isEnabled = false
        progress.isHidden = !active
        if active { progress.startAnimation(nil) } else { progress.stopAnimation(nil) }
        standardWindowButton(.closeButton)?.isEnabled = !active
    }

    func setBusy(_ busy: Bool) {
        for action in actions { action.isEnabled = !busy }
        picker.isEnabled = !busy
        cleanup.isEnabled = !busy
        cleanup.isHidden = busy
        stop.isHidden = !busy
        stop.isEnabled = busy
    }
}
