// Apple
import AppKit
import SwiftUI

@MainActor
final class Overlay {
    // Constants
    private static let fadeDuration: TimeInterval = 0.16
    private static let bottomInset: CGFloat = 8

    private let model = Pill.Model()
    private var panel: NSPanel?
    private var generation = 0
    private var pendingDismissal: DispatchWorkItem?

    /// Adds one microphone level sample to the live bars.
    ///
    /// - Parameters:
    ///   - level: the microphone level, from 0 to 1
    func push(level: Double) {
        model.push(level: level)
    }

    /// Shows a dictation's phase in the pill near the bottom of the screen that has the pointer.
    ///
    /// It replaces whatever the overlay showed before. A new recording starts its bars from silence, a failure
    /// beeps, and a result fades out after a few seconds. Each call gets a new generation number, so a dismissal
    /// scheduled by an older call does nothing.
    ///
    /// - Parameters:
    ///   - phase: what the dictation is doing, or how it ended
    func show(_ phase: Dictation.Phase) {
        // Replace the content, cancelling any earlier dismissal
        pendingDismissal?.cancel()
        generation += 1
        let showing = generation
        if phase == .recording { model.reset() }
        model.phase = phase
        if case .failed = phase { NSSound.beep() }

        // Place the panel at the bottom centre of the pointer's screen
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let pointer = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(pointer, $0.frame, false) }) ?? NSScreen.main {
            panel.setFrameOrigin(
                NSPoint(
                    x: screen.visibleFrame.midX - Pill.panelSize.width / 2,
                    y: screen.visibleFrame.minY + Self.bottomInset
                )
            )
        }

        // Fade in if hidden
        if !panel.isVisible { panel.alphaValue = 0 }
        panel.orderFrontRegardless()
        fade(panel, to: 1)

        // Fade out later, unless another show() comes first
        guard let lifetime = Self.lifetime(of: phase) else { return }
        let dismissal = DispatchWorkItem { [weak self] in self?.dismiss(ifShowing: showing) }
        pendingDismissal = dismissal
        DispatchQueue.main.asyncAfter(deadline: .now() + lifetime, execute: dismissal)
    }

    /// Fades the overlay out, if nothing newer has been shown since.
    ///
    /// - Parameters:
    ///   - showing: the generation of the `show()` call that scheduled this
    private func dismiss(ifShowing showing: Int) {
        guard let panel, showing == generation else { return }
        fade(panel, to: 0) { [weak self] in
            guard let self, showing == self.generation else { return }
            panel.orderOut(nil)
            self.model.phase = .idle
        }
    }

    /// Gives how long a phase stays on screen before the pill fades out.
    ///
    /// - Parameters:
    ///   - phase: the phase being shown
    /// - Returns: seconds until the fade, or nil while a dictation is under way
    static func lifetime(of phase: Dictation.Phase) -> TimeInterval? {
        switch phase {
        case .recording, .transcribing, .pasting: return nil
        case .idle: return 0
        case .pasted, .cancelled: return 2
        case .failed: return 4
        case .copied: return 5
        }
    }

    /// Animates the panel's opacity, or sets it at once when Reduce Motion is on.
    ///
    /// - Parameters:
    ///   - panel: the overlay's panel
    ///   - alpha: the opacity to end at, from 0 to 1
    ///   - completion: runs once the fade ends
    private func fade(_ panel: NSPanel, to alpha: CGFloat, completion: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup(
            { context in
                context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : Self.fadeDuration
                panel.animator().alphaValue = alpha
            },
            completionHandler: completion
        )
    }

    /// Creates the transparent, click-through panel that hosts `Pill`.
    ///
    /// The panel floats above other windows on every Space, but never takes focus or clicks, so it can't disturb
    /// the input that Sotto is about to paste into.
    ///
    /// - Returns: the panel, not yet on screen
    func makePanel() -> NSPanel {
        let frame = NSRect(origin: .zero, size: Pill.panelSize)
        let panel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "Sotto overlay"
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true

        let hosting = NSHostingView(rootView: Pill(model: model))
        hosting.frame = frame
        hosting.autoresizingMask = [.width, .height]
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting
        return panel
    }
}
