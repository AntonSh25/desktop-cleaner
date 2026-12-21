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
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/\(name).png"))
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
        try snapshot("home")
        click("language")
        window = app.windows.first { $0.title == "Desktop Cleaner" && $0.isVisible }!
        window.appearance = NSAppearance(named: .darkAqua)
        try snapshot("translated")
        click("language")
        window = app.windows.first { $0.title == "Desktop Cleaner" && $0.isVisible }!
        click("demo")
        precondition(window.isVisible && !button(window.contentView!, id: "demo")!.isEnabled)
        cleaner.applicationDidChangeScreenParameters(Notification(name: NSApplication.didChangeScreenParametersNotification))
        let deadline = Date().addingTimeInterval(60)
        while button(window.contentView!, id: "demo")?.isEnabled == false && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
        precondition(window.isVisible && button(window.contentView!, id: "demo")!.isEnabled)
        (window as! HomeWindow).picker.selectItem(at: 1)
        click("demo")
        click("stop")
        RunLoop.main.run(until: Date().addingTimeInterval(5))
        precondition(window.isVisible && button(window.contentView!, id: "demo")!.isEnabled)
        window.miniaturize(nil)
        _ = cleaner.applicationShouldHandleReopen(app, hasVisibleWindows: false)
        precondition(window.isVisible && !window.isMiniaturized)
        print("Window, translation, demo, repeat, stop and reopen passed")
    }
}
