// Apple
import AppKit

// Internal
@testable import Sotto

// Testing
import Testing

@Suite("Overlay")
@MainActor
struct OverlayTests {
    @Test(
        "Stays up while a dictation is under way, and shows each result for a few seconds",
        arguments: [
            (Dictation.Phase.recording, nil),
            (.transcribing, nil),
            (.pasting, nil),
            (.idle, 0),
            (.pasted, 2),
            (.cancelled, 2),
            (.failed("Deepgram failed."), 4),
            (.copied, 5),
        ] as [(Dictation.Phase, TimeInterval?)]
    )
    func lifetime(phase: Dictation.Phase, seconds: TimeInterval?) {
        #expect(Overlay.lifetime(of: phase) == seconds)
    }

    @Test("Never takes focus or clicks from the input Sotto pastes into")
    func panel() {
        _ = NSApplication.shared
        let panel = Overlay().makePanel()
        #expect(panel.ignoresMouseEvents)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(!panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(!panel.isVisible)
    }
}
