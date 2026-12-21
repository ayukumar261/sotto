// Apple
import AppKit

// Internal
@testable import Sotto

// Testing
import Testing

@Suite("Keyboard")
@MainActor
struct KeyboardTests {
    // Constants
    private static let fn: CGKeyCode = 63
    private static let shift: CGKeyCode = 56
    private static let escape: CGKeyCode = 53
    private static let delete: CGKeyCode = 51

    @Test("A tap of Fn on its own starts or stops a dictation")
    func tap() async {
        let (keyboard, taps, _) = watch()
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn, flags: .maskSecondaryFn))
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn))
        await flush()
        #expect(taps() == 1)
    }

    @Test("Fn used with Shift or another key is a shortcut, not a tap")
    func shortcuts() async {
        let (keyboard, taps, _) = watch()
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn, flags: .maskSecondaryFn))
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.shift, flags: [.maskSecondaryFn, .maskShift]))
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn, flags: .maskShift))
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn, flags: .maskSecondaryFn))
        keyboard.handle(.keyDown, event(.keyDown, Self.delete, flags: .maskSecondaryFn))
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn))
        await flush()
        #expect(taps() == 0)
    }

    @Test("A press in progress is forgotten when macOS pauses the event tap")
    func paused() async {
        let (keyboard, taps, _) = watch()
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn, flags: .maskSecondaryFn))
        keyboard.handle(.tapDisabledByTimeout, event(.flagsChanged, Self.fn, flags: .maskSecondaryFn))
        keyboard.handle(.flagsChanged, event(.flagsChanged, Self.fn))
        await flush()
        #expect(taps() == 0)
    }

    @Test("Escape reports a press, and other keys don't")
    func escape() async {
        let (keyboard, _, escapes) = watch()
        keyboard.handle(.keyDown, event(.keyDown, Self.escape))
        keyboard.handle(.keyDown, event(.keyDown, Self.delete))
        await flush()
        #expect(escapes() == 1)
    }

    /// Creates a keyboard monitor without its event tap, counting each Fn tap and Escape press it reports.
    ///
    /// - Returns: the monitor, and functions that give the number of taps and Escape presses so far
    private func watch() -> (keyboard: Keyboard, taps: () -> Int, escapes: () -> Int) {
        let keyboard = Keyboard()
        var taps = 0
        var escapes = 0
        keyboard.onTap = { taps += 1 }
        keyboard.onEscape = { escapes += 1 }
        return (keyboard, { taps }, { escapes })
    }

    /// Makes a keyboard event like those the event tap receives, without posting it.
    ///
    /// - Parameters:
    ///   - type: flagsChanged for a modifier key, or keyDown for any other key
    ///   - keyCode: the virtual key code, such as 63 for Fn
    ///   - flags: the modifier keys held after the event
    /// - Returns: the event
    private func event(_ type: CGEventType, _ keyCode: CGKeyCode, flags: CGEventFlags = []) -> CGEvent {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true)!
        event.type = type
        event.flags = flags
        return event
    }

    /// Waits until the main queue has run the callbacks that `Keyboard` already sent to it.
    private func flush() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }
}
