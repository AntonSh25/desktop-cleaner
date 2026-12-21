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
    private var home: HomeWindow?
    private let updates = UpdateController()
    private var byName = false
    private var sessionLock: FileHandle?
    private var screenFrames: [CGRect] = []
    private let scheduler: CleanupScheduler
    private let desktop: URL

    init(scheduler: CleanupScheduler = CleanupScheduler(),
         desktop: URL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]) {
        self.scheduler = scheduler
        self.desktop = desktop
        super.init()
    }

    private let defaults = UserDefaults.standard
    private let scheduledLaunch = CommandLine.arguments.contains("--scheduled")

    func applicationDidFinishLaunching(_ notification: Notification) {
        if scheduledLaunch {
            runScheduled()
            return
        }
        if CommandLine.arguments.contains("--demo") || CommandLine.arguments.contains("--wizard-demo") {
            scene.wizard = CommandLine.arguments.contains("--wizard-demo")
            beginSession(demo: true)
            return
        }
        chooseSession()
        if CommandLine.arguments.contains("--updated") {
            home?.summary.stringValue = language.text("Updated. Check Permissions before cleaning.",
                                                       "Обновление готово. Проверьте доступы перед уборкой.")
            return
        }
        checkUpdatesAutomatically()
        do {
            try LegacySchedule().remove()
            try scheduler.migrateLegacyIfLoaded()
            refreshSchedule()
        } catch {
            home?.summary.stringValue = language.text("Schedule needs attention. ", "Проверьте расписание. ") + error.localizedDescription
        }
    }

    private func checkUpdatesAutomatically() {
        guard let home, updates.shouldCheck else { return }
        updates.check(window: home, language: language, automatic: true)
    }

    @objc func checkUpdates() {
        guard let home, case .idle = phase, !updates.installing else { return }
        updates.check(window: home, language: language, automatic: false)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        updates.installing ? .terminateCancel : .terminateNow
    }

    private func runScheduled() {
        do {
            let now = Date()
            guard try scheduler.due(now: now, lastRun: defaults.object(forKey: "dailyStart") as? Date) else {
                NSApp.terminate(nil)
                return
            }
            byName = try scheduler.byName()
            defaults.set(now, forKey: "dailyStart")
            record(language.text("Started", "Уборка началась"))
            // Give the desktop a chance to appear after login or wake.
            waitForDesktop(attempts: 300, scheduledDay: now)
        } catch {
            record(language.text("Check the schedule", "Проверьте расписание"))
            NSApp.terminate(nil)
        }
    }

    private func waitForDesktop(attempts: Int, scheduledDay: Date) {
        guard Calendar.current.isDateInToday(scheduledDay) else {
            record(language.text("Missed run expired.", "Пропущенный запуск отменён."))
            NSApp.terminate(nil)
            return
        }
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        if NSScreen.screens.isEmpty || session?["CGSSessionScreenIsLocked"] as? Bool == true ||
            NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").isEmpty {
            guard attempts > 0 else {
                record(language.text("Desktop unavailable. Try manually.", "Рабочий стол недоступен. Запустите вручную."))
                NSApp.terminate(nil)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.waitForDesktop(attempts: attempts - 1, scheduledDay: scheduledDay) }
            return
        }
        beginSession(demo: false)
    }

    private func record(_ message: String) {
        defaults.set(message, forKey: "dailyResult")
        DistributedNotificationCenter.default().postNotificationName(
            .init("local.antonsatasov.desktop-cleaner.updated"), object: nil, userInfo: nil, deliverImmediately: true)
    }

    func chooseSession() {
        let panel = HomeWindow(language: language, owner: self)
        if let home {
            panel.setFrameOrigin(home.frame.origin)
            let selected = home.picker.indexOfSelectedItem
            if selected >= 0 && selected < panel.picker.numberOfItems { panel.picker.selectItem(at: selected) }
            home.orderOut(nil)
        } else {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(refreshSchedule),
                name: .init("local.antonsatasov.desktop-cleaner.updated"), object: nil)
        }
        home = panel
        panel.summary.stringValue = language.text(
            "You’ll see a list before anything moves to the Trash.",
            "Сначала проверьте список. Перенос в Корзину нужно подтвердить.")
        refreshSchedule()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if case .idle = phase { home?.reloadPacks(language) }
        refreshSchedule()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { home != nil }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let home {
            home.deminiaturize(nil)
            home.makeKeyAndOrderFront(nil)
        }
        return true
    }

    @objc private func refreshSchedule() {
        guard let home else { return }
        let config = try? scheduler.configuration()
        switch config {
        case .scheduled(let time):
            home.next.stringValue = nextRunDescription(time) ?? time.formatted
        case .disabled:
            home.next.stringValue = language.text("Off", "Выключена")
        default:
            home.next.stringValue = language.text("Inactive · review schedule", "Неактивна · проверьте расписание")
        }
        if let date = defaults.object(forKey: "dailyStart") as? Date, let message = defaults.string(forKey: "dailyResult") {
            home.history.stringValue = DateFormatter.localizedString(from: date, dateStyle: .short, timeStyle: .short) + " · " + message
        } else {
            home.history.stringValue = language.text("You can quit the app after setting a time.", "После настройки приложение можно закрыть. Дед придёт сам.")
        }
        if case .scheduled = config, (try? scheduler.byName()) == false, !finder.hasAccess {
            home.history.stringValue = language.text("Finder icons unavailable · check Permissions. ", "Нет доступа к значкам. Нажмите «Доступы». ") + home.history.stringValue
        }
        home.next.toolTip = home.next.stringValue
        home.history.toolTip = home.history.stringValue
    }

    @objc func switchLanguage() {
        language = language == .ru ? .en : .ru
        language.save()
        chooseSession()
    }

    @objc func playDemo() {
        guard let home, case .idle = phase else { return }
        let selected = home.picker.indexOfSelectedItem
        scene.pack = selected >= 2 ? home.packs[selected - 2] : nil
        scene.wizard = selected != 0
        beginSession(demo: true)
    }

    @objc func checkAccess() {
        let alert = NSAlert()
        alert.messageText = language.text("Cleanup permissions", "Разрешения для уборки")
        let desktopAccess: String
        do {
            let count = try DesktopPNG.list(in: desktop).count
            desktopAccess = language.text("Desktop available · matches: \(count)", "Рабочий стол доступен · снимков: \(count)")
        } catch {
            desktopAccess = language.text("Allow Desktop access in Privacy & Security → Files and Folders.",
                                          "Разрешите доступ к рабочему столу в разделе «Конфиденциальность и безопасность» → «Файлы и папки».")
        }
        let trusted = finder.hasAccess
        let icons = trusted ? language.text("Finder icons available.", "Значки Finder доступны.")
            : language.text("Enable Desktop Cleaner in Accessibility for visible icons. Name matching works without this permission.",
                            "Для видимых значков включите Desktop Cleaner в разделе «Универсальный доступ». Режим по имени работает без этого разрешения.")
        alert.informativeText = desktopAccess + "\n\n" + icons
        alert.addButton(withTitle: language.text("Done", "Готово"))
        if !trusted { alert.addButton(withTitle: language.text("Request access", "Запросить доступ")) }
        if alert.runModal() == .alertSecondButtonReturn { _ = finder.requestAccess() }
        refreshSchedule()
    }

    @objc func cleanUp() {
        guard case .idle = phase, let items = manualCleanupPreview() else { return }
        scene.pack = nil
        scene.wizard = false
        beginSession(demo: false, reviewed: items)
    }

    private func prepareOverlay() {
        if window != nil { return }
        window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = scene
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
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
        let list = NSScrollView(frame: NSRect(x: 0, y: 0, width: 360, height: 124))
        list.hasVerticalScroller = true
        list.borderType = .bezelBorder
        let names = NSTextView(frame: list.contentView.bounds)
        names.isEditable = false
        names.isVerticallyResizable = true
        names.autoresizingMask = [.width]
        names.textContainer?.widthTracksTextView = true
        names.textContainerInset = NSSize(width: 4, height: 6)
        names.string = items.map(\.label).joined(separator: "\n")
        list.documentView = names
        let named = NSButton(checkboxWithTitle: language.text("All listed files, including stacks", "Все из списка, включая стопки"), target: nil, action: nil)
        named.identifier = .init("matchByName")
        let controls = NSStackView(views: [list, named])
        controls.orientation = .vertical
        controls.alignment = .leading
        list.widthAnchor.constraint(equalToConstant: 360).isActive = true
        list.heightAnchor.constraint(equalToConstant: 124).isActive = true
        controls.setFrameSize(controls.fittingSize)
        alert.accessoryView = controls
        alert.informativeText = language.text(
            "Only visible icons are moved by default. Check the box to move every listed file by name without Accessibility. Restore from Trash in Finder.",
            "Обычно дед берёт только видимые значки. С галочкой в Корзину попадут все файлы из списка по имени, без доступа к значкам. Вернуть их можно через Finder.")
        alert.addButton(withTitle: language.text("Cancel", "Отмена")).keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: language.text("Move to Trash", "Переместить в Корзину"))
        guard alert.runModal() == .alertSecondButtonReturn else { return nil }
        byName = named.state == .on
        if !byName && !finder.hasAccess {
            let access = NSAlert()
            access.messageText = language.text("Allow access to Finder icons", "Разрешите доступ к значкам Finder")
            access.informativeText = language.text(
                "Enable Desktop Cleaner in Privacy & Security → Accessibility. Then return here and click Continue.",
                "Включите Desktop Cleaner в разделе «Конфиденциальность и безопасность» → «Универсальный доступ». Вернитесь сюда и нажмите «Продолжить».")
            access.addButton(withTitle: language.text("Continue", "Продолжить"))
            access.addButton(withTitle: language.text("Cancel", "Отмена")).keyEquivalent = "\u{1b}"
            _ = finder.requestAccess()
            guard access.runModal() == .alertFirstButtonReturn else { return nil }
            guard finder.hasAccess else {
                home?.summary.stringValue = language.text("Access is still off. Check Accessibility and reopen the app.",
                                                         "Доступ не выдан. Проверьте «Универсальный доступ» и откройте приложение заново.")
                return nil
            }
        }
        return items
    }

    @objc func editSchedule() {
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
            let dialog = ScheduleDialog(time: time, language: language, notice: notice, byName: try scheduler.byName())
            if dialog.run() {
                let chosen = dialog.time
                let path = Bundle.main.bundlePath
                if chosen != nil && (path.contains("/AppTranslocation/") || path.hasPrefix("/Volumes/")) {
                    home?.summary.stringValue = language.text("Copy the app to Applications and launch it there before scheduling.",
                                                             "Скопируйте приложение в «Программы» и откройте оттуда перед настройкой расписания.")
                    return
                }
                try scheduler.save(chosen, byName: dialog.byName)
                refreshSchedule()
                home?.summary.stringValue = chosen == nil ? language.text("Schedule disabled.", "Расписание выключено.")
                    : language.text("Saved. You can quit Desktop Cleaner.", "Сохранено. Теперь приложение можно закрыть.")
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = language.text("Could not update the schedule", "Не удалось обновить расписание")
            alert.runModal()
        }
    }

    private func nextRunDescription(_ time: CleanupScheduler.Time) -> String? {
        var after = Date()
        if let last = defaults.object(forKey: "dailyStart") as? Date, Calendar.current.isDateInToday(last),
           let tomorrow = Calendar.current.dateInterval(of: .day, for: after)?.end {
            after = tomorrow.addingTimeInterval(-1)
        }
        guard let date = time.nextRun(after: after) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language == .ru ? "ru_RU" : "en_US")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return language.text("Next cleanup: ", "Следующая уборка: ") + formatter.string(from: date)
    }

    @objc func openCharacters() {
        do {
            try FileManager.default.createDirectory(at: CharacterPack.directory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(CharacterPack.directory)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func beginSession(demo: Bool, reviewed: [WorkItem]? = nil) {
        prepareOverlay()
        // One window is reused, including when a cleanup follows a foreground demo.
        let desktop = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.level = demo ? .floating : desktop
        if !demo {
            do {
                let root = CharacterPack.directory.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let fd = open(root.appendingPathComponent("cleanup.lock").path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
                guard fd >= 0 else { throw POSIXError(.EACCES) }
                let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
                guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw POSIXError(.EWOULDBLOCK) }
                sessionLock = handle
            } catch {
                let message = language.text("Cleanup busy or unavailable. Try again.", "Уборка занята или недоступна. Попробуйте ещё раз.")
                home?.summary.stringValue = message
                if scheduledLaunch { record(message); NSApp.terminate(nil) }
                return
            }
        }
        home?.setBusy(true)
        home?.summary.stringValue = demo ? language.text("Demo · Your files are safe.", "Идёт демо. Ваши файлы останутся на месте.")
                                        : language.text("Cleaning up…", "Идёт уборка…")
        if statusItem != nil {
            statusItem.menu?.removeAllItems()
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(status)
        status.isEnabled = false
        menu.addItem(.separator())
        stopItem.title = demo ? language.text("Stop Demo", "Остановить демо")
                              : language.text("Stop Cleanup", "Остановить уборку")
        stopItem.image = NSImage(systemSymbolName: "stop.circle", accessibilityDescription: nil)
        stopItem.action = #selector(stop)
        stopItem.target = self
        menu.addItem(stopItem)
        soundItem.title = language.text("Grandpa’s voice", "Ворчание деда")
        soundItem.image = NSImage(systemSymbolName: "speaker.wave.2", accessibilityDescription: nil)
        soundItem.action = #selector(toggleSound)
        soundItem.target = self
        soundItem.state = soundEnabled ? .on : .off
        if !scene.wizard { menu.addItem(soundItem) }
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: language.text("Quit Desktop Cleaner", "Выйти из Desktop Cleaner"),
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        quit.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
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
        let frames = NSScreen.screens.map(\.frame)
        guard window != nil, frames != screenFrames else { return }
        screenFrames = frames
        if phase.isCleaning {
            pending = []
            finish(language.text("The display changed. Cleanup stopped.", "Экран изменился. Уборка остановлена."))
        }
        if let screen = NSScreen.screens.first { positionWindow(on: screen) }
    }

    @objc func stop() {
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
        screenFrames = NSScreen.screens.map(\.frame)
        guard let screen = NSScreen.screens.first else {
            sessionLock = nil
            home?.setBusy(false)
            if scheduledLaunch { record(language.text("No display available.", "Экран недоступен.")) }
            if home == nil { NSApp.terminate(nil) }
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
        if !isDemo && !byName && !finder.hasAccess {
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
                    if byName {
                        scene.fileImage = NSWorkspace.shared.icon(forFile: file.url.path)
                        let point = CGPoint(x: scene.bounds.width * 0.78, y: scene.bounds.height * 0.58)
                        scene.demoIcons = [point]
                        cast(to: point, item: item)
                        return
                    }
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
        if !isDemo && !byName && skipped > 0 && moved == 0 && failed == 0 {
            message = language.text("No visible icons. Expand stacks or try matching by name.",
                                    "Значки не видны. Раскройте стопки или выберите уборку по имени.")
        }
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
                if byName {
                    scene.demoIcons = []
                } else {
                    guard let location = try iconLocation(for: file), sceneFrame(on: location.screen) == window.frame,
                          location.point == point else {
                        skipped += 1
                        return
                    }
                }
                guard phase.isCleaning, try file.moveToTrash() != nil else {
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
        home?.summary.stringValue = message
        if scheduledLaunch { record(message) }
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
        sessionLock = nil
        statusItem.menu?.removeAllItems()
        NSStatusBar.system.removeStatusItem(statusItem)
        statusItem = nil
        guard let home else {
            NSApp.terminate(nil)
            return
        }
        home.setBusy(false)
        refreshSchedule()
    }
}

#if !WINDOW_TESTS
@main
#endif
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
