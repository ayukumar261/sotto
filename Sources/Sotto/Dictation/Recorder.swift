// Apple
import AVFoundation

// Internal
import SottoCore

final class Recorder {
    // Constants
    private static let format: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: 16_000.0,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
    ]

    private var recorder: AVAudioRecorder?
    private var file: URL?

    /// Reads the microphone level for the waveform from the recorder's power meter, never from the audio itself.
    ///
    /// - Returns: a level from 0 to 1, or 0 when not recording
    var level: Double {
        guard let recorder, recorder.isRecording else { return 0 }
        recorder.updateMeters()
        return Waveform.level(decibels: Double(recorder.averagePower(forChannel: 0)))
    }

    /// Starts recording the default microphone to a new temporary 16 kHz mono WAV file.
    ///
    /// The file exists only while recording. `finish()` reads it into memory and deletes it, and `cancel()`
    /// deletes it unread. Nothing is left on disk when starting fails.
    ///
    /// - Throws: RecorderError.couldNotStart if the microphone won't start, or AVFoundation's error for the file
    func start() throws {
        // Record into a fresh temporary file
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sotto-\(UUID().uuidString).wav")
        file = url
        do {
            let recorder = try AVAudioRecorder(url: url, settings: Self.format)
            recorder.isMeteringEnabled = true
            self.recorder = recorder
            guard recorder.prepareToRecord(), recorder.record() else { throw RecorderError.couldNotStart }
        } catch {
            // Leave nothing behind when the microphone fails
            cancel()
            throw error
        }
    }

    /// Stops recording and hands back the recording, deleting its file.
    ///
    /// - Returns: the complete WAV file
    /// - Throws: CocoaError(.fileNoSuchFile) when nothing was recording, or the error from reading the file
    func finish() throws -> Data {
        recorder?.stop()
        recorder = nil
        guard let file else { throw CocoaError(.fileNoSuchFile) }
        defer { deleteFile() }
        return try Data(contentsOf: file)
    }

    /// Stops recording, if it was, and deletes the recording unread.
    func cancel() {
        recorder?.stop()
        recorder = nil
        deleteFile()
    }

    /// Deletes the temporary recording file, if there is one.
    private func deleteFile() {
        if let file { try? FileManager.default.removeItem(at: file) }
        file = nil
    }

    /// Deletes any recording still on disk when the recorder goes away.
    deinit {
        cancel()
    }
}
