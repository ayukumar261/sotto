// Apple
import AppKit
import os

// Internal
import SottoCore

@MainActor
final class Dictation {
    // Constants
    private static let meterInterval: TimeInterval = 0.05
    private static let logger = Logger(subsystem: "sotto", category: "Dictation")

    enum Phase: Equatable {
        case idle
        case recording
        case transcribing
        case pasting
        case pasted
        case copied
        case cancelled
        case failed(String)
    }

    var onNeedsSettings: (() -> Void)?

    private let settings: SettingsStore
    private let permissions: Permissions
    private let transcriber: any Transcriber
    private let cleaner: any Cleaner
    private let overlay: Overlay
    private let recorder = Recorder()
    private var phase = Phase.idle {
        didSet { overlay.show(phase) }
    }
    private var target: Target?
    private var meterTimer: Timer?
    private var request: Task<Void, Never>?

    /// Prepares to run one dictation at a time, recording nothing until `toggle()`.
    ///
    /// `phase` is the whole state machine. It goes from recording to transcribing to pasting, and rests on how
    /// the dictation ended until the next one starts. The pill draws every change to it.
    ///
    /// The first Fn tap records, and the second transcribes and inserts the text. With an Anthropic key saved,
    /// Claude cleans the transcript first, using the text around the cursor, and the dictation fails if that step
    /// does. Text only ever goes to the input that was focused when recording started, and stays on the clipboard
    /// if focus moved.
    ///
    /// - Parameters:
    ///   - settings: supplies the API keys for each dictation
    ///   - permissions: confirms the microphone and Accessibility are allowed before recording
    ///   - transcriber: turns each recording into text
    ///   - cleaner: cleans the text when an Anthropic key is saved
    ///   - overlay: shows recording, transcription, and the result
    init(
        settings: SettingsStore,
        permissions: Permissions,
        transcriber: any Transcriber,
        cleaner: any Cleaner,
        overlay: Overlay
    ) {
        self.settings = settings
        self.permissions = permissions
        self.transcriber = transcriber
        self.cleaner = cleaner
        self.overlay = overlay
    }

    /// Responds to an Fn tap by stopping a recording, or starting one unless a dictation is still being finished.
    func toggle() {
        switch phase {
        case .recording: stop()
        case .transcribing, .pasting: break
        case .idle, .pasted, .copied, .cancelled, .failed: start()
        }
    }

    /// Responds to Escape by discarding the recording or transcription, unless the text is already being pasted.
    func cancel() {
        guard phase == .recording || phase == .transcribing else { return }
        request?.cancel()
        request = nil
        recorder.cancel()
        finish(.cancelled)
    }

    /// Stops all work before the app quits, deleting any recording.
    func shutdown() {
        request?.cancel()
        recorder.cancel()
        meterTimer?.invalidate()
    }

    /// Starts recording if Settings are complete and another app has focus.
    private func start() {
        // Send the user to Settings until a key and both permissions are in place
        guard settings.hasDeepgramKey else {
            onNeedsSettings?()
            return
        }
        permissions.refresh()
        guard permissions.allGranted else {
            onNeedsSettings?()
            return
        }

        // Ignore taps while Sotto itself is in front, since there's no input to paste into
        let frontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier
        guard frontmost != ProcessInfo.processInfo.processIdentifier else { return }

        // Remember where to paste, then open the microphone
        target = Target.capture()
        do {
            try recorder.start()
        } catch {
            finish(.failed(error.localizedDescription))
            return
        }

        // Show the bars, and follow the microphone level until the next tap
        overlay.reset()
        phase = .recording
        meterTimer = Timer.scheduledTimer(withTimeInterval: Self.meterInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.sampleMeter() }
        }
    }

    /// Stops recording, then transcribes and inserts the text in the background.
    private func stop() {
        // Show that the recording is being transcribed
        meterTimer?.invalidate()
        meterTimer = nil
        phase = .transcribing

        // Close the recording file
        let audio: Data
        do {
            audio = try recorder.finish()
        } catch {
            finish(.failed(error.localizedDescription))
            return
        }

        // Use the keys in effect now, reading the text around the cursor only if Claude will see it
        let destination = target
        let deepgramKey = settings.deepgramKey
        let anthropicKey = settings.hasAnthropicKey ? settings.anthropicKey : nil
        let context = anthropicKey == nil ? Context.empty : Reader.read(destination)
        let transcriber = transcriber
        let cleaner = cleaner

        // Transcribe, clean while logging how long Claude took, then insert into the remembered input
        request = Task { [weak self] in
            do {
                var text = try await transcriber.transcribe(audio: audio, apiKey: deepgramKey)
                try Task.checkCancellation()
                if let anthropicKey {
                    let started = Date()
                    text = try await cleaner.clean(text, context: context, apiKey: anthropicKey)
                    Self.logger.notice("Claude took \(Int(Date().timeIntervalSince(started) * 1000)) ms")
                    try Task.checkCancellation()
                }
                guard let self else { return }

                // Stop answering Escape, because the text may reach the input at any moment from here
                self.phase = .pasting
                self.finish(try await Paster.insert(text, into: destination) ? .pasted : .copied)
            } catch is CancellationError {
                // Do nothing more, since cancelling already finished the dictation
            } catch {
                guard !Task.isCancelled else { return }
                Self.logger.error("Dictation failed: \(String(describing: error), privacy: .public)")
                self?.finish(.failed(error.localizedDescription))
            }
        }
    }

    /// Ends the dictation, resting on how it ended until the next one starts.
    ///
    /// A failure carries a short reason, such as "Deepgram failed.", and beeps.
    ///
    /// - Parameters:
    ///   - result: how the dictation ended, which is pasted, copied, cancelled, or failed
    private func finish(_ result: Phase) {
        meterTimer?.invalidate()
        meterTimer = nil
        target = nil
        phase = result
        if case .failed = result { NSSound.beep() }
    }

    /// Feeds the microphone level to the overlay, 20 times a second.
    private func sampleMeter() {
        guard phase == .recording else { return }
        overlay.push(level: recorder.level)
    }
}
