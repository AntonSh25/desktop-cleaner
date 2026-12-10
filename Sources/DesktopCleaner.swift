import AppKit

@MainActor
final class CleanerApp: NSObject, NSApplicationDelegate {
    private struct WorkItem {
        let label: String
        let file: DesktopPNG?
        let demoPoint: CGPoint?
    }

    private enum Phase {
        case idle, gettingReady, farewell
        case arriving(EntranceAndExitMotion, Result<[WorkItem], Error>)
        case casting(WizardSpell)
        case fishing(WorkItem, FishingMotion)

        var isCleaning: Bool {
            switch self {
            case .arriving, .gettingReady, .fishing, .casting: true
            case .idle, .farewell: false
            }
        }
    }

    private let scene = DesktopScene()
    private lazy var finder = FinderDesktop()
    private var language = AppLanguage.preferred()
    private lazy var sigh = Grunt.make(effort: false)
    private lazy var effort = Grunt.make(effort: true)
    private var window: NSWindow!
    private var statusItem: NSStatusItem!
    private let status = NSMenuItem()
    private let stopItem = NSMenuItem()
    private let soundItem = NSMenuItem()
    private var soundEnabled = !UserDefaults.standard.bool(forKey: "soundOff")
    private var phase: Phase = .idle
    private var pending: ArraySlice<WorkItem> = []
    private var timer: Timer?
    private var since: TimeInterval = 0
    private var didLift = false
    private var isCarrying = false
    private var moved = 0
    private var failed = 0
    private var skipped = 0
    private var isDemo = false
    private var offerSchedule = false
    private let scheduledLaunch = CommandLine.arguments.contains("--scheduled")

    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = scene
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

        do {
            try LegacySchedule().remove()
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = language.text("Could not disable the old schedule", "Не удалось отключить старое расписание")
            alert.runModal()
        }

        if scheduledLaunch {
            guard case .scheduled = try? CleanupScheduler().configuration() else {
                NSApp.terminate(nil)
                return
            }
            beginSession(demo: false)
            return
        }
        if CommandLine.arguments.contains("--wizard-demo") {
            scene.wizard = true
            beginSession(demo: true)
            return
        }
        if CommandLine.arguments.contains("--demo") {
            beginSession(demo: true)
            return
        }
        chooseSession()
    }

    private func chooseSession() {
        NSApp.activate(ignoringOtherApps: true)
        let packs = CharacterPack.load(from: CharacterPack.directory)
        var selected = 0
        while true {
            let alert = NSAlert()
            alert.messageText = DesktopCleaner.name
            alert.informativeText = language.text(
                "Try the animation, or move desktop PNG screenshots to the Trash. The app quits after each run.",
                "Посмотрите анимацию или переместите PNG-снимки рабочего стола в Корзину. После этого приложение закроется.")
            let picker = NSPopUpButton()
            picker.addItems(withTitles: [language.text("Wizard demo", "Демо с магом"),
                                         language.text("Grandpa demo", "Демо с дедом")])
            for pack in packs {
                // Add items individually so identical display names remain distinct entries.
                picker.menu?.addItem(NSMenuItem(title: language.text(pack.en, pack.ru), action: nil, keyEquivalent: ""))
            }
            picker.selectItem(at: selected)
            picker.sizeToFit()
            let folder = NSButton(title: language.text("Characters folder…", "Папка персонажей…"),
                                  target: self, action: #selector(openCharacters))
            let schedule = NSButton(title: language.text("Daily schedule…", "Расписание…"),
                                    target: self, action: #selector(editSchedule))
            let controls = NSStackView(views: [picker, folder, schedule])
            controls.orientation = .vertical
            controls.alignment = .leading
            controls.setFrameSize(controls.fittingSize)
            alert.accessoryView = controls
            alert.addButton(withTitle: language.text("Demo", "Демо"))
            alert.addButton(withTitle: language.text("Clean Up Screenshots", "Убрать снимки"))
            alert.addButton(withTitle: language == .en ? "Русский" : "English")
            alert.addButton(withTitle: language.text("Quit", "Выйти")).keyEquivalent = "\u{1b}"
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                selected = picker.indexOfSelectedItem
                if selected >= 2 { scene.pack = packs[selected - 2] }
                scene.wizard = selected != 1
                beginSession(demo: true)
            case .alertSecondButtonReturn:
                guard let items = manualCleanupPreview() else { continue }
                beginSession(demo: false, reviewed: items)
            case .alertThirdButtonReturn:
                selected = picker.indexOfSelectedItem
                language = language == .en ? .ru : .en
                language.save()
                continue
            default: NSApp.terminate(nil)
            }
            return
        }
    }

    private func manualCleanupPreview() -> [WorkItem]? {
        let items: [WorkItem]
        do {
            items = try workItems(demo: false, in: .zero)
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = language.text("Could not read the Desktop", "Не удалось прочитать рабочий стол")
            alert.informativeText += language.text(
                "\nAllow Desktop access in System Settings → Privacy & Security → Files and Folders, then try again.",
                "\nРазрешите доступ в системных настройках → Конфиденциальность и безопасность → Файлы и папки и повторите попытку.")
            alert.runModal()
            return nil
        }
        let alert = NSAlert()
        if items.isEmpty {
            alert.messageText = language.text("No matching PNG screenshots", "Подходящих PNG-снимков нет")
            alert.runModal()
            return nil
        }
        alert.messageText = language.text("Screenshots found: \(items.count)", "Найдено снимков: \(items.count)")
        let names = items.prefix(5).map(\.label).joined(separator: "\n")
        let remaining = items.count > 5 ? language.text("\n…and \(items.count - 5) more", "\n…и ещё \(items.count - 5)") : ""
        alert.informativeText = names + remaining + language.text(
            "\n\nMove visible matching icons to the Trash? You can restore the files in Finder.",
            "\n\nПереместить снимки с видимыми значками в Корзину? Их можно вернуть через Finder.")
        alert.addButton(withTitle: language.text("Move to Trash", "Переместить в Корзину"))
        alert.addButton(withTitle: language.text("Cancel", "Отмена")).keyEquivalent = "\u{1b}"
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        if !finder.hasAccess {
            let access = NSAlert()
            access.messageText = language.text("Allow access to Finder icons", "Разрешите доступ к значкам Finder")
            access.informativeText = language.text(
                "Enable Desktop Cleaner in Accessibility so Grandpa can locate each screenshot. Cleanup will continue when permission is granted.",
                "Включите Desktop Cleaner в разделе «Универсальный доступ», чтобы дед мог найти значки снимков. После выдачи разрешения уборка продолжится.")
            access.addButton(withTitle: language.text("Cancel", "Отмена"))
            _ = finder.requestAccess()
            let timer = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    if self?.finder.hasAccess == true { NSApp.stopModal(withCode: .alertSecondButtonReturn) }
                }
            }
            RunLoop.main.add(timer, forMode: .modalPanel)
            defer { timer.invalidate() }
            guard access.runModal() == .alertSecondButtonReturn, finder.hasAccess else { return nil }
        }
        return items
    }

    @objc private func editSchedule() {
        let scheduler = CleanupScheduler()
        do {
            let time: CleanupScheduler.Time?
            var notice: String?
            switch try scheduler.configuration() {
            case .disabled: time = nil
            case .scheduled(let saved):
                time = saved
                notice = nextRunDescription(saved)
            case .inactive(let saved):
                time = saved
                notice = language.text("Inactive. Save to enable again.", "Расписание неактивно. Сохраните, чтобы включить его снова.")
            case .damaged:
                time = nil
                notice = language.text("The schedule needs repair. Save to replace or remove it.", "Расписание повреждено. Сохраните, чтобы заменить или удалить его.")
            }
            let dialog = ScheduleDialog(time: time, language: language, notice: notice)
            if dialog.run() {
                let chosen = dialog.time
                try scheduler.save(chosen)
                let confirmation = NSAlert()
                confirmation.messageText = chosen.flatMap(nextRunDescription)
                    ?? language.text("Daily cleanup is off", "Ежедневная уборка выключена")
                confirmation.runModal()
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = language.text("Could not update the schedule", "Не удалось обновить расписание")
            alert.runModal()
        }
    }

    private func nextRunDescription(_ time: CleanupScheduler.Time) -> String? {
        guard let date = time.nextRun() else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language == .ru ? "ru_RU" : "en_US")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return language.text("Next cleanup: ", "Следующая уборка: ") + formatter.string(from: date)
    }

    @objc private func openCharacters() {
        do {
            try FileManager.default.createDirectory(at: CharacterPack.directory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(CharacterPack.directory)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func beginSession(demo: Bool, reviewed: [WorkItem]? = nil) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(status)
        status.isEnabled = false
        menu.addItem(.separator())
        stopItem.title = language.text("Stop Cleanup", "Остановить уборку")
        stopItem.action = #selector(stop)
        stopItem.target = self
        menu.addItem(stopItem)
        soundItem.title = language.text("Grunts", "Ворчание")
        soundItem.action = #selector(toggleSound)
        soundItem.target = self
        soundItem.state = soundEnabled ? .on : .off
        if !scene.wizard { menu.addItem(soundItem) }
        menu.addItem(withTitle: language.text("Quit", "Выйти"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = PixelArt.menuIcon()
        statusItem.button?.toolTip = DesktopCleaner.name
        statusItem.menu = menu
        start(demo: demo, reviewed: reviewed)
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        pending = []
        window?.orderOut(nil)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard window != nil else { return }
        if phase.isCleaning {
            pending = []
            finish(language.text("The display changed. Cleanup stopped.", "Экран изменился. Уборка остановлена."))
        }
        if let screen = NSScreen.screens.first { positionWindow(on: screen) }
    }

    @objc private func stop() {
        guard phase.isCleaning else { return }
        pending = []
        effort?.stop()
        finish(isDemo ? language.text("Demo stopped.", "Демо остановлено.") : language.text("I stopped. Screenshots in the Trash: \(moved)", "Остановился. Снимков в Корзине: \(moved)"))
    }

    @objc private func toggleSound() {
        soundEnabled.toggle()
        soundItem.state = soundEnabled ? .on : .off
        UserDefaults.standard.set(!soundEnabled, forKey: "soundOff")
        if !soundEnabled {
            sigh?.stop()
            effort?.stop()
        }
    }

    private func positionWindow(on screen: NSScreen) {
        let frame = sceneFrame(on: screen)
        if window.frame != frame {
            window.setFrame(frame, display: false)
        }
        let workArea = screen.visibleFrame.offsetBy(dx: -frame.minX, dy: -frame.minY)
        scene.home = FishingMotion.home(in: workArea)
        scene.show(FishingFrame(feet: scene.home))
    }

    private func sceneFrame(on screen: NSScreen) -> CGRect {
        let visible = screen.visibleFrame
        let left = screen.frame.minX
        return CGRect(x: left, y: visible.minY, width: visible.maxX - left, height: visible.height)
    }

    private func start(demo: Bool, reviewed: [WorkItem]?) {
        guard let screen = NSScreen.screens.first else {
            NSApp.terminate(nil)
            return
        }
        timer?.invalidate()
        isDemo = demo
        pending = []
        moved = 0
        failed = 0
        skipped = 0
        scene.fileImage = nil
        scene.demoIcons = []
        scene.message = ""
        positionWindow(on: screen)
        let arrival = EntranceAndExitMotion(home: scene.home, leftEdge: scene.bounds.minX)
        let work = Result { try reviewed ?? workItems(demo: demo, in: scene.bounds) }
        phase = .arriving(arrival, work)
        scene.show(arrival.arrivalFrame(at: 0))
        status.title = scene.wizard ? language.text("The wizard approaches…", "Маг уже идёт…")
                                   : language.text("Grandpa's on his way…", "Дед уже идёт…")
        if let pack = scene.pack { status.title = language.text(pack.en, pack.ru) }
        stopItem.isEnabled = true
        window.orderFrontRegardless()
        since = ProcessInfo.processInfo.systemUptime
        configureTimer()
    }

    private func workItems(demo: Bool, in area: CGRect) throws -> [WorkItem] {
        if demo {
            let points = [(0.80, 0.72), (0.34, 0.52), (0.66, 0.24)].map {
                CGPoint(x: area.width * $0.0, y: area.height * $0.1)
            }
            let names = (1...3).map { language.text("Screenshot", "Снимок экрана") + " \($0).png" }
            return zip(names, points).map { WorkItem(label: $0.0, file: nil, demoPoint: $0.1) }
        }
        let desktop = try FileManager.default.url(
            for: .desktopDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        )
        return try DesktopPNG.list(in: desktop).map {
            WorkItem(label: $0.url.lastPathComponent, file: $0, demoPoint: nil)
        }
    }

    private func prepare(_ work: Result<[WorkItem], Error>) {
        phase = .gettingReady
        scene.message = language.text("Ahem…", "Кхм…")
        if soundEnabled && !scene.wizard { sigh?.play() }

        do {
            pending = try work.get()[...]
        } catch {
            finish(language.text("I need access to the Desktop folder.", "Нужен доступ к папке «Рабочий стол»."))
            return
        }
        scene.demoIcons = pending.compactMap(\.demoPoint)

        if pending.isEmpty {
            finish(language.text("Ahem… No PNG screenshots to catch.", "Кхм… На рабочем столе нет PNG-снимков."))
            return
        }
        if !isDemo && !finder.hasAccess {
            finish(language.text("I need Accessibility access.", "Нужно разрешение «Универсальный доступ»."))
            return
        }
        since = ProcessInfo.processInfo.systemUptime
        let message = isDemo ? language.text("Ahem… Demo time!", "Кхм… Начинаем демо!") : language.text("Ahem… Screenshots found: \(pending.count)", "Кхм… Нашёл снимков: \(pending.count)")
        scene.message = message
        status.title = message
    }

    private func configureTimer() {
        timer?.invalidate()
        let nextTimer = Timer(timeInterval: 1.0 / 30, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(nextTimer, forMode: .common)
        timer = nextTimer
    }

    @objc private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now - since
        switch phase {
        case .idle:
            break
        case .arriving(let motion, let work):
            scene.show(motion.arrivalFrame(at: elapsed))
            if elapsed >= motion.duration {
                prepare(work)
            }
        case .gettingReady:
            if elapsed >= 0.75 {
                next()
            }
        case .casting(let spell):
            let flash = spell.frame(at: elapsed)
            if flash.hit, scene.demoIcons.contains(spell.target) {
                scene.demoIcons.removeAll { $0 == spell.target }
            }
            scene.show(FishingFrame(feet: spell.feet, spell: flash))
            if elapsed >= spell.end { next() }
        case .fishing(let item, let motion):
            if !didLift && elapsed >= motion.lift {
                didLift = true
                if soundEnabled { effort?.play() }
                lift(item, at: motion.icon)
            }
            guard phase.isCleaning else { return }
            var frame = motion.frame(at: elapsed)
            if !isCarrying { frame.file = nil }
            scene.show(frame)
            if elapsed >= motion.end {
                next()
            }
        case .farewell:
            let departureTime = elapsed - 1.6
            if departureTime >= 0 {
                let motion = EntranceAndExitMotion(home: scene.home, leftEdge: scene.bounds.minX)
                if departureTime >= motion.duration {
                    hideScene()
                } else {
                    if !scene.message.isEmpty { scene.message = "" }
                    scene.show(motion.departureFrame(at: departureTime))
                }
            }
        }
    }

    private func next() {
        do {
            if let item = pending.popFirst() {
                if let file = item.file {
                    guard let location = try iconLocation(for: file) else {
                        skipped += 1
                        phase = .gettingReady
                        return
                    }
                    guard phase.isCleaning else { return }
                    positionWindow(on: location.screen)
                    scene.fileImage = NSWorkspace.shared.icon(forFile: file.url.path)
                    cast(to: location.point, item: item, iconSize: location.size)
                    return
                }
                if let point = item.demoPoint {
                    if scene.wizard {
                        let spell = WizardSpell(feet: scene.home, target: point)
                        phase = .casting(spell)
                        since = ProcessInfo.processInfo.systemUptime
                        scene.message = item.label
                        scene.show(FishingFrame(feet: scene.home, spell: spell.frame(at: 0)))
                    } else {
                        cast(to: point, item: item)
                    }
                    return
                }
            }
        } catch FinderDesktop.LookupError.accessDenied {
            finish(language.text("I need Accessibility access.", "Нужно разрешение «Универсальный доступ»."))
            return
        } catch {
            finish(language.text("I couldn't find the desktop icons.", "Не удалось найти значки рабочего стола."))
            return
        }

        var message = isDemo ? language.text("Phew! Demo complete.", "Уф! Демо окончено.") : language.text("Phew! Screenshots in the Trash: \(moved)", "Уф! Снимков в Корзине: \(moved)")
        if skipped > 0 { message += language.text(" · Skipped: \(skipped)", " · Пропущено: \(skipped)") }
        if failed > 0 { message += language.text(" · Failed: \(failed)", " · Ошибок: \(failed)") }
        offerSchedule = !isDemo && !scheduledLaunch && moved > 0 && failed == 0
            && !UserDefaults.standard.bool(forKey: "didOfferDailySchedule")
        finish(message)
    }

    private func iconLocation(for file: DesktopPNG) throws -> (point: CGPoint, screen: NSScreen, size: CGFloat)? {
        guard file.isUnchanged, let primary = NSScreen.screens.first,
              let frame = try finder.iconFrame(for: file.url) else { return nil }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let point = FinderDesktop.screenPoint(center, primaryFrame: primary.frame)
        guard let screen = NSScreen.screens.first(where: { $0.visibleFrame.contains(point) }) else { return nil }
        let frameOnScreen = sceneFrame(on: screen)
        let local = CGPoint(x: point.x - frameOnScreen.minX, y: point.y - frameOnScreen.minY)
        return (local, screen, max(frame.width, frame.height))
    }

    private func cast(to point: CGPoint, item: WorkItem, iconSize: CGFloat = 52) {
        let motion = FishingMotion(home: scene.home, icon: point, iconSize: iconSize)
        phase = .fishing(item, motion)
        since = ProcessInfo.processInfo.systemUptime
        didLift = false
        isCarrying = false
        scene.message = item.label
        scene.show(motion.frame(at: 0))
    }

    private func lift(_ item: WorkItem, at point: CGPoint) {
        do {
            if let file = item.file {
                guard let location = try iconLocation(for: file), phase.isCleaning,
                      sceneFrame(on: location.screen) == window.frame, location.point == point,
                      try file.moveToTrash() != nil else {
                    skipped += 1
                    scene.message = language.text("That icon moved. I'll skip it.", "Значок переместился. Пропущу.")
                    return
                }
            } else {
                scene.demoIcons.removeAll { $0 == point }
            }
            isCarrying = true
            moved += 1
        } catch {
            failed += 1
            scene.message = language.text("Aw… That one got away.", "Эх… Сорвался.")
        }
    }

    private func finish(_ message: String) {
        pending = []
        scene.demoIcons = []
        scene.fileImage = nil
        status.title = message
        stopItem.isEnabled = false
        if case .arriving(let motion, _) = phase {
            // Walk back from the current entrance pose when interrupted.
            let now = ProcessInfo.processInfo.systemUptime
            let progress = min(motion.duration, max(0, now - since))
            since = now - (1.6 + motion.duration - progress)
            phase = .farewell
            return
        }
        phase = .farewell
        since = ProcessInfo.processInfo.systemUptime
        scene.show(FishingFrame(feet: scene.home, facingLeft: true))
        scene.message = message
    }

    private func hideScene() {
        timer?.invalidate()
        timer = nil
        phase = .idle
        window.orderOut(nil)
        if offerSchedule, case .disabled = try? CleanupScheduler().configuration() {
            UserDefaults.standard.set(true, forKey: "didOfferDailySchedule")
            let prompt = NSAlert()
            prompt.messageText = language.text("Schedule the next cleanup?", "Убирать снимки каждый день?")
            prompt.informativeText = language.text("Files moved to Trash: \(moved). You can restore them in Finder.", "Снимков в Корзине: \(moved). Их можно вернуть через Finder.")
            prompt.addButton(withTitle: language.text("Done", "Готово"))
            prompt.addButton(withTitle: language.text("Set a time…", "Выбрать время…"))
            let timeout = Timer(timeInterval: 15, repeats: false) { _ in
                MainActor.assumeIsolated { NSApp.stopModal(withCode: .alertFirstButtonReturn) }
            }
            RunLoop.main.add(timeout, forMode: .modalPanel)
            let response = prompt.runModal()
            timeout.invalidate()
            if response == .alertSecondButtonReturn { editSchedule() }
        }
        NSApp.terminate(nil)
    }
}

@main
struct DesktopCleaner {
    static let name = "Desktop Cleaner"

    @MainActor
    static func main() throws {
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--write-icon" {
            try PixelArt.writeIcon(to: URL(fileURLWithPath: CommandLine.arguments[2]))
            return
        }

        let app = NSApplication.shared
        let delegate = CleanerApp()
        if CommandLine.arguments.contains("--scheduled") {
            app.setActivationPolicy(.accessory)
        } else {
            app.setActivationPolicy(.regular)
            let menu = NSMenu()
            let appItem = NSMenuItem()
            menu.addItem(appItem)
            let appMenu = NSMenu(title: name)
            let title = AppLanguage.preferred().text("Quit Desktop Cleaner", "Завершить Desktop Cleaner")
            appMenu.addItem(withTitle: title, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            appItem.submenu = appMenu
            app.mainMenu = menu
        }
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
