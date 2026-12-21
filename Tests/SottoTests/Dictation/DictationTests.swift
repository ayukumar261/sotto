// Apple
import Foundation

// Internal
@testable import Sotto
import SottoCore

// Testing
import Testing

@Suite("Dictation")
@MainActor
struct DictationTests {
    // Constants
    nonisolated private static let pid: pid_t = 42

    @Test("Pastes the words as spoken, without reading the input, when no Anthropic key is saved")
    func withoutClaude() async {
        let fake = Fake()
        await run(make(fake))
        #expect(fake.phases == [.recording, .transcribing, .pasting, .pasted])
        #expect(fake.calls == [.record, .stop, .transcribe, .insert("hello corbin", into: Self.pid)])
    }

    @Test("Cleans the words with Claude, using the text around the cursor, when an Anthropic key is saved")
    func withClaude() async {
        let fake = Fake()
        fake.context = Context(appName: "Mail", textBefore: "Dear Corbyn,")
        await run(make(fake, anthropicKey: "anthropic"))
        #expect(fake.phases == [.recording, .transcribing, .pasting, .pasted])
        #expect(
            fake.calls == [
                .record, .stop, .read(Self.pid), .transcribe, .clean("hello corbin", fake.context),
                .insert("Hello Corbyn.", into: Self.pid),
            ]
        )
    }

    @Test("Fails rather than paste the words as spoken when Claude fails")
    func claudeFails() async {
        let fake = Fake()
        fake.correction = .failure(CleanerError.unusableReply)
        await run(make(fake, anthropicKey: "anthropic"))
        #expect(fake.phases == [.recording, .transcribing, .failed("Anthropic failed.")])
        #expect(fake.calls == [.record, .stop, .read(Self.pid), .transcribe, .clean("hello corbin", .empty)])
    }

    @Test("Shows why transcription failed, and pastes nothing")
    func transcriptionFails() async {
        let fake = Fake()
        fake.words = .failure(TranscriberError.noSpeech)
        await run(make(fake))
        #expect(fake.phases == [.recording, .transcribing, .failed("No speech detected.")])
        #expect(fake.calls == [.record, .stop, .transcribe])
    }

    @Test("Ends on copied when pasting isn't safe")
    func copied() async {
        let fake = Fake()
        fake.pastes = false
        await run(make(fake))
        #expect(fake.phases == [.recording, .transcribing, .pasting, .copied])
    }

    @Test("Pastes into the input that had focus when recording started, even after focus moves")
    func capturedInput() async {
        let fake = Fake()
        let dictation = make(fake)
        dictation.toggle()
        fake.target = Target(pid: 7, element: nil)
        dictation.toggle()
        await dictation.request?.value
        #expect(fake.calls.last == .insert("hello corbin", into: Self.pid))
    }

    @Test(
        "Sends the user to Settings until a Deepgram key and the permissions are in place",
        arguments: [("", true), ("deepgram", false)]
    )
    func needsSettings(deepgramKey: String, allowed: Bool) {
        let fake = Fake()
        fake.allowed = allowed
        make(fake, deepgramKey: deepgramKey).toggle()
        #expect(fake.settingsRequests == 1)
        #expect(fake.phases.isEmpty)
        #expect(fake.calls.isEmpty)
    }

    @Test("Fails at once when the microphone won't start")
    func microphoneFails() {
        let fake = Fake()
        fake.recordError = RecorderError.couldNotStart
        make(fake).toggle()
        #expect(fake.phases == [.failed("Microphone failed.")])
        #expect(fake.calls == [.record])
    }

    @Test("Escape discards the recording, and the next tap records again")
    func cancelRecording() {
        let fake = Fake()
        let dictation = make(fake)
        dictation.toggle()
        dictation.cancel()
        dictation.toggle()
        dictation.cancel()
        #expect(fake.phases == [.recording, .cancelled, .recording, .cancelled])
        #expect(fake.calls == [.record, .discard, .record, .discard])
    }

    @Test("Escape during transcription discards the words, so nothing is pasted")
    func cancelTranscription() async {
        let fake = Fake()
        let dictation = make(fake)
        fake.whileTranscribing = { [weak dictation] in dictation?.cancel() }
        await run(dictation)
        #expect(fake.phases == [.recording, .transcribing, .cancelled])
        #expect(fake.calls == [.record, .stop, .transcribe, .discard])
    }

    @Test("Ignores Fn taps until the dictation has finished")
    func tapsWhileBusy() async {
        let fake = Fake()
        let dictation = make(fake)
        fake.whileTranscribing = { [weak dictation] in dictation?.toggle() }
        fake.whilePasting = { [weak dictation] in dictation?.toggle() }
        await run(dictation)
        #expect(fake.phases == [.recording, .transcribing, .pasting, .pasted])
        #expect(fake.calls == [.record, .stop, .transcribe, .insert("hello corbin", into: Self.pid)])
    }

    @Test("Ignores Escape once pasting has begun")
    func cancelWhilePasting() async {
        let fake = Fake()
        let dictation = make(fake)
        fake.whilePasting = { [weak dictation] in dictation?.cancel() }
        await run(dictation)
        #expect(fake.phases == [.recording, .transcribing, .pasting, .pasted])
        #expect(!fake.calls.contains(.discard))
    }

    @Test("Deletes the recording when the app quits")
    func shutdown() {
        let fake = Fake()
        let dictation = make(fake)
        dictation.toggle()
        dictation.shutdown()
        #expect(fake.calls == [.record, .discard])
    }

    enum Call: Equatable {
        case record
        case stop
        case discard
        case read(pid_t?)
        case transcribe
        case clean(String, Context)
        case insert(String, into: pid_t?)
    }

    final class Fake: Transcriber, Cleaner {
        var allowed = true
        var target: Target? = Target(pid: DictationTests.pid, element: nil)
        var recordError: Error?
        var context = Context.empty
        var words: Result<String, Error> = .success("hello corbin")
        var correction: Result<String, Error> = .success("Hello Corbyn.")
        var pastes = true
        var whileTranscribing: (@MainActor () -> Void)?
        var whilePasting: (@MainActor () -> Void)?
        var calls: [Call] = []
        var phases: [Dictation.Phase] = []
        var settingsRequests = 0

        /// Builds the Mac side of a dictation from this fake, so no test touches the microphone, an input, or the
        /// clipboard.
        ///
        /// - Returns: closures that record each call and answer as the fake was set up
        var mac: Dictation.Mac {
            Dictation.Mac(
                isAllowed: { self.allowed },
                capture: { self.target },
                record: {
                    self.calls.append(.record)
                    if let error = self.recordError { throw error }
                },
                level: { 0 },
                stop: {
                    self.calls.append(.stop)
                    return Data([0])
                },
                discard: { self.calls.append(.discard) },
                read: { target in
                    self.calls.append(.read(target?.pid))
                    return self.context
                },
                insert: { text, target in
                    self.calls.append(.insert(text, into: target?.pid))
                    await self.whilePasting?()
                    return self.pastes
                }
            )
        }

        /// Records the call and runs `whileTranscribing`, as if waiting for Deepgram.
        ///
        /// - Returns: the words the fake was set up with
        /// - Throws: the error the fake was set up with, if any
        func transcribe(audio _: Data, apiKey _: String) async throws -> String {
            calls.append(.transcribe)
            await whileTranscribing?()
            return try words.get()
        }

        /// Records the call, as if waiting for Claude.
        ///
        /// - Parameters:
        ///   - transcript: the words as spoken
        ///   - context: the text around the cursor
        /// - Returns: the correction the fake was set up with
        /// - Throws: the error the fake was set up with, if any
        func clean(_ transcript: String, context: Context, apiKey _: String) async throws -> String {
            calls.append(.clean(transcript, context))
            return try correction.get()
        }
    }

    /// Creates a dictation that runs entirely on a fake, which also records each phase and each request for Settings.
    ///
    /// - Parameters:
    ///   - fake: stands in for Deepgram, Claude, and the Mac
    ///   - deepgramKey: the saved Deepgram key, or an empty string for none
    ///   - anthropicKey: the saved Anthropic key, or an empty string for none
    /// - Returns: a dictation at rest
    private func make(_ fake: Fake, deepgramKey: String = "deepgram", anthropicKey: String = "") -> Dictation {
        let settings = SettingsStore(deepgramKey: deepgramKey, anthropicKey: anthropicKey)
        let dictation = Dictation(settings: settings, transcriber: fake, cleaner: fake, mac: fake.mac)
        dictation.onPhase = { fake.phases.append($0) }
        dictation.onNeedsSettings = { fake.settingsRequests += 1 }
        return dictation
    }

    /// Taps Fn twice, then waits until the words have been transcribed, cleaned, and inserted.
    ///
    /// - Parameters:
    ///   - dictation: the dictation to run
    private func run(_ dictation: Dictation) async {
        dictation.toggle()
        dictation.toggle()
        await dictation.request?.value
    }
}
