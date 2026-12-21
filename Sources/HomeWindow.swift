import AppKit

/// A small landscape drawn on the same grid as the character.
private final class FishingBank: NSView {
    override func draw(_ rect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.setShouldAntialias(false)
        func block(_ hex: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
            c.setFillColor(NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                                   blue: CGFloat(hex & 255) / 255, alpha: 1).cgColor)
            c.fill(CGRect(x: x, y: y, width: w, height: h))
        }
        block(0x193644, 0, 0, 500, 120)
        for (x, y) in [(20,94),(74,76),(110,102),(254,82),(288,102),(426,96),(460,65)] {
            block(0xffda98, x, y, 2, 2)
        }
        for x in stride(from: 0, to: 500, by: 4) {
            let hill = Int(4 + 3 * cos(Double(x) / 29))
            block(0x305661, x, 20, 4, 4 * hill)
        }
        block(0x42777a, 0, 0, 500, 20)
        for x in stride(from: 0, to: 500, by: 38) {
            block(0x74a99a, x, 4 + x % 7 * 2, 14, 2)
        }
        block(0x182e37, 302, 0, 112, 20)
        block(0xb36b45, 294, 15, 128, 8)
        block(0xffca82, 294, 22, 128, 3)
        PixelArt.grandpa(in: c, at: CGPoint(x: 318, y: 25), scale: 3, pose: .carry)
        PixelArt.file(in: c, at: CGPoint(x: 415, y: 34), scale: 2)
    }
}

private final class HomeContent: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        dirtyRect.fill()
    }
}

@MainActor
final class HomeWindow: NSWindow {
    let picker = NSPopUpButton()
    let summary = NSTextField(wrappingLabelWithString: "")
    let next = NSTextField(labelWithString: "")
    let history = NSTextField(wrappingLabelWithString: "")
    private var actions = [NSButton]()
    private let stop = NSButton()
    var packs = [CharacterPack]()

    init(language: AppLanguage, owner: CleanerApp) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 484, height: 430),
                   styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        title = DesktopCleaner.name
        isReleasedWhenClosed = false
        let body = HomeContent(frame: contentView!.bounds)
        contentView = body
        let text = language.text
        func put(_ view: NSView, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
            view.frame = NSRect(x: x, y: y, width: w, height: h)
            body.addSubview(view)
        }
        func label(_ title: String, _ size: CGFloat, _ color: NSColor, _ y: Int, _ width: Int) {
            let field = NSTextField(labelWithString: title)
            field.font = .systemFont(ofSize: size, weight: .semibold)
            field.textColor = color
            put(field, 24, y, width, Int(size * 1.5))
        }
        func action(_ id: String, _ title: String, _ selector: Selector, _ x: Int, _ y: Int, _ w: Int) {
            let button = NSButton(title: title, target: owner, action: selector)
            button.identifier = .init(id)
            put(button, x, y, w, 32)
            actions.append(button)
        }

        put(FishingBank(), 0, 314, 484, 116)
        label(DesktopCleaner.name, 25, .white, 366, 290)
        label(text("PNG screenshots  ·  Desktop", "PNG-снимки  ·  Рабочий стол"), 13,
              NSColor(srgbRed: 0.76, green: 0.9, blue: 0.86, alpha: 1), 345, 290)
        label(text("Daily cleanup", "Ежедневная уборка"), 15, .labelColor, 271, 284)
        next.textColor = .secondaryLabelColor
        put(next, 24, 248, 302, 20)
        action("schedule", text("Schedule…", "Расписание…"), #selector(CleanerApp.editSchedule), 326, 255, 140)
        history.font = .systemFont(ofSize: 12)
        history.textColor = .secondaryLabelColor
        put(history, 24, 204, 436, 39)
        let separator = NSBox()
        separator.boxType = .separator
        put(separator, 24, 196, 436, 1)

        label(text("Try a character", "Демо без удаления файлов"), 15, .labelColor, 155, 300)
        picker.setAccessibilityLabel(text("Demo character", "Персонаж для демо"))
        put(picker, 19, 116, 180, 32)
        reloadPacks(language)
        action("demo", text("Play", "Демо"), #selector(CleanerApp.playDemo), 202, 116, 86)
        action("folder", text("Characters folder…", "Папка персонажей…"), #selector(CleanerApp.openCharacters), 292, 116, 174)
        put(summary, 24, 56, 436, 51)
        action("language", language == .ru ? "English" : "Русский", #selector(CleanerApp.switchLanguage), 18, 16, 94)
        action("access", text("Permissions…", "Доступы…"), #selector(CleanerApp.checkAccess), 114, 16, 130)
        action("cleanup", text("Review screenshots…", "Проверить снимки…"), #selector(CleanerApp.cleanUp), 251, 16, 215)
        actions.last?.keyEquivalent = "\r"
        stop.title = text("Stop", "Остановить")
        stop.identifier = .init("stop")
        stop.bezelStyle = .rounded
        stop.target = owner
        stop.action = #selector(CleanerApp.stop)
        stop.keyEquivalent = "\u{1b}"
        put(stop, 251, 16, 215, 32)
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

    func setBusy(_ busy: Bool) {
        for action in actions { action.isEnabled = !busy }
        picker.isEnabled = !busy
        actions.last?.isHidden = busy
        stop.isHidden = !busy
        stop.isEnabled = busy
    }
}
