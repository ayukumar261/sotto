// Apple
import AppKit
import ApplicationServices

enum Paster {
    // Constants
    private static let modifiers: CGEventFlags = [
        .maskControl, .maskAlternate, .maskCommand, .maskShift, .maskSecondaryFn,
    ]
    private static let releaseChecks = 30
    private static let releaseCheckInterval: UInt64 = 50_000_000
    private static let restoreDelay: UInt64 = 900_000_000
    private static let vKeyCode: CGKeyCode = 9

    /// Pastes the text if it is still safe to, and otherwise copies it.
    ///
    /// The steps are:
    ///  1. Give the user up to a second and a half to let go of any modifier keys.
    ///  2. Put the text on the clipboard, keeping a copy of what was there.
    ///  3. Press Command-V if Sotto has Accessibility and the original input still has focus.
    ///  4. Restore the previous clipboard, unless the user copied something new meanwhile.
    ///
    /// It never activates another app or presses Return. When it can't confirm that pasting is safe, it leaves
    /// the transcript on the clipboard for the user to paste.
    ///
    /// - Parameters:
    ///   - text: the transcript
    ///   - target: the input captured when recording started, or nil if there was none
    ///   - pasteboard: the clipboard to use, which is the general one unless a test passes its own
    /// - Returns: true when the text was pasted, or false when it was left on the clipboard
    /// - Throws: CancellationError if the dictation is cancelled before the text is placed
    @MainActor
    static func insert(_ text: String, into target: Target?, pasteboard: NSPasteboard = .general) async throws -> Bool {
        // Give the user a moment to let go of any modifier keys
        for _ in 0..<releaseChecks {
            guard modifiersHeld else { break }
            try await Task.sleep(nanoseconds: releaseCheckInterval)
        }
        try Task.checkCancellation()

        // Put the text on the clipboard, keeping a copy of what was there
        let previous = snapshot(of: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let changeCount = pasteboard.changeCount

        // Leave the text on the clipboard unless pasting is safe
        guard AXIsProcessTrusted(), target?.isStillFocused == true, !modifiersHeld,
            let source = CGEventSource(stateID: .privateState),
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        else { return false }

        // Press Command-V
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)

        // Wait for the app to read the clipboard, then restore it unless the user copied something since
        try? await Task.sleep(nanoseconds: restoreDelay)
        if pasteboard.changeCount == changeCount { restore(previous, to: pasteboard) }
        return true
    }

    /// Checks whether any modifier key, including Fn, is held right now.
    ///
    /// - Returns: true while at least one modifier key is down
    private static var modifiersHeld: Bool {
        !CGEventSource.flagsState(.combinedSessionState).intersection(modifiers).isEmpty
    }

    /// Copies everything on a pasteboard, so it can be put back later.
    ///
    /// Every type of every item is copied, so rich text, images, and files come back exactly as they were.
    ///
    /// - Parameters:
    ///   - pasteboard: the pasteboard to copy
    /// - Returns: a copy of each item, which is empty for an empty pasteboard
    static func snapshot(of pasteboard: NSPasteboard) -> [NSPasteboardItem] {
        pasteboard.pasteboardItems?.map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        } ?? []
    }

    /// Replaces a pasteboard's contents with a copy taken earlier.
    ///
    /// - Parameters:
    ///   - items: the copy from `snapshot(of:)`
    ///   - pasteboard: the pasteboard to restore, usually the one copied
    static func restore(_ items: [NSPasteboardItem], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        if !items.isEmpty { pasteboard.writeObjects(items) }
    }
}
