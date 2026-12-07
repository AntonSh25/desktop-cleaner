import AppKit
import ApplicationServices

final class FinderDesktop {
    enum LookupError: Error {
        case accessDenied
        case unavailable
    }

    private var lastIcon: (file: URL, element: AXUIElement)?

    var hasAccess: Bool { AXIsProcessTrusted() }

    func requestAccess() -> Bool {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    func iconFrame(for file: URL) throws -> CGRect? {
        guard AXIsProcessTrusted() else { throw LookupError.accessDenied }
        if let lastIcon, lastIcon.file == file, matches(lastIcon.element, file), let frame = frame(of: lastIcon.element) {
            return frame
        }

        lastIcon = nil
        guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
        else { throw LookupError.unavailable }
        let application = AXUIElementCreateApplication(finder.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.6)
        let windows = attribute(application, kAXWindowsAttribute) as? [AXUIElement] ?? []
        let directChildren = attribute(application, kAXChildrenAttribute) as? [AXUIElement] ?? []

        for root in windows + directChildren where role(of: root) == kAXScrollAreaRole {
            if let found = findIcon(in: root, file: file, depth: 0) {
                lastIcon = (file, found.element)
                return found.frame
            }
        }
        return nil
    }

    static func screenPoint(_ finderPoint: CGPoint, primaryFrame: CGRect) -> CGPoint {
        CGPoint(x: primaryFrame.minX + finderPoint.x, y: primaryFrame.maxY - finderPoint.y)
    }

    private func findIcon(in root: AXUIElement, file: URL, depth: Int) -> (element: AXUIElement, frame: CGRect)? {
        guard depth < 7 else { return nil }
        let children = attribute(root, kAXVisibleChildrenAttribute) as? [AXUIElement]
            ?? attribute(root, kAXChildrenAttribute) as? [AXUIElement]
            ?? []
        for child in children {
            switch role(of: child) {
            case kAXImageRole, "AXIcon":
                if matches(child, file), let iconFrame = frame(of: child) { return (child, iconFrame) }
            case kAXGroupRole, kAXScrollAreaRole, kAXListRole:
                if let found = findIcon(in: child, file: file, depth: depth + 1) { return found }
            default:
                continue
            }
        }
        return nil
    }

    private func matches(_ icon: AXUIElement, _ file: URL) -> Bool {
        if let url = attribute(icon, kAXURLAttribute) as? URL {
            return url.isFileURL && url.resolvingSymlinksInPath().path == file.resolvingSymlinksInPath().path
        }
        let fileName = attribute(icon, "AXFilename") as? String ?? attribute(icon, kAXTitleAttribute) as? String
        return fileName == file.lastPathComponent
    }

    private func frame(of icon: AXUIElement) -> CGRect? {
        guard let position = attribute(icon, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = attribute(icon, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var origin = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions),
              origin.x.isFinite, origin.y.isFinite, dimensions.width.isFinite, dimensions.height.isFinite,
              dimensions.width > 0, dimensions.height > 0 else { return nil }
        return CGRect(origin: origin, size: dimensions)
    }

    private func role(of element: AXUIElement) -> String? {
        attribute(element, kAXRoleAttribute) as? String
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
}
