// Apple
import AppKit

// Internal
import SottoCore

final class Keyboard {
    // Constants
    private static let fnKeyCode: Int64 = 63
    private static let escapeKeyCode: Int64 = 53
    private static let systemDefinedEventType: UInt32 = 14
    private static let otherModifiers: CGEventFlags = [.maskShift, .maskControl, .maskAlternate, .maskCommand]

    var onTap: (() -> Void)?
    var onEscape: (() -> Void)?

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var recognizer = FnTap()

    /// Starts watching the keyboard for a tap of the Fn (Globe) key on its own, if it isn't already.
    ///
    /// It installs a session event tap, which macOS allows only after the user grants Accessibility, so callers
    /// try again after that. Events pass through unchanged. `onTap` is called on the main thread after each
    /// standalone tap, and `onEscape` after each press of Escape.
    ///
    /// - Returns: true when the monitor is running
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }

        // Listen for modifier changes, key presses, and system-defined keys such as the media keys
        let mask =
            (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
            | (CGEventMask(1) << CGEventType.keyDown.rawValue)
            | (CGEventMask(1) << Self.systemDefinedEventType)

        // Create the tap, passing this monitor as user info because a C callback can't capture it
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                if let userInfo {
                    Unmanaged<Keyboard>.fromOpaque(userInfo).takeUnretainedValue().handle(type, event)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
        guard let tap else { return false }

        // Receive events on the main run loop
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    /// Feeds one keyboard event's key code and modifier flags to the recognizer, never its typed text.
    ///
    /// - Parameters:
    ///   - type: what kind of event the tap received
    ///   - event: the event itself
    private func handle(_ type: CGEventType, _ event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // Forget any press in progress and resume, because macOS paused the tap
            recognizer.reset()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        case .flagsChanged:
            let isTap = recognizer.flagsChanged(
                isFnKey: event.getIntegerValueField(.keyboardEventKeycode) == Self.fnKeyCode,
                fnDown: event.flags.contains(.maskSecondaryFn),
                otherModifiers: !event.flags.intersection(Self.otherModifiers).isEmpty
            )
            if isTap { DispatchQueue.main.async { [weak self] in self?.onTap?() } }
        case .keyDown:
            recognizer.otherKeyPressed()
            if event.getIntegerValueField(.keyboardEventKeycode) == Self.escapeKeyCode {
                DispatchQueue.main.async { [weak self] in self?.onEscape?() }
            }
        default:
            recognizer.otherKeyPressed()
        }
    }

    /// Removes the event tap when the monitor goes away.
    deinit {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
    }
}
