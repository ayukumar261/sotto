// Apple
import AppKit
import ApplicationServices

// Internal
import SottoCore

enum Reader {
    // Constants
    private static let timeout: Float = 0.25

    /// Reads the app's name, the window's title, and the text on either side of the cursor.
    ///
    /// Everything comes from Accessibility, so it works only in apps that expose their text, and only the text
    /// nearest the cursor is kept. Each request waits at most `timeout` seconds for a slow app. Password fields
    /// are never read.
    ///
    /// - Parameters:
    ///   - target: the input captured when recording started, or nil if there was none
    /// - Returns: whatever the app exposes, which may be nothing
    static func read(_ target: Target?) -> Context {
        guard let target else { return .empty }
        let appName = NSRunningApplication(processIdentifier: target.pid)?.localizedName
        guard let element = target.element else { return Context(appName: appName) }
        AXUIElementSetMessagingTimeout(element, timeout)

        // Name the window, which often names the document
        let windowTitle = self.element(kAXWindowAttribute, of: element).flatMap { string(kAXTitleAttribute, of: $0) }

        // Stop before the text when the input is a password field
        guard string(kAXSubroleAttribute, of: element) != kAXSecureTextFieldSubrole else {
            return Context(appName: appName, windowTitle: windowTitle)
        }

        // Read the text on either side of the cursor
        let (before, after) = textAroundCursor(in: element)
        return Context(appName: appName, windowTitle: windowTitle, textBefore: before, textAfter: after)
    }

    /// Reads the text before and after the cursor, or the selection the paste will replace.
    ///
    /// It asks for just the ranges near the cursor first, so a long document isn't copied in full. Apps that
    /// don't answer range requests give their whole value, which is then cut at the cursor.
    ///
    /// - Parameters:
    ///   - element: the focused input
    /// - Returns: the text on each side, empty where the app exposes none
    private static func textAroundCursor(in element: AXUIElement) -> (before: String, after: String) {
        // Count all of the input's text as before the cursor when the app reports no cursor position
        guard let selection = range(kAXSelectedTextRangeAttribute, of: element) else {
            return (string(kAXValueAttribute, of: element) ?? "", "")
        }
        let cursor = selection.location
        let selectionEnd = selection.location + selection.length

        // Ask for just the text near the cursor
        let beforeStart = max(0, cursor - Context.maxTextBefore)
        let total = int(kAXNumberOfCharactersAttribute, of: element)
        let afterLength = total.map { min(Context.maxTextAfter, max(0, $0 - selectionEnd)) }
        let before = text(in: element, location: beforeStart, length: cursor - beforeStart)
        let after = text(in: element, location: selectionEnd, length: afterLength ?? Context.maxTextAfter)
        if before != nil || after != nil { return (before ?? "", after ?? "") }

        // Cut the whole value at the cursor instead
        guard let value = string(kAXValueAttribute, of: element) else { return ("", "") }
        return cut(value, at: selection)
    }

    /// Cuts an input's whole text at the cursor, leaving out the selection that the paste will replace.
    ///
    /// Positions count UTF-16 units, as Accessibility does, and any that fall outside the text are moved inside it.
    ///
    /// - Parameters:
    ///   - value: the input's whole text
    ///   - selection: the cursor, or the selection the paste will replace
    /// - Returns: the text on each side of the selection
    static func cut(_ value: String, at selection: CFRange) -> (before: String, after: String) {
        let text = value as NSString
        let start = min(max(0, selection.location), text.length)
        let end = min(max(start, selection.location + selection.length), text.length)
        return (text.substring(to: start), text.substring(from: end))
    }

    /// Reads part of an input's text through the string-for-range attribute.
    ///
    /// - Parameters:
    ///   - element: the focused input
    ///   - location: where the range starts, in UTF-16 units
    ///   - length: how long the range is, in UTF-16 units
    /// - Returns: the text in the range, an empty string for an empty range, or nil if the app doesn't answer
    private static func text(in element: AXUIElement, location: Int, length: Int) -> String? {
        guard length > 0 else { return "" }
        var range = CFRange(location: location, length: length)
        guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
        var value: CFTypeRef?
        let result = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            parameter,
            &value
        )
        guard result == .success else { return nil }
        return value as? String
    }

    /// Reads an Accessibility attribute that holds text.
    ///
    /// - Parameters:
    ///   - attribute: the attribute's name
    ///   - element: the element to ask
    /// - Returns: the text, or nil if the attribute is missing or holds something else
    private static func string(_ attribute: String, of element: AXUIElement) -> String? {
        copy(attribute, of: element) as? String
    }

    /// Reads an Accessibility attribute that holds a whole number.
    ///
    /// - Parameters:
    ///   - attribute: the attribute's name
    ///   - element: the element to ask
    /// - Returns: the number, or nil if the attribute is missing or holds something else
    private static func int(_ attribute: String, of element: AXUIElement) -> Int? {
        (copy(attribute, of: element) as? NSNumber)?.intValue
    }

    /// Reads an Accessibility attribute that holds another element, such as an input's window.
    ///
    /// - Parameters:
    ///   - attribute: the attribute's name
    ///   - element: the element to ask
    /// - Returns: the other element, or nil if the attribute is missing or holds something else
    private static func element(_ attribute: String, of element: AXUIElement) -> AXUIElement? {
        guard let value = copy(attribute, of: element), CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return (value as! AXUIElement)
    }

    /// Reads an Accessibility attribute that holds a range of text, such as the selection.
    ///
    /// - Parameters:
    ///   - attribute: the attribute's name
    ///   - element: the element to ask
    /// - Returns: the range, or nil if the attribute is missing or holds something else
    private static func range(_ attribute: String, of element: AXUIElement) -> CFRange? {
        guard let value = copy(attribute, of: element), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(value as! AXValue, .cfRange, &range) else { return nil }
        return range
    }

    /// Copies the raw value of an Accessibility attribute.
    ///
    /// - Parameters:
    ///   - attribute: the attribute's name
    ///   - element: the element to ask
    /// - Returns: the value, or nil if the app doesn't provide it
    private static func copy(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }
}
