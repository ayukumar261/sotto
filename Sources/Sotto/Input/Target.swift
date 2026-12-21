// Apple
import AppKit
import ApplicationServices

struct Target {
    let pid: pid_t
    let element: AXUIElement?

    /// Captures the frontmost app and its focused element, to remember where a dictation started.
    ///
    /// - Returns: the app's process ID and its focused element if it exposes one, or nil when no app is in front
    static func capture() -> Target? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return Target(pid: app.processIdentifier, element: focusedElement(pid: app.processIdentifier))
    }

    /// Checks whether the same app is in front and the same element has focus.
    ///
    /// Sotto pastes only when this is true. Inputs are compared through Accessibility, so an app that doesn't
    /// expose its focused element can never be confirmed and always gets a copy.
    ///
    /// - Returns: true when it is safe to paste into this input
    var isStillFocused: Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return false }
        guard let element, let current = Self.focusedElement(pid: pid) else { return false }
        return CFEqual(element, current)
    }

    /// Asks an app for its focused element through Accessibility.
    ///
    /// - Parameters:
    ///   - pid: the app's process ID
    /// - Returns: the focused element, or nil if the app doesn't report one
    private static func focusedElement(pid: pid_t) -> AXUIElement? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            AXUIElementCreateApplication(pid),
            kAXFocusedUIElementAttribute as CFString,
            &value
        )
        guard result == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }
}
