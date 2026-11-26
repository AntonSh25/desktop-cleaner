import AppKit

@MainActor
final class ScheduleDialog: NSObject {
    private let enabled = NSButton(checkboxWithTitle: "Clean Up Every Day", target: nil, action: nil)
    private let picker = NSDatePicker()
    private let alert = NSAlert()

    init(time: CleanupScheduler.Time?, notice: String? = nil) {
        super.init()
        enabled.state = time == nil ? .off : .on
        enabled.target = self
        enabled.action = #selector(updatePicker)

        let initial = time ?? CleanupScheduler.Time(hour: 20, minute: 0)
        picker.datePickerStyle = .textFieldAndStepper
        picker.datePickerElements = .hourMinute
        picker.timeZone = .gmt
        picker.locale = Locale(identifier: "en_GB")
        picker.dateValue = Date(timeIntervalSinceReferenceDate: Double(initial.hour * 3600 + initial.minute * 60))
        picker.setAccessibilityLabel("Local cleanup time")
        updatePicker()

        let label = NSTextField(labelWithString: "Local time")
        let row = NSStackView(views: [label, picker])
        row.alignment = .centerY
        row.spacing = 10
        let controls = NSStackView(views: [enabled, row])
        controls.orientation = .vertical
        controls.alignment = .leading
        controls.spacing = 10
        controls.setFrameSize(controls.fittingSize)

        alert.alertStyle = .informational
        alert.messageText = "Cleanup Schedule"
        alert.informativeText = "Grandpa moves desktop PNG screenshots to the Trash, even after you quit the app."
        if let notice { alert.informativeText += "\n\n\(notice)" }
        alert.accessoryView = controls
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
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

    @objc private func updatePicker() { picker.isEnabled = enabled.state == .on }
}
