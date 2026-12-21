import AppKit

@MainActor
final class ScheduleDialog: NSObject {
    private let enabled: NSButton
    private let named: NSButton
    var byName: Bool { named.state == .on }
    private let picker = NSDatePicker()
    private let alert = NSAlert()

    init(time: CleanupScheduler.Time?, language: AppLanguage, notice: String? = nil, byName: Bool = false) {
        named = NSButton(checkboxWithTitle: language.text("Match all by name, including stacks", "По имени, включая снимки в стопках"), target: nil, action: nil)
        enabled = NSButton(checkboxWithTitle: language.text("Clean up every day", "Убирать каждый день"), target: nil, action: nil)
        super.init()
        named.state = byName ? .on : .off
        enabled.state = time == nil ? .off : .on
        enabled.target = self
        enabled.action = #selector(updatePicker)

        let initial = time ?? CleanupScheduler.Time(hour: 20, minute: 0)
        picker.datePickerStyle = .textFieldAndStepper
        picker.datePickerElements = .hourMinute
        picker.timeZone = .gmt
        picker.locale = Locale(identifier: "en_GB")
        picker.dateValue = Date(timeIntervalSinceReferenceDate: Double(initial.hour * 3600 + initial.minute * 60))
        picker.setAccessibilityLabel(language.text("Local cleanup time", "Местное время уборки"))
        updatePicker()

        let label = NSTextField(labelWithString: language.text("Local time", "Местное время"))
        let row = NSStackView(views: [label, picker])
        row.alignment = .centerY
        row.spacing = 10
        let controls = NSStackView(views: [enabled, row, named])
        controls.orientation = .vertical
        controls.alignment = .leading
        controls.spacing = 10
        controls.setFrameSize(controls.fittingSize)

        alert.alertStyle = .informational
        alert.messageText = language.text("Cleanup Schedule", "Расписание уборки")
        alert.informativeText = language.text("Moves matching desktop PNGs to Trash daily, including after sleep or a late login. By default only visible Finder icons are moved. Matching by name includes all matching files without Accessibility.", "Дед перемещает PNG-снимки в Корзину каждый день, в том числе после сна или позднего входа. Обычно он берёт только видимые значки Finder. Режим по имени охватывает все подходящие файлы без доступа к значкам.")
        if let notice { alert.informativeText += "\n\n\(notice)" }
        alert.accessoryView = controls
        alert.addButton(withTitle: language.text("Save", "Сохранить"))
        alert.addButton(withTitle: language.text("Cancel", "Отмена")).keyEquivalent = "\u{1b}"
    }

    var time: CleanupScheduler.Time? {
        guard enabled.state == .on else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = picker.timeZone ?? .gmt
        let hour = calendar.component(.hour, from: picker.dateValue)
        let minute = calendar.component(.minute, from: picker.dateValue)
        return CleanupScheduler.Time(hour: hour, minute: minute)
    }

    func run() -> Bool { alert.runModal() == .alertFirstButtonReturn }

    @objc private func updatePicker() {
        picker.isEnabled = enabled.state == .on
        named.isEnabled = picker.isEnabled
    }
}
