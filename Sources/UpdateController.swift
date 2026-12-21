import AppKit

@MainActor
final class UpdateController {
    private let defaults = UserDefaults.standard
    private let automaticKey = "disableAutomaticUpdateChecks"
    private let dateKey = "lastUpdateCheck"
    private var checking = false
    private var manualRequest = false
    private(set) var installing = false

    var shouldCheck: Bool {
        guard !defaults.bool(forKey: automaticKey) else { return false }
        guard let last = defaults.object(forKey: dateKey) as? Date else { return true }
        return Date().timeIntervalSince(last) >= 86400 || last > Date()
    }

    func check(window: HomeWindow, language: AppLanguage, automatic: Bool) {
        guard !installing, let current = AppUpdate.installedVersion else { return }
        if !automatic {
            manualRequest = true
            window.summary.stringValue = language.text("Checking GitHub for updates…", "Проверяю обновления на GitHub…")
        }
        guard !checking else { return }
        checking = true
        if automatic { defaults.set(Date(), forKey: dateKey) }
        Task {
            let result: Result<UpdateManifest, Error>
            do { result = .success(try await AppUpdate.latest()) }
            catch { result = .failure(error) }
            let manual = manualRequest
            manualRequest = false
            checking = false
            let text = language.text
            if manual && window.canOfferUpdate {
                window.summary.stringValue = text("Installed version \(current)", "Установлена версия \(current)")
            }
            guard window.isVisible, NSApp.modalWindow == nil, window.canOfferUpdate else { return }
            if !manual && (!NSApp.isActive || !window.isKeyWindow) { return }
            let alert = NSAlert()
            var offer: UpdateManifest?
            do {
                let release = try result.get()
                let available = try release.isNewer(than: current)
                defaults.set(Date(), forKey: dateKey)
                if available {
                    offer = release
                    alert.messageText = text("Desktop Cleaner \(release.version) is available",
                                             "Доступен Desktop Cleaner \(release.version)")
                    alert.informativeText = text(release.en, release.ru) + "\n\n" + text(
                        "Version \(current) is installed. Build the update on this Mac and restart?",
                        "Сейчас установлена версия \(current). Собрать обновление на этом Mac и перезапустить Деда?")
                    alert.addButton(withTitle: text("Update and restart", "Обновить и перезапустить"))
                    alert.addButton(withTitle: text("Later", "Позже")).keyEquivalent = "\u{1b}"
                } else {
                    guard manual else { return }
                    alert.messageText = text("Desktop Cleaner \(current) is up to date", "Установлена актуальная версия \(current)")
                }
            } catch {
                guard manual else { return }
                alert.messageText = text("Couldn’t check for updates", "Не удалось проверить обновления")
                alert.informativeText = message(for: error, language: language)
            }
            if offer == nil { alert.addButton(withTitle: text("Done", "Готово")) }
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = text("Check on launch, once a day", "Проверять при запуске раз в день")
            alert.suppressionButton?.state = defaults.bool(forKey: automaticKey) ? .off : .on
            let response = alert.runModal()
            defaults.set(alert.suppressionButton?.state == .off, forKey: automaticKey)
            guard let offer, response == .alertFirstButtonReturn, window.canOfferUpdate else { return }
            await install(offer, current: current, window: window, language: language)
        }
    }

    private func install(_ offer: UpdateManifest, current: String, window: HomeWindow, language: AppLanguage) async {
        installing = true
        window.setUpdating(true)
        let text = language.text
        let app = Bundle.main.bundleURL
        do {
            window.summary.stringValue = text("Downloading version \(offer.version)…", "Скачиваю версию \(offer.version)…")
            let data = try await AppUpdate.sources(for: offer)
            window.summary.stringValue = text("Verifying and building on your Mac…", "Проверяю и собираю обновление на вашем Mac…")
            let candidate = try await Task.detached(priority: .userInitiated) {
                try AppUpdate.prepare(offer, data: data, app: app, current: current)
            }.value
            window.summary.stringValue = text("Opening the new version…", "Запускаю новую версию…")
            let lock = CharacterPack.directory.deletingLastPathComponent().appendingPathComponent("cleanup.lock")
            try await AppUpdate.replace(app: app, current: current, candidate: candidate, expected: offer.version,
                                        lock: lock, launch: AppUpdate.launch)
            installing = false
            NSApp.terminate(nil)
        } catch {
            installing = false
            window.setUpdating(false)
            let alert = NSAlert()
            alert.messageText = text("Update failed", "Обновление не установлено")
            alert.informativeText = message(for: error, language: language)
            window.summary.stringValue = alert.messageText
            alert.runModal()
        }
    }

    private func message(for error: Error, language: AppLanguage) -> String {
        let text = language.text
        switch error {
        case UpdateError.untrusted:
            return text("Verification failed. No files were installed.", "Проверка подлинности не прошла. Файлы не установлены.")
        case UpdateError.restart:
            return text("The new version didn’t start. Restored the previous one.", "Новая версия не запустилась. Вернул прежнюю.")
        case UpdateError.recovery(let url):
            return text("Couldn’t restore the previous version. Backup saved at", "Не удалось вернуть старую версию. Резервная копия") + "\n" + url.path
        case UpdateError.busy:
            return text("Wait for cleanup to finish and try again.", "Дождитесь окончания уборки и попробуйте снова.")
        case UpdateError.unsupported:
            return text("Check the installed version and location.", "Проверьте версию и расположение приложения.")
        case UpdateError.download, is URLError:
            return text("Check your internet connection and try again.", "Проверьте подключение к интернету и повторите попытку.")
        default:
            return text("Check Command Line Tools, disk space and write access.", "Проверьте Command Line Tools, место на диске и права на запись.")
        }
    }
}
