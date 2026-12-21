import AppKit

@main
struct WindowTests {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        let scheduler = CleanupScheduler(agentsDirectory: root, label: "local.desktopcleaner.test.\(UUID())")
        let cleaner = CleanerApp(scheduler: scheduler, desktop: root)
        app.delegate = cleaner
        app.setActivationPolicy(.regular)
        // Exercise only the interactive window and synthetic icons.
        cleaner.chooseSession()
        var window = app.windows.first { $0.title == "Desktop Cleaner" && $0.isVisible }!
        func button(_ view: NSView, id: String) -> NSButton? {
            if view.identifier?.rawValue == id { return view as? NSButton }
            return view.subviews.lazy.compactMap { button($0, id: id) }.first
        }
        func click(_ id: String) {
            button(window.contentView!, id: id)!.performClick(nil)
        }
        func snapshot(_ name: String) throws {
            let view = window.contentView!
            view.layoutSubtreeIfNeeded()
            for id in ["cleanup", "demo", "schedule", "language", "access", "folder", "updates"] {
                let control = button(view, id: id)!
                precondition(view.bounds.contains(control.frame) && !control.isHidden && control.isEnabled)
                precondition(control.title.size(withAttributes: [.font: control.font ?? NSFont.systemFont(ofSize: 14)]).width < control.frame.width)
            }
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/\(name).png"))
        }
        func verifyDesktopLayer() {
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            let scene = app.windows.first { $0.isVisible && $0.contentView is DesktopScene }!
            let icons = Int(CGWindowLevelForKey(.desktopIconWindow))
            precondition(scene.ignoresMouseEvents && scene.frame.intersects(window.frame))
            precondition(scene.level.rawValue > icons && scene.level.rawValue < window.level.rawValue,
                         "Character overlay must sit above desktop icons and behind ordinary windows")
            let ordered = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as! [[String: Any]]
            let ids = ordered.compactMap { $0[kCGWindowNumber as String] as? Int }
            precondition(ids.firstIndex(of: window.windowNumber)! < ids.firstIndex(of: scene.windowNumber)!)
        }
        func cancelPanel(_ id: String) {
            let timer = Timer(timeInterval: 0.4, repeats: false) { _ in
                MainActor.assumeIsolated {
                    precondition(app.modalWindow != nil)
                    NSApp.stopModal(withCode: .cancel)
                }
            }
            RunLoop.main.add(timer, forMode: .modalPanel)
            click(id)
            precondition(window.isVisible && !timer.isValid)
        }
        let home = window as! HomeWindow
        precondition(home.canOfferUpdate)
        home.setUpdating(true)
        precondition(!home.canOfferUpdate && !home.standardWindowButton(.closeButton)!.isEnabled)
        for id in ["cleanup", "demo", "schedule", "language", "access", "folder", "updates", "stop"] {
            precondition(!button(home.contentView!, id: id)!.isEnabled)
        }
        home.setUpdating(false)
        precondition(home.canOfferUpdate && home.standardWindowButton(.closeButton)!.isEnabled)
        cancelPanel("schedule")
        cancelPanel("access")
        cancelPanel("cleanup")
        for i in 1...12 {
            let file = root.appendingPathComponent("Screenshot 2026-01-01 (\(i)).png")
            try Data([1]).write(to: file)
        }
        cancelPanel("cleanup")
        let survivors = try DesktopPNG.list(in: root)
        precondition(survivors.count == 12)
        precondition(button(window.contentView!, id: "access") != nil)
        window.appearance = NSAppearance(named: .aqua)
        let first = button(window.contentView!, id: "demo")!.title == "Play demo" ? "en" : "ru"
        try snapshot("home-\(first)-light")
        window.appearance = NSAppearance(named: .darkAqua)
        try snapshot("home-\(first)-dark")
        click("language")
        window = app.windows.first { $0.title == "Desktop Cleaner" && $0.isVisible }!
        window.appearance = NSAppearance(named: .darkAqua)
        let second = button(window.contentView!, id: "demo")!.title == "Play demo" ? "en" : "ru"
        precondition(first != second)
        try snapshot("home-\(second)-dark")
        window.appearance = NSAppearance(named: .aqua)
        try snapshot("home-\(second)-light")
        click("language")
        window = app.windows.first { $0.title == "Desktop Cleaner" && $0.isVisible }!
        click("demo")
        verifyDesktopLayer()
        precondition(window.isVisible && !button(window.contentView!, id: "demo")!.isEnabled)
        precondition(button(window.contentView!, id: "cleanup")!.isHidden)
        precondition(!button(window.contentView!, id: "stop")!.isHidden)
        cleaner.applicationDidChangeScreenParameters(Notification(name: NSApplication.didChangeScreenParametersNotification))
        let deadline = Date().addingTimeInterval(60)
        while button(window.contentView!, id: "demo")?.isEnabled == false && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
        precondition(window.isVisible && button(window.contentView!, id: "demo")!.isEnabled)
        (window as! HomeWindow).picker.selectItem(at: 1)
        click("demo")
        verifyDesktopLayer()
        click("stop")
        RunLoop.main.run(until: Date().addingTimeInterval(5))
        precondition(window.isVisible && button(window.contentView!, id: "demo")!.isEnabled)
        // Check the same window ordering during cleanup of the fixture directory.
        let confirm = Timer(timeInterval: 0.4, repeats: false) { _ in
            MainActor.assumeIsolated {
                button(app.modalWindow!.contentView!, id: "matchByName")!.state = .on
                app.stopModal(withCode: .alertSecondButtonReturn)
            }
        }
        RunLoop.main.add(confirm, forMode: .modalPanel)
        click("cleanup")
        verifyDesktopLayer()
        click("stop")
        RunLoop.main.run(until: Date().addingTimeInterval(2))
        let remaining = try DesktopPNG.list(in: root)
        precondition(remaining.count == 12)
        print("Verified both demos and cleanup behind the overlapping window, above Finder icons")
        window.miniaturize(nil)
        _ = cleaner.applicationShouldHandleReopen(app, hasVisibleWindows: false)
        precondition(window.isVisible && !window.isMiniaturized)
        print("Window, translation, demo, repeat, stop and reopen passed")
    }
}
